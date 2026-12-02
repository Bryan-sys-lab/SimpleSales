import express from 'express';
import supertest from 'supertest';
import { beforeEach, describe, expect, it, vi } from 'vitest';

process.env.AUTH_JWT_SECRET = 'test-secret-at-least-32-bytes-long-xxxxxxxx';
process.env.NODE_ENV = 'test';

const mocks = vi.hoisted(() => ({
  verifyAccessToken: vi.fn(),
  verifyStaffSessionToken: vi.fn(),
  profileFindMany: vi.fn(),
  profileFindFirst: vi.fn(),
  userFindUnique: vi.fn(),
  tenantSubscriptionFindUnique: vi.fn(),
  adminKeyFindUnique: vi.fn(),
  authSessionFindUnique: vi.fn(),
  deviceAuthorizationFindUnique: vi.fn(),
  isAccessTokenRevoked: vi.fn(),
}));

vi.mock('../lib/jwt', () => ({
  verifyAccessToken: mocks.verifyAccessToken,
  verifyStaffSessionToken: mocks.verifyStaffSessionToken,
}));
vi.mock('../lib/prisma', () => ({
  prisma: {
    profile: {
      findMany: mocks.profileFindMany,
      findFirst: mocks.profileFindFirst,
    },
    user: { findUnique: mocks.userFindUnique },
    tenantSubscription: { findUnique: mocks.tenantSubscriptionFindUnique },
    adminKey: { findUnique: mocks.adminKeyFindUnique },
    authSession: { findUnique: mocks.authSessionFindUnique },
    deviceAuthorization: { findUnique: mocks.deviceAuthorizationFindUnique },
  },
}));
vi.mock('../lib/access_token_revocation', () => ({
  isAccessTokenRevoked: mocks.isAccessTokenRevoked,
  revokeAccessToken: vi.fn(),
}));

