import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    profile: { findUnique: vi.fn() },
    tenant: { findUnique: vi.fn() },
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

describe('system user update D1 batch', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: systemRoutes } = await import('../routes/system');
    app = express();
    app.use(express.json());
    app.use((req, _res, next) => {
      req.auth = { sub: 'system-admin-1' };
      next();
    });
    app.use('/system', systemRoutes);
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
    mocks.prisma.profile.findUnique.mockResolvedValue({
      id: 'profile-1',
      tenantId: 'tenant-1',
      userId: 'user-1',
      role: 'cashier',
      active: true,
      deletedAt: null,
    });
    mocks.prisma.tenant.findUnique.mockResolvedValue({
      id: 'tenant-1',
      deletedAt: new Date('2026-11-25T00:00:00.000Z'),
    });
    mocks.d1.batch.mockResolvedValue([
      {
        meta: { changes: 1 },
        results: [{ id: 'profile-1', tenant_id: 'tenant-1', name: 'Cashier', role: 'cashier', active: 0 }],
      },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
    ]);
  });

  it('updates profile access and writes its audit record atomically', async () => {
    const response = await supertest(app)
      .patch('/system/users/profile-1')
      .send({ active: false });

    expect(response.status).toBe(200);
    expect(response.body.user).toEqual({
      id: 'profile-1',
      tenantId: 'tenant-1',
      role: 'cashier',
      active: false,
    });
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements).toHaveLength(3);
    expect(mocks.d1.statements[0].sql).toContain('RETURNING id, tenant_id, role, active');
    expect(mocks.d1.statements[0].sql).toContain('refresh_token_previous_hash');
    expect(mocks.d1.statements[1].sql).toContain('WHERE changes() = 1');
    expect(mocks.d1.statements[1].values).toContain('system-admin-1');
    expect(mocks.d1.statements[2].sql).toContain('UPDATE auth_sessions');
    expect(mocks.d1.statements[2].sql).toContain("'profile_suspended'");
    expect(mocks.d1.statements[2].values).toContain(1);
  });

  it('does not write an audit record if the profile was removed before update', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 0 }, results: [] },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app)
      .patch('/system/users/profile-1')
      .send({ role: 'manager' });

    expect(response.status).toBe(404);
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements).toHaveLength(3);
    expect(mocks.d1.statements[1].sql).toContain('WHERE changes() = 1');
  });

  it('archives the tenant when its last profile is deleted and retains the login for restoration', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 1 }, results: [{ id: 'profile-1', tenant_id: 'tenant-1' }] },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
    ]);

    const response = await supertest(app).delete('/system/users/profile-1');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      deleted: true,
      profile_id: 'profile-1',
      tenant_archived: true,
    });
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements).toHaveLength(5);
    expect(mocks.d1.statements[0].sql).toContain('refresh_token_expires_at = NULL');
    expect(mocks.d1.statements[1].sql).toContain("'delete_system_user'");
    expect(mocks.d1.statements[2].sql).toContain('NOT EXISTS');
    expect(mocks.d1.statements[2].sql).toContain('deleted_at IS NULL');
    expect(mocks.d1.statements[3].sql).toContain("'delete_tenant'");
    expect(mocks.d1.statements[4].sql).toContain('UPDATE auth_sessions');
    expect(mocks.d1.statements[0].sql).toContain('NOT EXISTS');
    expect(mocks.d1.statements.map(({ sql }) => sql).join('\n')).not.toContain('DELETE FROM users');
  });

  it('keeps the tenant when other profiles remain', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 1 }, results: [{ id: 'profile-1', tenant_id: 'tenant-1' }] },
      { meta: { changes: 1 } },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app).delete('/system/users/profile-1');

    expect(response.status).toBe(200);
    expect(response.body.tenant_archived).toBe(false);
    expect(mocks.d1.statements[2].sql).toContain('NOT EXISTS');
    expect(mocks.d1.statements[4].sql).toContain('UPDATE auth_sessions');
    expect(mocks.d1.statements[0].sql).toContain('owner.user_id IS NOT NULL');
  });

  it('does not remove an owner while other profiles remain and no replacement owner exists', async () => {
    mocks.prisma.profile.findUnique.mockResolvedValue({
      id: 'profile-1',
      tenantId: 'tenant-1',
      userId: 'user-1',
      role: 'admin',
      active: true,
      deletedAt: null,
    });
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 0 }, results: [] },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app).delete('/system/users/profile-1');

    expect(response.status).toBe(409);
    expect(response.body.error).toContain('active owner account');
    expect(mocks.d1.statements[0].sql).toContain("owner.role = 'admin'");
    expect(mocks.d1.statements[0].sql).toContain('NOT EXISTS');
  });

  it('archives a tenant and disables its profiles while retaining their login accounts', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 1 }, results: [{ id: 'tenant-1' }] },
      { meta: { changes: 1 } },
      { meta: { changes: 2 } },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app).delete('/system/tenants/tenant-1');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      deleted: true,
      archived: true,
      tenant_id: 'tenant-1',
      profiles_deactivated: 2,
    });
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements).toHaveLength(4);
    expect(mocks.d1.statements[1].sql).toContain("'delete_tenant'");
    expect(mocks.d1.statements[2].sql).toContain('refresh_token_hash = NULL');
    expect(mocks.d1.statements[3].sql).toContain('UPDATE auth_sessions');
    expect(mocks.d1.statements.map(({ sql }) => sql).join('\n')).not.toContain('DELETE FROM users');
  });

  it('returns not found when the tenant is already archived', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 0 }, results: [] },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app).delete('/system/tenants/tenant-1');

    expect(response.status).toBe(404);
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements[1].sql).toContain('WHERE changes() = 1');
  });

  it('restores an archived user profile when its tenant is active', async () => {
    mocks.prisma.profile.findUnique.mockResolvedValue({
      id: 'profile-1',
      tenantId: 'tenant-1',
      userId: null,
      role: 'cashier',
      deletedAt: new Date('2026-11-25T00:00:00.000Z'),
    });
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 1 }, results: [{ id: 'profile-1', tenant_id: 'tenant-1' }] },
      { meta: { changes: 1 } },
    ]);

    const response = await supertest(app).post('/system/users/profile-1/restore');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({ restored: true, profile_id: 'profile-1' });
    expect(mocks.d1.statements[0].sql).toContain('UPDATE profiles');
    expect(mocks.d1.statements[0].sql).toContain('tenants WHERE id = profiles.tenant_id AND deleted_at IS NULL');
    expect(mocks.d1.statements[1].sql).toContain("'restore_system_user'");
  });

  it('restores an archived tenant only with an owner account, reactivating just that owner', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 1 }, results: [{ id: 'tenant-1' }] },
      { meta: { changes: 1 }, results: [{ id: 'profile-owner' }] },
      { meta: { changes: 1 } },
    ]);

    const response = await supertest(app).post('/system/tenants/tenant-1/restore');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      restored: true,
      tenant_id: 'tenant-1',
      owner_profile_id: 'profile-owner',
    });
    expect(mocks.d1.statements[0].sql).toContain('JOIN users account ON account.id = owner.user_id');
    expect(mocks.d1.statements[0].sql).toContain('account.email = owner.email AND account.email_verified_at IS NOT NULL');
    expect(mocks.d1.statements[1].sql).toContain('ORDER BY owner.created_at ASC, owner.id ASC');
    expect(mocks.d1.statements[1].sql).toContain('SET user_id =');
    expect(mocks.d1.statements[1].sql).toContain('account.email = profiles.email AND account.email_verified_at IS NOT NULL');
    expect(mocks.d1.statements[2].sql).toContain("'restore_tenant'");
  });

  it('leaves archived tenant untouched when its owner account is unavailable', async () => {
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 0 }, results: [] },
      { meta: { changes: 0 }, results: [] },
      { meta: { changes: 0 } },
    ]);

    const response = await supertest(app).post('/system/tenants/tenant-1/restore');

    expect(response.status).toBe(409);
    expect(response.body.error).toContain('owner login account is unavailable');
    expect(mocks.d1.statements[0].sql).toContain('JOIN users account ON account.id = owner.user_id');
    expect(mocks.d1.statements[0].sql).toContain('account.email = owner.email AND account.email_verified_at IS NOT NULL');
  });
});
