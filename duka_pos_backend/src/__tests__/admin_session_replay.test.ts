import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    tenant: { findUnique: vi.fn() },
    adminAuditLog: { create: vi.fn() },
  },
  database: { prepare: vi.fn() },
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

describe('admin session replay pagination', () => {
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
  });

  it('paginates the merged activity timeline and retains privacy-safe output', async () => {
    const pages = [
      [
        {
          id: 'event-1',
          name: 'app_open',
          at: '2026-11-28T12:00:00.000Z',
          route: '/dashboard',
          device_id: 'a'.repeat(64),
          message: null,
          kind: null,
          action: null,
          diagnostic_id: null,
        },
        {
          id: 'crash-1',
          name: 'diagnostic_error',
          at: '2026-11-28T12:01:00.000Z',
          route: '/sell',
          device_id: 'a'.repeat(64),
          message: 'Network request failed',
          kind: 'error',
          action: 'Submit sale',
          diagnostic_id: 'diagnostic-1',
        },
        {
          id: 'event-2',
          name: 'screen_view',
          at: '2026-11-28T12:02:00.000Z',
          route: '/inventory',
          device_id: 'a'.repeat(64),
          message: null,
          kind: null,
          action: null,
          diagnostic_id: null,
        },
      ],
      [
        {
          id: 'event-2',
          name: 'screen_view',
          at: '2026-11-28T12:02:00.000Z',
          route: '/inventory',
          device_id: 'a'.repeat(64),
          message: null,
          kind: null,
          action: null,
          diagnostic_id: null,
        },
      ],
    ];
    mocks.database.prepare.mockImplementation((query: string) => ({
      bind: () => ({
        first: async () => ({ tenant_id: 'shop-1', device_id: 'a'.repeat(64) }),
        all: async () => ({ results: query.includes('LIMIT ? OFFSET ?') ? pages.shift() : [] }),
      }),
    }));
    mocks.prisma.tenant.findUnique.mockResolvedValue({ id: 'shop-1', shopName: 'Main shop' });

    const firstPage = await supertest(app).get('/admin/sessions/session-123456/replay?limit=2');

    expect(firstPage.status).toBe(200);
    expect(firstPage.body.events.map((event: { id: string }) => event.id)).toEqual(['event-1', 'crash-1']);
    expect(firstPage.body.nextOffset).toBe(2);
    expect(firstPage.body.deviceId).toBe('aaaaaaaaaaaa');
    expect(firstPage.body.events[1]).toMatchObject({
      message: 'Network request failed',
      kind: 'error',
      action: 'Submit sale',
      actorName: null,
      diagnosticId: 'diagnostic-1',
    });

    const secondPage = await supertest(app).get('/admin/sessions/session-123456/replay?limit=2&offset=2');

    expect(secondPage.status).toBe(200);
    expect(secondPage.body.events.map((event: { id: string }) => event.id)).toEqual(['event-2']);
    expect(secondPage.body.nextOffset).toBeNull();
    expect(mocks.prisma.adminAuditLog.create).toHaveBeenCalledTimes(2);
  });
});