describe('auth middleware staff bootstrap', () => {
  beforeEach(() => {
    mocks.isAccessTokenRevoked.mockReset().mockResolvedValue(false);
  });

  it('keeps administrator sessions out of shop profile lookup and reports stale admin routes clearly',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      mocks.verifyAccessToken.mockReset().mockReturnValue({
        sub: 'admin:admin-1',
        token_use: 'admin',
      });
      mocks.profileFindMany.mockReset();

      const app = express();
      app.use('/api', authMiddleware);

      const staleAdminRoute = await supertest(app)
        .delete('/api/admin/auth/keys/admin-1')
        .set('authorization', 'Bearer admin-token');
      expect(staleAdminRoute.status).toBe(404);
      expect(staleAdminRoute.body.code).toBe('ADMIN_ROUTE_NOT_FOUND');

      const shopRoute = await supertest(app)
        .get('/api/products')
        .set('authorization', 'Bearer admin-token');
      expect(shopRoute.status).toBe(403);
      expect(shopRoute.body.code).toBe('ADMIN_TOKEN_SCOPE');
      expect(mocks.profileFindMany).not.toHaveBeenCalled();
    });

  it('allows department admins to use only their own profile endpoints', async () => {
    const { systemAdminMiddleware } = await import('../middleware/auth');
    mocks.verifyAccessToken.mockReset().mockReturnValue({
      sub: 'admin:admin-1',
      email: 'admin@example.com',
      token_use: 'admin',
    });
    mocks.adminKeyFindUnique.mockReset().mockResolvedValue({
      id: 'admin-1',
      email: 'admin@example.com',
      department: 'Sales',
      packages: ['sales'],
      permissions: ['analytics:read'],
      canRecruit: false,
      canMintKeys: false,
      canAssignTasks: false,
      expiresAt: new Date(Date.now() + 60_000),
      revokedAt: null,
    });

    const app = express();
    app.use('/api', systemAdminMiddleware);
    app.use('/api/admin/profile', (_req, res) => res.status(204).end());
    const requests = [
      supertest(app).get('/api/admin/profile'),
      supertest(app).patch('/api/admin/profile').send({ displayName: 'Ada' }),
      supertest(app).post('/api/admin/profile/photo/upload-url').send({}),
      supertest(app).post('/api/admin/profile/photo/confirm').send({}),
      supertest(app).delete('/api/admin/profile/photo'),
    ];

    for (const request of requests) {
      const response = await request.set('authorization', 'Bearer admin-token');
      expect(response.status).toBe(204);
    }
  });

  it('rejects a revoked administrator access token before loading account permissions', async () => {
    const { systemAdminMiddleware } = await import('../middleware/auth');
    mocks.verifyAccessToken.mockReset().mockReturnValue({
      sub: 'admin:admin-1',
      email: 'admin@example.com',
      token_use: 'admin',
      jti: 'revoked-jti',
      exp: Math.floor(Date.now() / 1000) + 3600,
    });
    mocks.isAccessTokenRevoked.mockReset().mockResolvedValue(true);
    mocks.adminKeyFindUnique.mockReset();

    const app = express();
    app.use('/api', systemAdminMiddleware);
    app.get('/api/admin/profile', (_req, res) => res.status(204).end());
    const response = await supertest(app)
      .get('/api/admin/profile')
      .set('authorization', 'Bearer revoked-token');

    expect(response.status).toBe(401);
    expect(mocks.adminKeyFindUnique).not.toHaveBeenCalled();
  });

  it('allows the tenant-scoped staff PIN bootstrap without a bearer token',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      const app = express();
      app.use(express.json());
      app.use('/api', authMiddleware);
      app.post('/api/tenant/staff/authenticate', (_req, res) => {
        res.status(204).end();
      });

      const response = await supertest(app)
        .post('/api/tenant/staff/authenticate')
        .set('x-tenant-id', 'tenant-1')
        .send({ username: 'cashier', pin: '1234' });

      expect(response.status).toBe(204);
      expect(mocks.verifyAccessToken).not.toHaveBeenCalled();
    });

  it('accepts an active staff session only for the tenant security upload route', async () => {
    const { authMiddleware } = await import('../middleware/auth');
    mocks.verifyStaffSessionToken.mockReset().mockReturnValue({
      sub: 'profile-1',
      profileId: 'profile-1',
      tenantId: 'tenant-1',
      deviceId: 'device-install-1234567890',
      jti: 'staff-session-1',
      pin_cv: 2,
    });
    mocks.deviceAuthorizationFindUnique.mockReset().mockResolvedValue({
      status: 'active',
      revokedAt: null,
    });
    mocks.authSessionFindUnique.mockReset().mockResolvedValue(null);
    mocks.profileFindFirst.mockReset().mockResolvedValue({
      id: 'profile-1',
      tenantId: 'tenant-1',
      role: 'cashier',
      name: 'Amina',
      pinCredentialVersion: 2,
    });
    mocks.verifyAccessToken.mockClear();

    const app = express();
    app.use(express.json());
    app.use('/api', authMiddleware);
    app.post('/api/tenant/security-events', (req, res) => {
      res.json({ user: req.user, auth: req.auth });
    });

    const response = await supertest(app)
      .post('/api/tenant/security-events')
      .set('authorization', 'Bearer staff-token')
      .set('x-tenant-id', 'tenant-1')
      .send({});

    expect(response.status).toBe(200);
    expect(response.body.user).toEqual({
      id: 'profile-1',
      tenantId: 'tenant-1',
      role: 'cashier',
      name: 'Amina',
    });
    expect(response.body.auth).toMatchObject({
      sub: 'profile-1',
      token_use: 'staff',
      deviceId: 'device-install-1234567890',
    });
    expect(mocks.verifyAccessToken).not.toHaveBeenCalled();
  });

  it('still requires a bearer token for an unscoped protected request',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      const app = express();
      app.use(express.json());
      app.use('/api', authMiddleware);
      app.get('/api/tenant/staff', (_req, res) => {
        res.status(204).end();
      });
      app.use((error: any, _req: any, res: any, _next: any) => {
        res.status(error.status ?? 500).json({ error: error.message });
      });

      const response = await supertest(app).get('/api/tenant/staff');
      expect(response.status).toBe(401);
      expect(response.body.error).toBe('Missing bearer token');
    });

  it('distinguishes a revoked account from a first-time account without profiles',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      mocks.verifyAccessToken.mockReset().mockReturnValue({
        sub: 'user-1',
        token_use: 'access',
      });
      mocks.profileFindMany.mockReset().mockResolvedValue([]);
      mocks.profileFindFirst.mockReset().mockResolvedValue({ id: 'old-profile' });
      mocks.userFindUnique.mockReset().mockResolvedValue({ id: 'user-1' });

      const app = express();
      app.use('/api', authMiddleware);

      const response = await supertest(app)
        .get('/api/products')
        .set('authorization', 'Bearer user-token');

      expect(response.status).toBe(403);
      expect(response.body.code).toBe('ACCOUNT_ACCESS_REVOKED');

      mocks.profileFindFirst.mockResolvedValue(null);
      const firstTimeApp = express();
      firstTimeApp.use('/api', authMiddleware);
      const firstTime = await supertest(firstTimeApp)
        .get('/api/products')
        .set('authorization', 'Bearer user-token');

      expect(firstTime.status).toBe(403);
      expect(firstTime.body.code).toBe('PROFILE_REQUIRED');
    });

  it('reports a profile-specific revocation when another shop remains active',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      mocks.verifyAccessToken.mockReset().mockReturnValue({
        sub: 'user-1',
        token_use: 'access',
      });
      mocks.profileFindMany.mockReset().mockResolvedValue([{
        id: 'profile-2',
        tenantId: 'tenant-2',
        role: 'admin',
        name: 'Owner',
        tenant: { shopName: 'Shop 2' },
      }]);
      mocks.profileFindFirst.mockReset().mockResolvedValue({ id: 'old-profile' });

      const app = express();
      app.use('/api', authMiddleware);
      app.get('/api/products', (_req, res) => res.status(204).end());

      const response = await supertest(app)
        .get('/api/products')
        .set('authorization', 'Bearer user-token')
        .set('x-tenant-id', 'tenant-1');

      expect(response.status).toBe(403);
      expect(response.body.code).toBe('PROFILE_ACCESS_REVOKED');
      expect(mocks.profileFindFirst).toHaveBeenCalledWith({
        where: { userId: 'user-1', tenantId: 'tenant-1' },
        select: { id: true },
      });
    });

  it('rejects an existing access token after its tenant has been archived', async () => {
    const { authMiddleware } = await import('../middleware/auth');
    mocks.verifyAccessToken.mockReset().mockReturnValue({
      sub: 'user-1',
      token_use: 'access',
    });
    mocks.profileFindMany.mockReset().mockResolvedValue([{
      id: 'active-profile',
      tenantId: 'active-tenant',
      role: 'admin',
      name: 'Owner',
      tenant: { shopName: 'Active Shop' },
    }]);
    mocks.profileFindFirst.mockReset().mockResolvedValue({ id: 'archived-profile' });

    const app = express();
    app.use('/api', authMiddleware);

    const response = await supertest(app)
      .get('/api/products')
      .set('authorization', 'Bearer still-valid-signature')
      .set('x-tenant-id', 'archived-tenant');

    expect(response.status).toBe(403);
    expect(response.body.code).toBe('PROFILE_ACCESS_REVOKED');
    expect(mocks.profileFindMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ tenant: { deletedAt: null } }),
    }));
  });

  it('keeps the bootstrap exception when middleware is applied twice',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      const app = express();
      app.use(express.json());
      const tenant = express.Router();
      tenant.use(authMiddleware);
      tenant.post('/staff/authenticate', (_req, res) => {
        res.status(204).end();
      });
      app.use('/api/tenant', authMiddleware, tenant);
      app.use((error: any, _req: any, res: any, _next: any) => {
        res.status(error.status ?? 500).json({ error: error.message });
      });

      const response = await supertest(app)
        .post('/api/tenant/staff/authenticate')
        .set('x-tenant-id', 'tenant-1')
        .send({ username: 'cashier', pin: '1234' });

      expect(response.status).toBe(204);
      expect(mocks.verifyAccessToken).not.toHaveBeenCalled();
    });

  it('allows device sessions to use app sales, backup, and payment routes only within the allowlist',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      mocks.verifyAccessToken.mockReturnValue({ sub: 'user-1', token_use: 'device' });
      mocks.profileFindMany.mockResolvedValue([{
        id: 'profile-1',
        tenantId: 'tenant-1',
        role: 'admin',
        name: 'Owner',
        tenant: { shopName: 'Shop' },
      }]);
      mocks.tenantSubscriptionFindUnique.mockResolvedValue({
        status: 'active',
        currentPeriodEnd: null,
        graceUntil: null,
        priceMinor: null,
        currency: 'KES',
        billingInterval: 'monthly',
      });

      const app = express();
      app.use('/api', authMiddleware);
      app.post('/api/sales/sync', (_req, res) => res.status(204).end());
      app.post('/api/backups/full', (_req, res) => res.status(204).end());
      app.post('/api/payments/initiate', (_req, res) => res.status(204).end());
      app.get('/api/owner-transactions', (_req, res) => res.status(204).end());

      for (const path of [
        '/api/sales/sync',
        '/api/backups/full',
        '/api/payments/initiate',
      ]) {
        const response = await supertest(app)
          .post(path)
          .set('authorization', 'Bearer device-token')
          .set('x-tenant-id', 'tenant-1');
        expect(response.status, path).toBe(204);
      }

      const restricted = await supertest(app)
        .get('/api/owner-transactions')
        .set('authorization', 'Bearer device-token')
        .set('x-tenant-id', 'tenant-1');
      expect(restricted.status).toBe(204);
    });

  it('allows a newly verified device session to claim a voucher while the tenant is paywalled',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      mocks.verifyAccessToken.mockReset().mockReturnValue({ sub: 'user-1', token_use: 'device' });
      mocks.profileFindMany.mockReset().mockResolvedValue([{
        id: 'profile-1',
        tenantId: 'tenant-1',
        role: 'admin',
        name: 'Owner',
        tenant: { shopName: 'Shop' },
      }]);
      mocks.tenantSubscriptionFindUnique.mockReset().mockResolvedValue(null);

      const app = express();
      app.use('/api', authMiddleware);
      app.post('/api/auth/voucher/claim', authMiddleware, (_req, res) => res.status(204).end());

      const response = await supertest(app)
        .post('/api/auth/voucher/claim')
        .set('authorization', 'Bearer device-token')
        .set('x-tenant-id', 'tenant-1');

      expect(response.status).toBe(204);
      expect(mocks.tenantSubscriptionFindUnique).not.toHaveBeenCalled();
    });

  it('allows an owner to restore an encrypted backup while paywalled, but still gates other shop reads',
    async () => {
      const { authMiddleware } = await import('../middleware/auth');
      mocks.verifyAccessToken.mockReset().mockReturnValue({ sub: 'user-1', token_use: 'device' });
      mocks.profileFindMany.mockReset().mockResolvedValue([{
        id: 'profile-1',
        tenantId: 'tenant-1',
        role: 'admin',
        name: 'Owner',
        tenant: { shopName: 'Shop' },
      }]);
      mocks.tenantSubscriptionFindUnique.mockReset().mockResolvedValue(null);

      const app = express();
      app.use('/api', authMiddleware);
      app.get('/api/backups/full', (_req, res) => res.status(204).end());
      app.get('/api/tenant/settings', (_req, res) => res.status(204).end());

      const backup = await supertest(app)
        .get('/api/backups/full')
        .set('authorization', 'Bearer device-token')
        .set('x-tenant-id', 'tenant-1');
      expect(backup.status).toBe(204);

      const settings = await supertest(app)
        .get('/api/tenant/settings')
        .set('authorization', 'Bearer device-token')
        .set('x-tenant-id', 'tenant-1');
      expect(settings.status).toBe(402);
    });
});
