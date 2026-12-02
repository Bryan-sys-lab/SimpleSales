import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';
import { hashPassword, verifyPassword } from '../lib/password';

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
  auth: { sub: 'super-admin', email: 'root@example.com' },
  adminAccess: {
    isSuperAdmin: true,
    department: 'system',
    packages: ['finance', 'hr', 'marketing', 'operations', 'sales', 'support', 'engineering', 'custom'],
    permissions: ['system:read', 'keys:read', 'keys:manage', 'membership:read', 'membership:manage'],
    canRecruit: true,
    canMintKeys: true,
    canAssignTasks: true,
    keyId: null as string | null,
  },
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.d1,
}));

vi.mock('../middleware/auth', () => ({
  systemAdminMiddleware: (req: express.Request, _res: express.Response, next: () => void) => {
    req.auth = mocks.auth;
    (req as express.Request & { adminAccess: unknown }).adminAccess = mocks.adminAccess;
    next();
  },
}));

vi.mock('../lib/simple_rate_limit', () => ({
  simpleRateLimit: () => (_req: express.Request, _res: express.Response, next: express.NextFunction) => next(),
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
    mocks.auth = { sub: 'super-admin', email: 'root@example.com' };
    mocks.adminAccess = {
      isSuperAdmin: true,
      department: 'system',
      packages: ['finance', 'hr', 'marketing', 'operations', 'sales', 'support', 'engineering', 'custom'],
      permissions: ['system:read', 'keys:read', 'keys:manage', 'membership:read', 'membership:manage'],
      canRecruit: true,
      canMintKeys: true,
      canAssignTasks: true,
      keyId: null,
    };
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
    expect(response.body).not.toHaveProperty('email');
    expect(response.body).not.toHaveProperty('phone');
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
    expect(mocks.d1.statements[0].values[9]).toBe(
      JSON.stringify(['sales', 'finance']),
    );
    expect(mocks.d1.statements[0].values[10]).toBe(
      JSON.stringify(response.body.permissions),
    );
    expect(mocks.d1.statements[0].sql).toContain('WHERE NOT EXISTS');
    expect(mocks.d1.statements[0].sql).toContain('password_hash');
    expect(await verifyPassword('123456', String(mocks.d1.statements[0].values[3]))).toBe(true);
    expect(mocks.d1.statements).toHaveLength(2);
    expect(mocks.d1.statements.some((statement) => statement.sql.includes('users'))).toBe(false);
    expect(mocks.prisma.user.findMany).not.toHaveBeenCalled();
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
    expect(mocks.d1.statements[0].sql).toContain('UPDATE admin_keys SET password_hash = ?');
    expect(mocks.d1.statements[0].sql).not.toContain('users');
    expect(await verifyPassword('482619', String(mocks.d1.statements[0].values[0]))).toBe(true);
  });

  it('paginates administrator accounts without exposing identity or PIN hashes', async () => {
    const accounts = ['admin-1', 'admin-2'].map((id) => ({
      id,
      email: `${id}@example.com`,
      phone: '',
      passwordHash: '$2a$12$' + 'a'.repeat(53),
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
    }));
    mocks.prisma.adminKey.findMany.mockResolvedValueOnce(accounts).mockResolvedValueOnce([accounts[1]]);

    const firstPage = await supertest(app).get('/admin/auth/accounts?limit=1');

    expect(firstPage.status).toBe(200);
    expect(firstPage.body.accounts[0]).toMatchObject({ id: 'admin-1', hasPin: true });
    expect(firstPage.body.accounts[0]).not.toHaveProperty('email');
    expect(firstPage.body.accounts[0]).not.toHaveProperty('phone');
    expect(firstPage.body.accounts[0]).not.toHaveProperty('passwordHash');
    expect(firstPage.body.nextCursor).toBe('admin-1');
    expect(mocks.prisma.adminKey.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 2,
    }));

    const secondPage = await supertest(app).get('/admin/auth/accounts?limit=1&cursor=admin-1');

    expect(secondPage.status).toBe(200);
    expect(secondPage.body.accounts.map((account: { id: string }) => account.id)).toEqual(['admin-2']);
    expect(secondPage.body.nextCursor).toBeNull();
    expect(mocks.prisma.adminKey.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      cursor: { id: 'admin-1' },
      skip: 1,
      take: 2,
    }));
  });

  it('lets a signed-in department administrator change their own PIN after verifying the current PIN', async () => {
    const oldHash = await hashPassword('123456');
    mocks.auth = { sub: 'admin:admin-1', email: 'sales@example.com' };
    mocks.adminAccess = {
      isSuperAdmin: false,
      keyId: 'admin-1',
      department: 'Sales',
      packages: ['sales'],
      permissions: ['analytics:read'],
      canRecruit: false,
      canMintKeys: false,
      canAssignTasks: false,
    };
    mocks.prisma.adminKey.findUnique.mockResolvedValue({
      id: 'admin-1',
      email: 'sales@example.com',
      passwordHash: oldHash,
      revokedAt: null,
      expiresAt: new Date(Date.now() + 60_000),
    });

    const response = await supertest(app)
      .post('/admin/auth/change-pin')
      .send({ currentPin: '123456', newPin: '482619' });

    expect(response.status).toBe(200);
    expect(response.body).toEqual({ changed: true });
    expect(mocks.d1.statements[0].sql).toContain('UPDATE admin_keys SET password_hash = ?');
    expect(mocks.d1.statements[0].values[1]).toBe('admin-1');
    expect(mocks.d1.statements[0].values).not.toContain('123456');
    expect(mocks.d1.statements[0].values).not.toContain('482619');
    expect(await verifyPassword('482619', String(mocks.d1.statements[0].values[0]))).toBe(true);
    expect(mocks.audit).toHaveBeenCalledWith(expect.objectContaining({
      eventType: 'admin_pin_changed',
      actorId: 'admin:admin-1',
      outcome: 'success',
    }));
  });

  it('rejects an incorrect current PIN without writing a new hash', async () => {
    mocks.auth = { sub: 'admin:admin-1', email: 'sales@example.com' };
    mocks.adminAccess = {
      isSuperAdmin: false,
      keyId: 'admin-1',
      department: 'Sales',
      packages: ['sales'],
      permissions: ['analytics:read'],
      canRecruit: false,
      canMintKeys: false,
      canAssignTasks: false,
    };
    mocks.prisma.adminKey.findUnique.mockResolvedValue({
      id: 'admin-1',
      email: 'sales@example.com',
      passwordHash: await hashPassword('123456'),
      revokedAt: null,
      expiresAt: new Date(Date.now() + 60_000),
    });

    const response = await supertest(app)
      .post('/admin/auth/change-pin')
      .send({ currentPin: '654321', newPin: '482619' });

    expect(response.status).toBe(401);
    expect(response.body.code).toBe('INVALID_CURRENT_PIN');
    expect(mocks.d1.batch).not.toHaveBeenCalled();
    expect(mocks.audit).toHaveBeenCalledWith(expect.objectContaining({
      eventType: 'admin_pin_change_failure',
      reason: 'invalid_current_pin',
      outcome: 'failure',
    }));
  });
});
