import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    user: { findMany: vi.fn() },
    profile: { findMany: vi.fn() },
    tenant: { findMany: vi.fn() },
  },
  database: {
    prepare: vi.fn(),
    batch: vi.fn(),
  },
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

describe('admin user directories', () => {
  let app: express.Express;

  beforeAll(async () => {
    const [{ default: adminRoutes }, { default: systemRoutes }] = await Promise.all([
      import('../routes/admin'),
      import('../routes/system'),
    ]);
    app = express();
    app.use(express.json());
    app.use('/admin', adminRoutes);
    app.use('/system', systemRoutes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('returns all admin users using bounded relation-query pages', async () => {
    const user = (index: number) => ({
      id: `user-${index}`,
      email: `user-${index}@example.com`,
      emailVerifiedAt: null,
      createdAt: new Date(`2026-11-25T00:${String(index).padStart(2, '0')}:00.000Z`),
      profiles: [{
        id: `profile-${index}`,
        name: `Owner ${index}`,
        role: 'admin',
        active: true,
        photoUrl: `https://images.example.test/profile-${index}.jpg`,
        deletedAt: null,
        tenant: { id: `tenant-${index}`, shopName: `Shop ${index}`, deletedAt: null },
      }],
    });
    mocks.prisma.user.findMany.mockImplementation(({ cursor }: { cursor?: { id: string } }) =>
      Promise.resolve(cursor
        ? [user(1)]
        : Array.from({ length: 25 }, (_, index) => user(26 - index))),
    );

    const response = await supertest(app).get('/admin/users');

    expect(response.status).toBe(200);
    expect(response.body.users).toHaveLength(26);
    expect(response.body.users[0].id).toBe('user-26');
    expect(response.body.users[25].id).toBe('user-1');
    expect(response.body.users[0].profiles[0].tenant.shopName).toBe('Shop 26');
    expect(response.body.users[0].displayName).toBe('Owner 26');
    expect(response.body.users[0].profiles[0].photoUrl).toBe('https://images.example.test/profile-26.jpg');
    expect(response.body.users[0]).not.toHaveProperty('email');
    expect(response.body.users[0].profiles[0].active).toBe(true);
    expect(mocks.prisma.user.findMany).toHaveBeenCalledTimes(2);
    expect(mocks.prisma.user.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      take: 25,
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    }));
    expect(mocks.prisma.user.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      cursor: { id: 'user-2' },
      skip: 1,
      take: 25,
    }));
    expect(mocks.prisma.user.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      select: expect.objectContaining({
        profiles: expect.objectContaining({
          select: expect.objectContaining({ active: true, name: true, photoUrl: true }),
        }),
      }),
    }));
  });

  it('returns all shop profiles using bounded relation-query pages', async () => {
    const profile = (index: number) => ({
      id: `profile-${index}`,
      name: `Staff ${index}`,
      role: 'cashier',
      active: true,
      createdAt: new Date(`2026-11-25T00:${String(index).padStart(2, '0')}:00.000Z`),
      photoUrl: `https://images.example.test/profile-${index}.jpg`,
      deletedAt: null,
      userId: `user-${index}`,
      user: { id: `user-${index}`, email: `user-${index}@example.com` },
      tenant: { id: `tenant-${index}`, shopName: `Shop ${index}`, createdAt: new Date('2026-11-20T00:00:00.000Z'), deletedAt: null },
    });
    mocks.prisma.profile.findMany.mockImplementation(({ cursor }: { cursor?: { id: string } }) =>
      Promise.resolve(cursor
        ? [profile(1)]
        : Array.from({ length: 25 }, (_, index) => profile(26 - index))),
    );

    const response = await supertest(app).get('/system/users');

    expect(response.status).toBe(200);
    expect(response.body.users).toHaveLength(26);
    expect(response.body.users[0].id).toBe('profile-26');
    expect(response.body.users[25].id).toBe('profile-1');
    expect(response.body.users[0].tenant.shopName).toBe('Shop 26');
    expect(response.body.users[0].tenant.createdAt).toBe('2026-11-20T00:00:00.000Z');
    expect(response.body.users[0].photoUrl).toBe('https://images.example.test/profile-26.jpg');
    expect(response.body.users[0].hasLoginAccount).toBe(true);
    expect(response.body.users[0].name).toBe('Staff 26');
    expect(response.body.users[0]).not.toHaveProperty('user');
    expect(mocks.prisma.profile.findMany).toHaveBeenCalledTimes(2);
    expect(mocks.prisma.profile.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      take: 25,
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      select: expect.objectContaining({ photoUrl: true }),
    }));
    expect(mocks.prisma.profile.findMany.mock.calls[0][0]).not.toHaveProperty('where');
    expect(mocks.prisma.profile.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      cursor: { id: 'profile-2' },
      skip: 1,
      take: 25,
    }));
  });

  it('keeps suspended profiles visible in account rows instead of treating them as unprovisioned', async () => {
    mocks.prisma.user.findMany.mockResolvedValue([{
      id: 'user-suspended',
      emailVerifiedAt: null,
      createdAt: new Date('2026-11-25T00:00:00.000Z'),
      profiles: [{
        id: 'profile-suspended',
        name: 'Suspended Cashier',
        role: 'cashier',
        active: false,
        photoUrl: null,
        deletedAt: null,
        tenant: { id: 'tenant-1', shopName: 'Shop One', deletedAt: null },
      }],
    }]);

    const response = await supertest(app).get('/admin/users');

    expect(response.status).toBe(200);
    expect(response.body.users[0].profiles).toEqual([{
      id: 'profile-suspended',
      name: 'Suspended Cashier',
      role: 'cashier',
      active: false,
      photoUrl: null,
      deletedAt: null,
      tenant: { id: 'tenant-1', shopName: 'Shop One', deletedAt: null },
    }]);
  });

  it('returns only the tenant owner profile photo in tenant listings', async () => {
    mocks.prisma.tenant.findMany.mockResolvedValue([{
      id: 'tenant-photo',
      shopName: 'Photo Shop',
      businessProfile: null,
      mpesaEnabled: false,
      etimsEnabled: false,
      createdAt: new Date('2026-11-25T00:00:00.000Z'),
      deletedAt: null,
      profiles: [{
        name: 'Owner Name',
        email: 'owner@example.test',
        photoUrl: 'https://images.example.test/owner.jpg',
        user: { id: 'owner-1' },
      }],
      _count: { profiles: 1, sales: 0 },
    }]);

    const response = await supertest(app).get('/admin/tenants?limit=1');

    expect(response.status).toBe(200);
    expect(response.body.tenants[0].ownerName).toBe('Owner Name');
    expect(response.body.tenants[0].ownerProfilePhotoUrl).toBe('https://images.example.test/owner.jpg');
    expect(response.body.tenants[0].ownerAccountLinked).toBe(true);
    expect(response.body.tenants[0].ownerAccountRestorable).toBe(true);
    expect(response.body.tenants[0]).not.toHaveProperty('profiles');
    expect(mocks.prisma.tenant.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.objectContaining({
        profiles: {
          where: { role: 'admin' },
          select: { name: true, email: true, photoUrl: true, user: { select: { id: true } } },
          orderBy: { createdAt: 'asc' },
        },
      }),
    }));
  });

  it('recognizes a verified re-registered owner by the archived profile email', async () => {
    mocks.prisma.tenant.findMany.mockResolvedValue([{
      id: 'tenant-archived',
      shopName: 'Archived Shop',
      businessProfile: 'duka',
      mpesaEnabled: false,
      etimsEnabled: false,
      createdAt: new Date('2026-11-25T00:00:00.000Z'),
      deletedAt: new Date('2026-11-26T00:00:00.000Z'),
      profiles: [{
        name: 'Original Owner',
        email: 'owner@example.test',
        photoUrl: null,
        user: null,
      }],
      _count: { profiles: 0, sales: 0 },
    }]);
    mocks.prisma.user.findMany.mockResolvedValue([{ email: 'owner@example.test' }]);

    const response = await supertest(app).get('/admin/tenants?status=archived&limit=1');

    expect(response.status).toBe(200);
    expect(response.body.tenants[0]).toMatchObject({
      ownerName: 'Original Owner',
      ownerAccountLinked: false,
      ownerAccountRestorable: true,
    });
    expect(mocks.prisma.user.findMany).toHaveBeenCalledWith({
      where: { email: { in: ['owner@example.test'] }, emailVerifiedAt: { not: null } },
      select: { email: true },
    });
  });

  it('includes unverified registered accounts before shop provisioning', async () => {
    mocks.prisma.user.findMany.mockResolvedValue([{
      id: 'user-unprovisioned',
      emailVerifiedAt: null,
      createdAt: new Date('2026-11-24T00:00:00.000Z'),
      profiles: [],
    }]);

    const response = await supertest(app).get('/admin/users');

    expect(response.status).toBe(200);
    expect(response.body.users).toEqual([{
      id: 'user-unprovisioned',
      displayName: null,
      emailVerifiedAt: null,
      createdAt: '2026-11-24T00:00:00.000Z',
      profiles: [],
    }]);
  });
});
