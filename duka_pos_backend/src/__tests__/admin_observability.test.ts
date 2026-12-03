import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    telemetryEvent: { count: vi.fn(), groupBy: vi.fn(), findMany: vi.fn() },
    deviceDiagnostic: { count: vi.fn(), findMany: vi.fn() },
    deviceCrashEntry: { groupBy: vi.fn() },
    churnSnapshot: { findMany: vi.fn() },
    tenant: { findMany: vi.fn() },
    sale: { groupBy: vi.fn(), findMany: vi.fn(), aggregate: vi.fn() },
    $queryRaw: vi.fn(),
  },
  database: { prepare: vi.fn(), batch: vi.fn() },
  statement: { bind: vi.fn(), all: vi.fn() },
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.database,
}));
vi.mock('../middleware/auth', () => ({
  authMiddleware: (_req: unknown, _res: unknown, next: () => void) => next(),
  requireRole: () => (_req: unknown, _res: unknown, next: () => void) => next(),
  systemAdminMiddleware: (req: express.Request, _res: unknown, next: () => void) => {
    req.auth = { sub: 'admin-1' };
    next();
  },
}));
vi.mock('../services/payhero', () => ({
  registerPaymentChannel: vi.fn(),
}));
vi.mock('../lib/email_sender', () => ({
  createCloudflareEmailTransport: () => ({ configured: false, send: vi.fn() }),
}));
vi.mock('../lib/entitlements', () => ({
  generateVoucher: vi.fn(),
}));

