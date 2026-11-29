import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    costPool: { findMany: vi.fn() },
  },
  d1: {
    statements: [] as Array<{ sql: string; values: unknown[] }>,
    prepare: vi.fn(),
    batch: vi.fn(),
  },
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.d1,
}));

const pool = {
  id: 10,
  uuid: 'pool-uuid',
  name: 'Bale',
  poolType: 'bale',
  investedMinor: 10000,
  recoveredMinor: 7000,
  profitMinor: 1000,
  writtenOffMinor: 500,
  remainingQuantityMicrounits: 250000,
  status: 'open',
  syncKey: 'till-1:pool:10',
  createdAt: '2026-10-24T10:00:00.000Z',
};

describe('cost pool accounting sync', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: costPoolRoutes } = await import('../routes/cost-pools');
    app = express();
    app.use(express.json());
    app.use((req, _res, next) => {
      req.user = { id: 'manager-1', tenantId: 'tenant-1', role: 'manager', name: 'Manager' };
      next();
    });
    app.use('/cost-pools', costPoolRoutes);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.d1.statements.length = 0;
    mocks.d1.prepare.mockImplementation((sql: string) => ({
      bind: (...values: unknown[]) => {
        const statement = { sql, values };
        mocks.d1.statements.push(statement);
        return statement;
      },
    }));
    mocks.d1.batch.mockResolvedValue([{ results: [{ id: 'remote-pool' }] }]);
  });

  it('stores the full investment, recovery, profit, write-off, and quantity snapshot', async () => {
    const response = await supertest(app)
      .post('/cost-pools/sync')
      .send({ costPools: [pool] });

    expect(response.status).toBe(200);
    expect(response.body.synced).toEqual([{ localId: 10, remoteId: 'remote-pool' }]);
    expect(mocks.d1.statements[0].sql).toContain('profit_minor');
    expect(mocks.d1.statements[0].sql).toContain('written_off_minor');
    expect(mocks.d1.statements[0].sql).toContain('remaining_quantity_microunits');
    expect(mocks.d1.statements[0].values).toContain(1000);
    expect(mocks.d1.statements[0].values).toContain(500);
    expect(mocks.d1.statements[0].values).toContain(250000);
  });

  it('returns the saved accounting snapshot to clients', async () => {
    mocks.prisma.costPool.findMany.mockResolvedValue([{
      id: 'remote-pool',
      uuid: pool.uuid,
      name: pool.name,
      poolType: pool.poolType,
      investedMinor: pool.investedMinor,
      recoveredMinor: pool.recoveredMinor,
      profitMinor: pool.profitMinor,
      writtenOffMinor: pool.writtenOffMinor,
      remainingQuantityMicrounits: pool.remainingQuantityMicrounits,
      status: pool.status,
      createdAt: new Date(pool.createdAt),
      updatedAt: new Date(pool.createdAt),
    }]);

    const response = await supertest(app).get('/cost-pools');

    expect(response.status).toBe(200);
    expect(response.body.costPools[0]).toMatchObject({
      profitMinor: 1000,
      writtenOffMinor: 500,
      remainingQuantityMicrounits: 250000,
    });
  });
});
