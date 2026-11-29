import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';
import { verifyPassword } from '../lib/password';

const mocks = vi.hoisted(() => ({
  prisma: {
    adminKey: {
      findUnique: vi.fn(),
      findFirst: vi.fn(),
      findMany: vi.fn(),
    },
    user: {
      findMany: vi.fn(),
    },
    systemSettings: {
      deleteMany: vi.fn(),
    },
  },
  d1: {
    statements: [] as Array<{ sql: string; values: unknown[] }>,
    prepare: vi.fn(),
    batch: vi.fn(),
  },
  audit: vi.fn(),
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.d1,
}));

vi.mock('../middleware/auth', () => ({
  systemAdminMiddleware: (req: express.Request, _res: express.Response, next: () => void) => {
    req.auth = { sub: 'super-admin', email: 'root@example.com' };
    (req as express.Request & { adminAccess: unknown }).adminAccess = {
      isSuperAdmin: true,
      packages: ['finance', 'hr', 'marketing', 'operations', 'sales', 'support', 'engineering', 'custom'],
      permissions: ['system:read', 'keys:read', 'keys:manage', 'membership:read', 'membership:manage'],
      canRecruit: true,
      canMintKeys: true,
      canAssignTasks: true,
    };
    next();
  },
}));

vi.mock('../lib/auth_audit', () => ({
  recordAuthAuditEvent: mocks.audit,
}));

describe('admin account package assignment', () => {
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
    mocks.prisma.adminKey.findMany.mockResolvedValue([]);
    mocks.prisma.adminKey.findFirst.mockResolvedValue(null);
    mocks.prisma.user.findMany.mockResolvedValue([]);
    mocks.prisma.systemSettings.deleteMany.mockResolvedValue({ count: 0 });
    mocks.d1.statements.length = 0;
    mocks.d1.prepare.mockImplementation((sql: string) => ({
      bind: (...values: unknown[]) => {
        const statement = { sql, values };
        mocks.d1.statements.push(statement);
        return statement;
      },
    }));
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
    ]);
  });

  it('persists combined package scopes and extra permissions on a new account', async () => {
    const response = await supertest(app)
      .post('/admin/auth/accounts')
      .send({
        email: 'sales@example.com',
        phone: '+254700000000',
        pin: '123456',
        department: 'Sales',
        role: 'manager',
        packages: ['sales', 'finance'],
        permissions: ['keys:read'],
        expiresInDays: 90,
      });

    expect(response.status).toBe(201);
    expect(response.body.hasPin).toBe(true);
    expect(response.body).not.toHaveProperty('key');
    expect(response.body.packages).toEqual(['sales', 'finance']);
    expect(response.body.permissions).toEqual([
      'analytics:read',
      'commercial:read',
      'configuration:read',
      'billing:manage',
      'membership:read',
      'membership:manage',
      'tenants:read',
      'keys:read',
    ]);
    expect(mocks.d1.statements[0].values[8]).toBe(
      JSON.stringify(['sales', 'finance']),
    );
    expect(mocks.d1.statements[0].values[9]).toBe(
      JSON.stringify(response.body.permissions),
    );
    expect(mocks.d1.statements[0].sql).toContain('WHERE NOT EXISTS');
    expect(mocks.d1.statements[2].sql).toContain('INSERT INTO users');
    expect(mocks.d1.statements[2].sql).toContain('password_hash');
    expect(await verifyPassword('123456', String(mocks.d1.statements[2].values[2]))).toBe(true);
  });

  it('prevents creating duplicate administrator access for an email', async () => {
    mocks.prisma.adminKey.findFirst.mockResolvedValue({ id: 'existing-admin' });

    const response = await supertest(app)
      .post('/admin/auth/accounts')
      .send({
        email: 'sales@example.com',
        pin: '123456',
        department: 'Sales',
        packages: ['sales'],
        permissions: [],
      });

    expect(response.status).toBe(409);
    expect(response.body.error).toContain('already exists');
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('handles a duplicate account created concurrently', async () => {
    mocks.d1.batch.mockResolvedValueOnce([
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app)
      .post('/admin/auth/accounts')
      .send({
        email: 'sales@example.com',
        pin: '123456',
        department: 'Sales',
        packages: ['sales'],
        permissions: [],
      });

    expect(response.status).toBe(409);
    expect(response.body.error).toContain('already exists');
  });

  it('rejects scopes that are not in the access catalog', async () => {
    const response = await supertest(app)
      .post('/admin/auth/accounts')
      .send({
        email: 'sales@example.com',
        phone: '+254700000000',
        pin: '123456',
        department: 'Sales',
        packages: ['sales'],
        permissions: ['system:root'],
      });

    expect(response.status).toBe(400);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('lets an administrator set a PIN on an existing account without returning its hash', async () => {
    const account = {
      id: 'admin-1',
      email: 'legacy@example.com',
      department: 'Sales',
      role: 'manager',
      packages: ['sales'],
      permissions: [],
      canRecruit: false,
      canMintKeys: false,
      canAssignTasks: false,
      parentKeyId: null,
    };
    mocks.prisma.adminKey.findUnique
      .mockResolvedValueOnce(account)
      .mockResolvedValueOnce(account);

    const response = await supertest(app)
      .patch('/admin/auth/accounts/admin-1')
      .send({ pin: '482619' });

    expect(response.status).toBe(200);
    expect(response.body.account).not.toHaveProperty('passwordHash');
    expect(mocks.d1.statements[0].sql).toContain('INSERT INTO users');
    expect(mocks.d1.statements[0].sql).toContain('failed_login_attempts = 0');
    expect(mocks.d1.statements[0].sql).toContain('locked_until = NULL');
    expect(await verifyPassword('482619', String(mocks.d1.statements[0].values[2]))).toBe(true);
  });

  it('reports PIN setup without exposing stored hashes in the accounts list', async () => {
    mocks.prisma.adminKey.findMany.mockResolvedValue([{
      id: 'admin-1',
      email: 'sales@example.com',
      phone: '',
      department: 'Sales',
      role: 'manager',
      packages: ['sales'],
      permissions: [],
      canRecruit: false,
      canMintKeys: false,
      canAssignTasks: false,
      parentKeyId: null,
      parent: null,
      createdBy: 'super-admin',
      createdAt: new Date(),
      usedAt: null,
      expiresAt: new Date(Date.now() + 60_000),
      revokedAt: null,
    }]);
    mocks.prisma.user.findMany.mockResolvedValue([{
      email: 'sales@example.com',
      emailVerifiedAt: new Date(),
    }]);

    const response = await supertest(app).get('/admin/auth/accounts');

    expect(response.status).toBe(200);
    expect(response.body.accounts[0]).toMatchObject({ email: 'sales@example.com', hasPin: true });
    expect(response.body.accounts[0]).not.toHaveProperty('passwordHash');
  });
});