describe('admin observability summaries', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: adminRoutes } = await import('../routes/admin');
    app = express();
    app.use(express.json());
    app.use('/admin', adminRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.database.prepare.mockReturnValue(mocks.statement);
    mocks.statement.bind.mockReturnValue(mocks.statement);
    mocks.statement.all.mockResolvedValue({
      results: [{ hour: '2026-11-23T12:00:00Z', count: 7 }],
    });
    mocks.prisma.$queryRaw.mockResolvedValue([
      { total_minor: 0, profit_minor: 0 },
    ]);
  });

  it('returns an aggregate telemetry trend and top event types', async () => {
    mocks.prisma.telemetryEvent.count.mockResolvedValue(7);
    mocks.prisma.telemetryEvent.groupBy.mockResolvedValue([
      { name: 'app_open', _count: { _all: 5 } },
      { name: 'screen_view', _count: { _all: 2 } },
    ]);

    const response = await supertest(app).get('/admin/observability/telemetry?range=24h');

    expect(response.status).toBe(200);
    expect(response.body.eventCount).toBe(7);
    expect(response.body.eventTypes).toEqual([
      { name: 'app_open', count: 5 },
      { name: 'screen_view', count: 2 },
    ]);
    expect(response.body.trend).toEqual([{ hour: '2026-11-23T12:00:00Z', count: 7 }]);
    expect(mocks.database.prepare).toHaveBeenCalledOnce();
  });

  it('returns per-domain sync states without device or tenant identifiers', async () => {
    mocks.statement.all.mockResolvedValueOnce({
      results: [{
        domain: 'sales',
        reporting_devices: 3,
        successful_devices: 2,
        failed_devices: 1,
        last_attempt_at: '2026-11-29T10:00:00.000Z',
        attempts: 8,
        failures: 2,
        last_failure_at: '2026-11-29T09:00:00.000Z',
      }],
    });

    const response = await supertest(app).get('/admin/observability/sync-health?range=7d');

    expect(response.status).toBe(200);
    expect(response.body.range).toBe('7d');
    expect(response.body.domains).toHaveLength(22);
    expect(response.body.domains.find((domain: { domain: string }) => domain.domain === 'sales')).toEqual({
      domain: 'sales',
      reportingDevices: 3,
      latestSuccessDevices: 2,
      latestFailureDevices: 1,
      latestAttemptAt: '2026-11-29T10:00:00.000Z',
      attempts: 8,
      failures: 2,
      latestFailureAt: '2026-11-29T09:00:00.000Z',
    });
    expect(response.body.domains[0]).not.toHaveProperty('deviceId');
    expect(response.body.domains[0]).not.toHaveProperty('tenantId');
    expect(mocks.database.prepare).toHaveBeenCalledOnce();
    const bindArgs = mocks.statement.bind.mock.calls[0];
    expect(bindArgs[0]).toEqual(expect.any(String));
    expect(bindArgs.slice(1, 3)).toEqual(['owner_sync_success', 'owner_sync_failure']);
    expect(bindArgs).toContain('/sync/sales');
    expect(bindArgs.length).toBe(29);
  });

  it('rejects unsupported sync-health windows without querying D1', async () => {
    const response = await supertest(app).get('/admin/observability/sync-health?range=90d');

    expect(response.status).toBe(400);
    expect(mocks.database.prepare).not.toHaveBeenCalled();
  });

  it('returns device totals and failure counts by kind', async () => {
    mocks.prisma.deviceDiagnostic.count.mockResolvedValue(3);
    mocks.prisma.deviceCrashEntry.groupBy.mockResolvedValue([
      { kind: 'crash', _count: { _all: 2 } },
      { kind: 'error', _count: { _all: 4 } },
    ]);

    const response = await supertest(app).get('/admin/observability/diagnostics?range=7d');

    expect(response.status).toBe(200);
    expect(response.body.deviceCount).toBe(3);
    expect(response.body.entries).toEqual([
      { kind: 'crash', count: 2 },
      { kind: 'error', count: 4 },
    ]);
  });

  it('includes the linked shop in each diagnostics list row', async () => {
    mocks.prisma.deviceDiagnostic.findMany.mockResolvedValue([{
      id: 'diagnostic-1',
      deviceId: 'hashed-device',
      tenantId: 'tenant-1',
      tenant: { id: 'tenant-1', shopName: 'Shop One' },
      platform: 'android',
      osVersion: '14',
      appVersion: '1.0.0',
      buildNumber: '10',
      locale: 'en',
      manufacturer: 'Example',
      model: 'Phone',
      crashCount: 1,
      errorCount: 0,
      warningCount: 0,
      firstSeen: new Date('2026-11-25T10:00:00.000Z'),
      lastSeen: new Date('2026-11-25T10:00:00.000Z'),
      crashes: [],
    }]);

    const response = await supertest(app).get('/admin/diagnostics');

    expect(response.status).toBe(200);
    expect(response.body.diagnostics[0]).toMatchObject({
      tenantId: 'tenant-1',
      tenant: { id: 'tenant-1', shopName: 'Shop One' },
    });
    expect(mocks.prisma.deviceDiagnostic.findMany).toHaveBeenCalledWith(
      expect.objectContaining({
        include: expect.objectContaining({
          tenant: { select: { id: true, shopName: true } },
        }),
      }),
    );
  });

  it('advances churn risk as a shop stays inactive between app reports', async () => {
    mocks.prisma.churnSnapshot.findMany.mockResolvedValue([{
      id: 'snapshot-1',
      tenantId: 'tenant-1',
      tenant: { id: 'tenant-1', shopName: 'Shop One' },
      daysSinceLastActive: 0,
      risk: 'none',
      score: 0,
      computedAt: new Date(Date.now() - 8 * 24 * 60 * 60 * 1000),
    }]);

    const response = await supertest(app).get('/admin/churn');

    expect(response.status).toBe(200);
    expect(response.body.snapshots[0]).toMatchObject({
      daysSinceLastActive: 8,
      risk: 'medium',
      score: 0.6,
    });
  });

  it('limits tenant results and reports 30-day sale activity separately from all-time counts', async () => {
    mocks.prisma.tenant.findMany.mockResolvedValue([{
      id: 'tenant-1',
      shopName: 'Shop One',
      createdAt: new Date('2026-11-20T00:00:00.000Z'),
      deletedAt: null,
      profiles: [],
      _count: { profiles: 3, sales: 42 },
    }]);
    mocks.prisma.sale.groupBy.mockResolvedValue([{
      tenantId: 'tenant-1',
      _count: { _all: 5 },
      _max: { createdAt: new Date('2026-11-25T10:00:00.000Z') },
    }]);

    const response = await supertest(app).get('/admin/tenants?limit=1&activity=30d');

    expect(response.status).toBe(200);
    expect(response.body.tenants).toEqual([{
      id: 'tenant-1',
      shopName: 'Shop One',
      createdAt: '2026-11-20T00:00:00.000Z',
      deletedAt: null,
      ownerName: null,
      ownerProfilePhotoUrl: null,
      ownerAccountLinked: false,
      ownerAccountRestorable: false,
      _count: { profiles: 3, sales: 42 },
      activity30d: { salesCount: 5, lastSaleAt: '2026-11-25T10:00:00.000Z' },
    }]);
    expect(response.body.nextCursor).toBeNull();
    expect(mocks.prisma.tenant.findMany).toHaveBeenCalledWith(expect.objectContaining({
      take: 2,
      where: { deletedAt: null },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    }));
    expect(mocks.prisma.sale.groupBy).toHaveBeenCalledWith(expect.objectContaining({
      by: ['tenantId'],
      _count: { _all: true },
      _max: { createdAt: true },
      where: {
        tenantId: { in: ['tenant-1'] },
        createdAt: { gte: expect.any(Date) },
      },
    }));
  });

  it('rejects malformed tenant limits without querying the directory', async () => {
    const response = await supertest(app).get('/admin/tenants?limit=0');

    expect(response.status).toBe(400);
    expect(mocks.prisma.tenant.findMany).not.toHaveBeenCalled();
  });

  it('paginates archived tenants without losing the archive timestamp', async () => {
    mocks.prisma.tenant.findMany.mockResolvedValue([
      {
        id: 'tenant-older',
        shopName: 'Archived Shop',
        createdAt: new Date('2026-11-20T00:00:00.000Z'),
        deletedAt: new Date('2026-11-24T00:00:00.000Z'),
        profiles: [],
        _count: { profiles: 0, sales: 12 },
      },
      {
        id: 'tenant-next',
        shopName: 'Next Archived Shop',
        createdAt: new Date('2026-11-19T00:00:00.000Z'),
        deletedAt: new Date('2026-11-23T00:00:00.000Z'),
        profiles: [],
        _count: { profiles: 0, sales: 3 },
      },
    ]);

    const response = await supertest(app)
      .get('/admin/tenants?status=archived&cursor=tenant-current&limit=1');

    expect(response.status).toBe(200);
    expect(response.body.tenants).toEqual([{
      id: 'tenant-older',
      shopName: 'Archived Shop',
      createdAt: '2026-11-20T00:00:00.000Z',
      deletedAt: '2026-11-24T00:00:00.000Z',
      ownerName: null,
      ownerProfilePhotoUrl: null,
      ownerAccountLinked: false,
      ownerAccountRestorable: false,
      _count: { profiles: 0, sales: 12 },
    }]);
    expect(response.body.nextCursor).toBe('tenant-older');
    expect(mocks.prisma.tenant.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { deletedAt: { not: null } },
      cursor: { id: 'tenant-current' },
      skip: 1,
      take: 2,
    }));
  });

  it('rejects invalid tenant status filters without querying the directory', async () => {
    const response = await supertest(app).get('/admin/tenants?status=deleted');

    expect(response.status).toBe(400);
    expect(mocks.prisma.tenant.findMany).not.toHaveBeenCalled();
  });

  it('paginates sales while returning totals for the complete filtered result set', async () => {
    mocks.prisma.sale.findMany.mockResolvedValue([
      {
        id: 'sale-2',
        createdAt: new Date('2026-11-25T10:00:00.000Z'),
        tenantId: 'tenant-1',
        total: 20,
        profit: 6,
        tenant: { id: 'tenant-1', shopName: 'Shop One' },
      },
      {
        id: 'sale-1',
        createdAt: new Date('2026-11-24T10:00:00.000Z'),
        tenantId: 'tenant-1',
        total: 10,
        profit: 2,
        tenant: { id: 'tenant-1', shopName: 'Shop One' },
      },
    ]);
    mocks.prisma.sale.aggregate.mockResolvedValue({
      _count: { _all: 2 },
      _sum: { total: 30, profit: 8 },
    });

    const response = await supertest(app).get(
      '/admin/sales?from=2026-11-01T00%3A00%3A00.000Z&to=2026-11-30T23%3A59%3A59.999Z&limit=1',
    );

    expect(response.status).toBe(200);
    expect(response.body.sales).toHaveLength(1);
    expect(response.body.nextCursor).toBe('sale-2');
    expect(response.body.summary).toEqual({ total: 30, profit: 8, transactions: 2 });
    expect(mocks.prisma.sale.findMany).toHaveBeenCalledWith(expect.objectContaining({
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 2,
    }));
    expect(mocks.prisma.sale.aggregate).toHaveBeenCalledWith(expect.objectContaining({
      _count: { _all: true },
      where: expect.objectContaining({
        createdAt: {
          gte: new Date('2026-11-01T00:00:00.000Z'),
          lte: new Date('2026-11-30T23:59:59.999Z'),
        },
      }),
    }));
  });
});
