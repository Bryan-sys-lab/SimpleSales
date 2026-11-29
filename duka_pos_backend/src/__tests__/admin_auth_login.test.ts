import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';
import { verifyAccessToken } from '../lib/jwt';

const mocks = vi.hoisted(() => ({
  prisma: {
    adminKey: { findMany: vi.fn() },
    systemSettings: {
      findUnique: vi.fn(),
      upsert: vi.fn(),
      deleteMany: vi.fn(),
    },
  },
  audit: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: vi.fn(),
}));

vi.mock('../lib/auth_audit', () => ({
  recordAuthAuditEvent: mocks.audit,
}));

vi.mock('../lib/simple_rate_limit', () => ({
  simpleRateLimit: () => (_req: express.Request, _res: express.Response, next: express.NextFunction) => next(),
}));

vi.mock('../middleware/auth', () => ({
  systemAdminMiddleware: (_req: express.Request, _res: express.Response, next: express.NextFunction) => next(),
}));

vi.mock('../lib/observability', () => ({
  log: vi.fn(),
}));

process.env.AUTH_JWT_SECRET = 'test-secret-at-least-32-bytes-long-xxxxxxxx';
process.env.SYSTEM_ADMIN_EMAIL = 'root@example.com';
process.env.SYSTEM_ADMIN_TOKEN = 'test-only-system-admin-token-at-least-24-characters';
process.env.NODE_ENV = 'test';

describe('admin break-glass login', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: adminAuthRoutes } = await import('../routes/admin_auth');
    app = express();
    app.use(express.json());
    app.use('/admin/auth', adminAuthRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.prisma.systemSettings.findUnique.mockResolvedValue(null);
    mocks.prisma.systemSettings.upsert.mockResolvedValue({});
    mocks.prisma.systemSettings.deleteMany.mockResolvedValue({ count: 1 });
  });

  it('does not accept a department PIN on the break-glass endpoint', async () => {
    const response = await supertest(app)
      .post('/admin/auth/login')
      .send({ email: 'admin@example.com', pin: '583021' });

    expect(response.status).toBe(400);
    expect(mocks.prisma.adminKey.findMany).not.toHaveBeenCalled();
  });

  it('keeps the system administrator key as the break-glass login', async () => {
    const response = await supertest(app)
      .post('/admin/auth/login')
      .send({
        email: 'root@example.com',
        masterToken: 'test-only-system-admin-token-at-least-24-characters',
      });

    expect(response.status).toBe(200);
    expect(response.body.role).toBe('super_admin');
    expect(verifyAccessToken(response.body.access_token)).toMatchObject({
      sub: 'super-admin',
      email: 'root@example.com',
      token_use: 'admin',
    });
    expect(mocks.prisma.adminKey.findMany).not.toHaveBeenCalled();
  });
});
