import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {},
  d1: { prepare: vi.fn(), batch: vi.fn() },
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.d1,
}));
vi.mock('../middleware/auth', () => ({
  requireRole: () => (req: any, _res: any, next: () => void) => {
    req.user = { id: 'profile-1', tenantId: 'tenant-1', role: 'admin', name: 'Owner' };
    next();
  },
}));

const creditEntry = {
  localUuid: 'credit-1',
  customerUuid: 'customer-1',
  entryType: 'charge',
  amountMinor: 1000,
  saleLocalId: 7,
  returnLocalId: null,
  paymentMethod: null,
  reference: null,
  staffName: 'Amina',
  note: null,
  dueDate: '2026-11-25',
  createdAt: '2026-10-26T00:00:00.000Z',
};

describe('credit ledger sync', () => {
  let app: express.Express;
  let storedEntries: Record<string, unknown>[];
  let storedCustomers: Record<string, unknown>[];
  let allocationEntries: Record<string, unknown>[];
  let storedAllocations: Record<string, unknown>[];

  beforeAll(async () => {
    const { default: creditRoutes } = await import('../routes/credit');
    app = express();
    app.use(express.json());
    app.use('/credit', creditRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    storedEntries = [];
    storedCustomers = [{ id: 'remote-customer-1', local_uuid: 'customer-1' }];
    allocationEntries = [];
    storedAllocations = [];
    mocks.d1.prepare.mockImplementation((sql: string) => {
      const statement = {
        sql,
        bindings: [] as unknown[],
        bind(...bindings: unknown[]) {
          statement.bindings = bindings;
          return statement;
        },
        all: vi.fn(async () => ({
          results: sql.includes('FROM credit_ledger_allocations')
            ? storedAllocations
            : sql.includes('SELECT id, local_uuid, entry_type, amount_minor')
              ? allocationEntries
              : sql.includes('FROM customers')
                ? storedCustomers
                : storedEntries,
        })),
      };
      return statement;
    });
    mocks.d1.batch.mockImplementation(async (statements: unknown[]) =>
      statements.map(() => ({ results: [], meta: { changes: 1 } })));
  });

  it('inserts a signed ledger entry once and derives customer balances from entries', async () => {
    const response = await supertest(app).post('/credit/sync').send({
      customers: [],
      entries: [creditEntry],
    });

    expect(response.status).toBe(200);
    expect(response.body).toMatchObject({
      syncedCustomers: 0,
      syncedEntries: 1,
      balanceSource: 'received_credit_ledger',
    });
    const statements = mocks.d1.batch.mock.calls[0][0] as Array<{
      sql: string;
      bindings: unknown[];
    }>;
    const ledgerInsert = statements.find((statement) =>
      statement.sql.includes('INSERT INTO credit_ledger'));
    const balanceProjection = statements.find((statement) =>
      statement.sql.includes('SET balance_minor ='));
    expect(ledgerInsert?.sql).toContain('ON CONFLICT (tenant_id, local_uuid) DO NOTHING');
    expect(ledgerInsert?.sql).not.toContain('DO UPDATE');
    expect(balanceProjection?.sql).toContain('SUM(amount_minor)');
    expect(ledgerInsert?.bindings).toContain(1000);
    expect(ledgerInsert?.bindings).toContain('2026-11-25');
  });

  it('rejects a changed retry instead of overwriting ledger history', async () => {
    storedEntries = [{
      id: 'remote-entry-1',
      local_uuid: 'credit-1',
      customer_id: 'remote-customer-1',
      entry_type: 'charge',
      amount_minor: 1000,
      sale_local_id: 7,
      return_local_id: null,
      payment_method: null,
      reference: null,
      staff_name: 'Amina',
      note: null,
      due_date: '2026-11-25',
      created_at: '2026-10-26T00:00:00.000Z',
    }];

    const response = await supertest(app).post('/credit/sync').send({
      customers: [],
      entries: [{ ...creditEntry, amountMinor: 900 }],
    });

    expect(response.status).toBe(409);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('rejects a changed due date instead of replacing credit history', async () => {
    storedEntries = [{
      id: 'remote-entry-1',
      local_uuid: 'credit-1',
      customer_id: 'remote-customer-1',
      entry_type: 'charge',
      amount_minor: 1000,
      sale_local_id: 7,
      return_local_id: null,
      payment_method: null,
      reference: null,
      staff_name: 'Amina',
      note: null,
      due_date: '2026-11-25',
      created_at: '2026-10-26T00:00:00.000Z',
    }];

    const response = await supertest(app).post('/credit/sync').send({
      customers: [],
      entries: [{ ...creditEntry, dueDate: '2026-12-01' }],
    });

    expect(response.status).toBe(409);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('does not replace a customer balance with a client snapshot', async () => {
    storedCustomers = [];

    const response = await supertest(app).post('/credit/sync').send({
      customers: [{
        localUuid: 'customer-2',
        name: 'Remote Customer',
        balanceMinor: 50000,
        active: true,
        createdAt: '2026-10-26T00:00:00.000Z',
      }],
      entries: [],
    });

    expect(response.status).toBe(200);
    const statements = mocks.d1.batch.mock.calls[0][0] as Array<{
      sql: string;
      bindings: unknown[];
    }>;
    const customerUpsert = statements.find((statement) =>
      statement.sql.includes('INSERT INTO customers'));
    expect(customerUpsert?.sql).toContain('balance_minor, active');
    expect(customerUpsert?.sql).not.toContain('balance_minor = excluded.balance_minor');
    expect(customerUpsert?.bindings).not.toContain(50000);
  });

  it('syncs immutable payment-to-charge allocations idempotently', async () => {
    allocationEntries = [
      {
        id: 'remote-payment-1',
        local_uuid: 'payment-1',
        entry_type: 'payment',
        amount_minor: -700,
      },
      {
        id: 'remote-charge-1',
        local_uuid: 'charge-1',
        entry_type: 'charge',
        amount_minor: 1000,
      },
    ];

    const response = await supertest(app).post('/credit/sync').send({
      customers: [],
      entries: [],
      allocations: [{
        paymentLocalUuid: 'payment-1',
        chargeLocalUuid: 'charge-1',
        amountMinor: 700,
      }],
    });

    expect(response.status).toBe(200);
    expect(response.body.syncedAllocations).toBe(1);
    const statements = mocks.d1.batch.mock.calls[0][0] as Array<{
      sql: string;
      bindings: unknown[];
    }>;
    const allocationInsert = statements.find((statement) =>
      statement.sql.includes('INSERT INTO credit_ledger_allocations'));
    expect(allocationInsert?.sql).toContain('DO NOTHING');
    expect(allocationInsert?.bindings).toContain(700);
  });

  it('rejects allocations that exceed either linked ledger entry', async () => {
    allocationEntries = [
      {
        id: 'remote-payment-1',
        local_uuid: 'payment-1',
        entry_type: 'payment',
        amount_minor: -500,
      },
      {
        id: 'remote-charge-1',
        local_uuid: 'charge-1',
        entry_type: 'charge',
        amount_minor: 1000,
      },
    ];

    const response = await supertest(app).post('/credit/sync').send({
      customers: [],
      entries: [],
      allocations: [{
        paymentLocalUuid: 'payment-1',
        chargeLocalUuid: 'charge-1',
        amountMinor: 600,
      }],
    });

    expect(response.status).toBe(400);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });
});
