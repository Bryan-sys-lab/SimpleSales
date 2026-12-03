import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {},
  supplierPayableFindMany: vi.fn(),
  d1: { prepare: vi.fn() },
  upsertSyncRecords: vi.fn(),
  payableRow: null as null | { id: string; supplier_uuid: string; amount_minor: number },
  paymentTotal: 0,
}));

vi.mock('../lib/prisma', () => ({
  prisma: {
    ...mocks.prisma,
    supplierPayable: { findMany: mocks.supplierPayableFindMany },
  },
  getD1DatabaseBinding: () => mocks.d1,
}));
vi.mock('../lib/sync_records_d1', () => ({
  upsertSyncRecords: mocks.upsertSyncRecords,
}));
vi.mock('../middleware/auth', () => ({
  requireRole: () => (req: any, _res: any, next: () => void) => {
    req.user = { id: 'profile-1', tenantId: 'tenant-1', role: 'admin', name: 'Owner' };
    next();
  },
}));

describe('supplier payable sync', () => {
  let app: express.Express;
  const statements: Array<{ sql: string; bindings: unknown[] }> = [];

  beforeAll(async () => {
    const { default: operationalRoutes } = await import('../routes/operational_sync');
    app = express();
    app.use(express.json());
    app.use('/purchases', operationalRoutes);
    app.use('/supplier-payments', operationalRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    statements.length = 0;
    mocks.payableRow = null;
    mocks.paymentTotal = 0;
    mocks.supplierPayableFindMany.mockResolvedValue([]);
    mocks.upsertSyncRecords.mockResolvedValue([{ localId: 12, remoteId: 'purchase-remote-1' }]);
    mocks.d1.prepare.mockImplementation((sql: string) => {
      const statement = {
        sql,
        bindings: [] as unknown[],
        bind(...bindings: unknown[]) {
          statement.bindings = bindings;
          return statement;
        },
        first: vi.fn(async () => {
          if (sql.includes('FROM supplier_payables')) return mocks.payableRow;
          if (sql.includes('FROM supplier_payments') && sql.includes('SUM')) {
            return { total_minor: mocks.paymentTotal };
          }
          return null;
        }),
        run: vi.fn(async () => {
          statements.push({ sql, bindings: statement.bindings });
          return { meta: { changes: 1 } };
        }),
      };
      return statement;
    });
  });

  it('returns stable payable UUIDs for cross-device merges', async () => {
    mocks.supplierPayableFindMany.mockResolvedValue([{
      uuid: '9c6d8b63-4463-4412-b8fd-20b69fa7509a',
      deviceId: 'origin-device',
      receiptLocalId: 12,
      supplierUuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
      supplierName: 'North Star Supplies',
      invoiceRef: 'INV-204',
      amountMinor: 2500,
      dueDate: '2026-12-20',
      createdAt: new Date('2026-12-01T10:00:00.000Z'),
      payments: [{ amountMinor: 1000, localId: 1, deviceId: 'origin-device', paymentMethod: 'cash', reference: null, staffName: 'Amina', createdAt: new Date('2026-12-02T10:00:00.000Z') }],
    }]);

    const response = await supertest(app).get('/supplier-payments');

    expect(response.status).toBe(200);
    expect(response.body.supplierPayables[0]).toMatchObject({
      uuid: '9c6d8b63-4463-4412-b8fd-20b69fa7509a',
      deviceId: 'origin-device',
      receiptLocalId: 12,
      amountMinor: 2500,
      paidMinor: 1000,
      outstandingMinor: 1500,
    });
  });

  it('creates a normalized payable only from an explicit credit invoice', async () => {
    const response = await supertest(app).post('/purchases').send({
      localId: 12,
      deviceId: 'device-a',
      payableUuid: '9c6d8b63-4463-4412-b8fd-20b69fa7509a',
      supplierUuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
      supplierName: 'North Star Supplies',
      invoiceNumber: 'INV-204',
      total: 2500,
      paidFrom: 'credit',
      supplierDueDate: '2026-12-20',
      createdAt: '2026-12-01T10:00:00.000Z',
      items: [{ productId: 'clw7productcuid123', qty: 2 }],
    });

    expect(response.status).toBe(200);
    expect(statements).toHaveLength(1);
    expect(statements[0].sql).toContain('INSERT INTO supplier_payables');
    expect(statements[0].bindings).toContain('0d4c2dd6-335c-4b9f-901a-b15de50697ed');
    expect(statements[0].bindings).toContain(2500);
    expect(statements[0].bindings).toContain('2026-12-20');
    expect(statements[0].bindings).toContain('9c6d8b63-4463-4412-b8fd-20b69fa7509a');
  });

  it('keeps historical credit purchases without payable identity as purchases only', async () => {
    const response = await supertest(app).post('/purchases').send({
      localId: 13,
      deviceId: 'device-a',
      payableUuid: null,
      supplierUuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
      total: 2500,
      paidFrom: 'credit',
      createdAt: '2026-11-30T10:00:00.000Z',
      items: [{ productId: 'clw7productcuid123', qty: 2 }],
    });

    expect(response.status).toBe(200);
    expect(mocks.upsertSyncRecords).toHaveBeenCalledOnce();
    expect(statements).toHaveLength(0);
  });

  it('stores supplier payments against the matching payable', async () => {
    mocks.payableRow = {
      id: 'payable-1',
      supplier_uuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
      amount_minor: 2500,
    };

    const response = await supertest(app).post('/supplier-payments').send({
      supplierPayments: [{
        localId: 7,
        deviceId: 'device-a',
        payableUuid: '9c6d8b63-4463-4412-b8fd-20b69fa7509a',
        supplierUuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
        amountMinor: 1000,
        paymentMethod: 'mpesa',
        reference: 'MPESA-1',
        staffName: 'Amina',
        createdAt: '2026-12-02T10:00:00.000Z',
      }],
    });

    expect(response.status).toBe(200);
    expect(response.body.synced).toHaveLength(1);
    expect(statements[0].sql).toContain('INSERT INTO supplier_payments');
    expect(statements[0].bindings).toContain(1000);
  });

  it('rejects supplier payment sync without a stable payable UUID', async () => {
    const response = await supertest(app).post('/supplier-payments').send({
      supplierPayments: [{
        localId: 9,
        deviceId: 'device-a',
        supplierUuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
        receiptLocalId: 12,
        amountMinor: 500,
        paymentMethod: 'cash',
        staffName: 'Amina',
        createdAt: '2026-12-02T10:00:00.000Z',
      }],
    });

    expect(response.status).toBe(400);
    expect(statements).toHaveLength(0);
  });

  it('rejects supplier payments that exceed the remaining invoice amount', async () => {
    mocks.payableRow = {
      id: 'payable-1',
      supplier_uuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
      amount_minor: 2500,
    };
    mocks.paymentTotal = 2000;

    const response = await supertest(app).post('/supplier-payments').send({
      supplierPayments: [{
        localId: 8,
        deviceId: 'device-a',
        payableUuid: '9c6d8b63-4463-4412-b8fd-20b69fa7509a',
        supplierUuid: '0d4c2dd6-335c-4b9f-901a-b15de50697ed',
        amountMinor: 600,
        paymentMethod: 'mpesa',
        staffName: 'Amina',
        createdAt: '2026-12-02T10:00:00.000Z',
      }],
    });

    expect(response.status).toBe(409);
    expect(statements).toHaveLength(0);
  });
});
