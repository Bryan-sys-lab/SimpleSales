import { createHash } from 'node:crypto';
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
    req.user = {
      id: 'profile-1',
      tenantId: 'tenant-1',
      role: 'admin',
      name: 'Owner',
    };
    next();
  },
}));

describe('financial evidence sync', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: evidenceRoutes } = await import('../routes/evidence');
    app = express();
    app.use(express.json());
    app.use('/evidence', evidenceRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.d1.prepare.mockImplementation((sql: string) => {
      const statement: {
        sql: string;
        bindings: unknown[];
        bind: (...bindings: unknown[]) => typeof statement;
        all: ReturnType<typeof vi.fn>;
        first: ReturnType<typeof vi.fn>;
      } = {
        sql,
        bindings: [],
        bind(...bindings: unknown[]) {
          statement.bindings = bindings;
          return statement;
        },
        all: vi.fn(async () => ({ results: [] })),
        first: vi.fn(async () => null),
      };
      return statement;
    });
    mocks.d1.batch.mockImplementation(async (statements: unknown[]) =>
      statements.map(() => ({
        results: [{ id: 'evidence-1' }],
        meta: { changes: 1 },
      })),
    );
  });

  it('verifies a sanitized client chain without requiring private local metadata', async () => {
    const event = {
      localId: 1,
      uuid: 'sanitized-event-1',
      eventType: 'sale',
      sourceType: 'sale',
      sourceId: null,
      occurredAtUtc: '2026-10-26T00:00:00.000Z',
      revenueMinor: 200,
      cashInMinor: 200,
      cashOutMinor: 0,
      cogsMinor: 100,
      operatingExpenseMinor: 0,
      taxCollectedMinor: 0,
      receivableDeltaMinor: 0,
      payableDeltaMinor: 0,
      customerDepositDeltaMinor: 0,
      inventoryDeltaMilliunits: -1000,
      hashVersion: 'sanitized-v1',
      previousHash: null,
    };
    const integrityHash = createHash('sha256')
      .update(
        JSON.stringify({
          uuid: event.uuid,
          eventType: event.eventType,
          sourceType: event.sourceType,
          sourceId: event.sourceId,
          occurredAtUtc: event.occurredAtUtc,
          revenueMinor: event.revenueMinor,
          cashInMinor: event.cashInMinor,
          cashOutMinor: event.cashOutMinor,
          cogsMinor: event.cogsMinor,
          operatingExpenseMinor: event.operatingExpenseMinor,
          taxCollectedMinor: event.taxCollectedMinor,
          receivableDeltaMinor: event.receivableDeltaMinor,
          payableDeltaMinor: event.payableDeltaMinor,
          customerDepositDeltaMinor: event.customerDepositDeltaMinor,
          inventoryDeltaMilliunits: event.inventoryDeltaMilliunits,
          previousHash: event.previousHash,
        }),
      )
      .digest('hex');
    const response = await supertest(app)
      .post('/evidence/sync')
      .send({
        deviceId: 'device-a',
        events: [{ ...event, integrityHash }],
      });

    expect(response.status).toBe(200);
    const [statement] = mocks.d1.batch.mock.calls[0][0];
    expect(statement.bindings).toContain('sanitized_v1_root_verified');
    expect(statement.bindings).toContain(integrityHash);
  });

  it('rejects a sanitized financial event whose uploaded facts do not match its hash', async () => {
    const response = await supertest(app)
      .post('/evidence/sync')
      .send({
        deviceId: 'device-a',
        events: [
          {
            localId: 1,
            uuid: 'sanitized-event-1',
            eventType: 'sale',
            sourceType: 'sale',
            occurredAtUtc: '2026-10-26T00:00:00.000Z',
            revenueMinor: 201,
            cashInMinor: 200,
            cashOutMinor: 0,
            cogsMinor: 100,
            operatingExpenseMinor: 0,
            taxCollectedMinor: 0,
            receivableDeltaMinor: 0,
            payableDeltaMinor: 0,
            customerDepositDeltaMinor: 0,
            inventoryDeltaMilliunits: -1000,
            hashVersion: 'sanitized-v1',
            previousHash: null,
            integrityHash: 'a'.repeat(64),
          },
        ],
      });

    expect(response.status).toBe(400);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('accepts only sanitized financial facts and stores a server hash', async () => {
    const response = await supertest(app)
      .post('/evidence/sync')
      .send({
        deviceId: 'device-a',
        events: [
          {
            localId: 1,
            uuid: 'event-1',
            eventType: 'sale',
            sourceType: 'sale',
            sourceId: 7,
            occurredAtUtc: '2026-10-26T00:00:00.000Z',
            revenueMinor: 200,
            cashInMinor: 200,
            cashOutMinor: 0,
            cogsMinor: 100,
            operatingExpenseMinor: 0,
            taxCollectedMinor: 0,
            receivableDeltaMinor: 0,
            payableDeltaMinor: 0,
            customerDepositDeltaMinor: 0,
            inventoryDeltaMilliunits: -1000,
            previousHash: null,
            integrityHash: 'a'.repeat(64),
          },
        ],
      });

    expect(response.status).toBe(200);
    expect(response.body.synced[0].serverIntegrityHash).toMatch(/^[a-f0-9]{64}$/);
    const [statement] = mocks.d1.batch.mock.calls[0][0];
    expect(statement.sql).toContain('INSERT INTO financial_evidence_events');
    expect(statement.sql).toContain('WHERE NOT EXISTS');
    expect(statement.bindings).toContain('root_client_hash_unverified');
    expect(statement.bindings).toContain(response.body.synced[0].serverIntegrityHash);
    expect(statement.bindings).toContain('a'.repeat(64));
    expect(statement.bindings).not.toContain('must-not-cross-boundary');
  });

  it('treats an identical retry as idempotent without inserting again', async () => {
    const stored = {
      id: 'stored-event',
      device_id: 'device-a',
      local_id: 1,
      uuid: 'event-1',
      event_type: 'sale',
      source_type: 'sale',
      source_id: 7,
      occurred_at_utc: '2026-10-26T00:00:00.000Z',
      revenue_minor: 200,
      cash_in_minor: 200,
      cash_out_minor: 0,
      cogs_minor: 100,
      operating_expense_minor: 0,
      tax_collected_minor: 0,
      receivable_delta_minor: 0,
      payable_delta_minor: 0,
      customer_deposit_delta_minor: 0,
      inventory_delta_milliunits: -1000,
      client_previous_hash: null,
      client_integrity_hash: 'a'.repeat(64),
      server_previous_hash: null,
      server_integrity_hash: 'b'.repeat(64),
      chain_status: 'root_client_hash_unverified',
    };
    mocks.d1.prepare.mockImplementation((sql: string) => {
      const statement = {
        sql,
        bindings: [] as unknown[],
        bind(...bindings: unknown[]) {
          statement.bindings = bindings;
          return statement;
        },
        all: vi.fn(async () => ({ results: [stored] })),
        first: vi.fn(async () => stored),
      };
      return statement;
    });

    const response = await supertest(app)
      .post('/evidence/sync')
      .send({
        deviceId: 'device-a',
        events: [
          {
            localId: 1,
            uuid: 'event-1',
            eventType: 'sale',
            sourceType: 'sale',
            sourceId: 7,
            occurredAtUtc: '2026-10-26T00:00:00.000Z',
            revenueMinor: 200,
            cashInMinor: 200,
            cashOutMinor: 0,
            cogsMinor: 100,
            operatingExpenseMinor: 0,
            taxCollectedMinor: 0,
            receivableDeltaMinor: 0,
            payableDeltaMinor: 0,
            customerDepositDeltaMinor: 0,
            inventoryDeltaMilliunits: -1000,
            previousHash: null,
            integrityHash: 'a'.repeat(64),
          },
        ],
      });

    expect(response.status).toBe(200);
    expect(response.body.synced).toEqual([
      {
        localId: 1,
        remoteId: 'stored-event',
        serverIntegrityHash: 'b'.repeat(64),
      },
    ]);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('rejects attempts to replace an already stored event', async () => {
    const stored = {
      id: 'stored-event',
      device_id: 'device-a',
      local_id: 1,
      uuid: 'event-1',
      event_type: 'sale',
      source_type: 'sale',
      source_id: 7,
      occurred_at_utc: '2026-10-26T00:00:00.000Z',
      revenue_minor: 200,
      cash_in_minor: 200,
      cash_out_minor: 0,
      cogs_minor: 100,
      operating_expense_minor: 0,
      tax_collected_minor: 0,
      receivable_delta_minor: 0,
      payable_delta_minor: 0,
      customer_deposit_delta_minor: 0,
      inventory_delta_milliunits: -1000,
      client_previous_hash: null,
      client_integrity_hash: 'a'.repeat(64),
      server_previous_hash: null,
      server_integrity_hash: 'b'.repeat(64),
      chain_status: 'root_client_hash_unverified',
    };
    mocks.d1.prepare.mockImplementation((sql: string) => {
      const statement = {
        sql,
        bindings: [] as unknown[],
        bind(...bindings: unknown[]) {
          statement.bindings = bindings;
          return statement;
        },
        all: vi.fn(async () => ({ results: [stored] })),
        first: vi.fn(async () => stored),
      };
      return statement;
    });

    const response = await supertest(app)
      .post('/evidence/sync')
      .send({
        deviceId: 'device-a',
        events: [
          {
            localId: 1,
            uuid: 'event-1',
            eventType: 'sale',
            sourceType: 'sale',
            sourceId: 7,
            occurredAtUtc: '2026-10-26T00:00:00.000Z',
            revenueMinor: 201,
            cashInMinor: 200,
            cashOutMinor: 0,
            cogsMinor: 100,
            operatingExpenseMinor: 0,
            taxCollectedMinor: 0,
            receivableDeltaMinor: 0,
            payableDeltaMinor: 0,
            customerDepositDeltaMinor: 0,
            inventoryDeltaMilliunits: -1000,
            previousHash: null,
            integrityHash: 'a'.repeat(64),
          },
        ],
      });

    expect(response.status).toBe(409);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('rejects customer fields instead of allowing them into evidence', async () => {
    const response = await supertest(app)
      .post('/evidence/sync')
      .send({
        deviceId: 'device-a',
        events: [
          {
            localId: 1,
            uuid: 'event-1',
            eventType: 'sale',
            sourceType: 'sale',
            occurredAtUtc: '2026-10-26T00:00:00.000Z',
            revenueMinor: 200,
            cashInMinor: 200,
            cashOutMinor: 0,
            cogsMinor: 100,
            operatingExpenseMinor: 0,
            taxCollectedMinor: 0,
            receivableDeltaMinor: 0,
            payableDeltaMinor: 0,
            customerDepositDeltaMinor: 0,
            inventoryDeltaMilliunits: -1000,
            integrityHash: 'a'.repeat(64),
            customerName: 'must-not-cross-boundary',
          },
        ],
      });

    expect(response.status).toBe(400);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });
});
