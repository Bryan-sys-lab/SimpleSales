import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

type MockD1Statement = {
  sql: string;
  values: unknown[];
  bind: (...values: unknown[]) => MockD1Statement;
  all: () => Promise<{ results: Array<{ key: string; value: string }> }>;
};

const mocks = vi.hoisted(() => ({
  prisma: {
    accessVoucher: {
      create: vi.fn(),
      update: vi.fn(),
      findMany: vi.fn(),
    },
    adminAuditLog: {
      create: vi.fn(),
    },
    profile: {
      findUnique: vi.fn(),
      findFirst: vi.fn(),
    },
    tenant: {
      findMany: vi.fn(),
    },
  },
  sendEmail: vi.fn(),
  generateVoucher: vi.fn(),
  registerPaymentChannel: vi.fn(),
  database: {
    prepare: vi.fn(),
    batch: vi.fn(),
    settings: new Map<string, string>(),
  },
  isSuperAdmin: true,
}));

vi.mock('../lib/prisma', () => ({
  prisma: mocks.prisma,
  getD1DatabaseBinding: () => mocks.database,
}));
vi.mock('../services/payhero', () => ({
  registerPaymentChannel: mocks.registerPaymentChannel,
}));
vi.mock('../lib/email_sender', () => ({
  createCloudflareEmailTransport: () => ({
    configured: true,
    send: mocks.sendEmail,
  }),
}));
vi.mock('../lib/entitlements', () => ({
  generateVoucher: mocks.generateVoucher,
}));
vi.mock('../middleware/auth', () => ({
  authMiddleware: (req: any, _res: any, next: () => void) => {
    req.auth = { sub: 'admin-1' };
    next();
  },
  requireRole: () => (_req: any, _res: any, next: () => void) => next(),
  systemAdminMiddleware: (req: any, _res: any, next: () => void) => {
    req.auth = { sub: 'admin-1' };
    req.adminAccess = { isSuperAdmin: mocks.isSuperAdmin };
    next();
  },
}));

describe('admin access voucher issuance', () => {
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
    mocks.database.settings.clear();
    mocks.isSuperAdmin = true;
    mocks.database.prepare.mockImplementation((sql: string) => {
      const statement: MockD1Statement = {
        sql,
        values: [],
        bind(...values) {
          statement.values = values;
          return statement;
        },
        all: async () => ({
          results: [...mocks.database.settings.entries()].map(([key, value]) => ({ key, value })),
        }),
      };
      return statement;
    });
    mocks.database.batch.mockImplementation(async (statements: MockD1Statement[]) => {
      for (const statement of statements) {
        const [, key, value] = statement.values;
        if (typeof key === 'string' && typeof value === 'string') {
          mocks.database.settings.set(key, value);
        }
      }
      return [];
    });
    mocks.generateVoucher.mockReturnValue({
      code: 'SS-TEST-CLAIM-CODE',
      hash: 'voucher-hash',
      prefix: 'SS-TEST-',
    });
    mocks.prisma.accessVoucher.create.mockResolvedValue({
      id: 'voucher-1',
      codePrefix: 'SS-TEST-',
      tenantId: 'tenant-1',
      expiresAt: null,
    });
    mocks.prisma.accessVoucher.update.mockResolvedValue({});
    mocks.prisma.adminAuditLog.create.mockResolvedValue({});
    mocks.sendEmail.mockResolvedValue(undefined);
    mocks.registerPaymentChannel.mockResolvedValue({ id: 12345 });
    mocks.prisma.tenant.findMany.mockResolvedValue([
      { id: 'tenant-1', shopName: 'Sample shop', createdAt: new Date('2026-11-25T00:00:00.000Z') },
    ]);
  });

  it('returns minimal shop options for billing operations', async () => {
    const response = await supertest(app).get('/admin/billing/shop-options');

    expect(response.status).toBe(200);
    expect(response.body.tenants).toEqual([{
      id: 'tenant-1',
      shopName: 'Sample shop',
      createdAt: '2026-11-25T00:00:00.000Z',
    }]);
    expect(mocks.prisma.tenant.findMany).toHaveBeenCalledWith({
      where: { deletedAt: null },
      select: { id: true, shopName: true, createdAt: true },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    });
  });

  it('creates a no-expiry voucher and emails its claim details', async () => {
    const response = await supertest(app).post('/admin/billing/vouchers').send({
      tenantId: 'tenant-1',
      email: 'owner@example.com',
      durationMonths: 6,
    });

    expect(response.status).toBe(201);
    expect(response.body.voucher).toMatchObject({
      code: 'SS-TEST-CLAIM-CODE',
      durationMonths: 6,
      expiresAt: null,
      emailSent: true,
    });
    expect(response.body.voucher).not.toHaveProperty('email');
    expect(mocks.prisma.accessVoucher.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        tenantId: 'tenant-1',
        issuedToEmail: 'owner@example.com',
        durationMonths: 6,
        expiresAt: null,
        autoIssued: false,
      }),
    });
    expect(mocks.sendEmail).toHaveBeenCalledWith({
      kind: 'access_voucher',
      to: 'owner@example.com',
      code: 'SS-TEST-CLAIM-CODE',
      voucherType: 'access',
      durationMonths: 6,
      discountPercent: 0,
    });
  });

  it('uses the selected shop owner email when the admin leaves it blank', async () => {
    mocks.prisma.profile.findFirst.mockResolvedValue({
      id: 'profile-1',
      tenantId: 'tenant-1',
      email: null,
      user: { email: 'owner@example.com' },
    });

    const response = await supertest(app).post('/admin/billing/vouchers').send({
      tenantId: 'tenant-1',
      durationMonths: 3,
    });

    expect(response.status).toBe(201);
    expect(response.body.voucher).toMatchObject({
      durationMonths: 3,
      tenantId: 'tenant-1',
    });
    expect(response.body.voucher).not.toHaveProperty('email');
    expect(mocks.prisma.accessVoucher.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        tenantId: 'tenant-1',
        issuedToProfileId: 'profile-1',
        issuedToEmail: 'owner@example.com',
      }),
    });
    expect(mocks.sendEmail).toHaveBeenCalledWith(
      expect.objectContaining({
        kind: 'access_voucher',
        to: 'owner@example.com',
      }),
    );
  });

  it('issues a no-expiry discount voucher through the existing voucher endpoint', async () => {
    const response = await supertest(app).post('/admin/billing/vouchers').send({
      email: 'owner@example.com',
      voucherType: 'discount',
      durationMonths: 3,
      discountPercent: 25,
    });

    expect(response.status).toBe(201);
    expect(response.body.voucher).toMatchObject({
      voucherType: 'discount',
      durationMonths: 3,
      discountPercent: 25,
      expiresAt: null,
    });
    expect(mocks.prisma.accessVoucher.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        voucherType: 'discount',
        durationMonths: 3,
        discountPercent: 25,
        expiresAt: null,
      }),
    });
    expect(mocks.sendEmail).toHaveBeenCalledWith(expect.objectContaining({
      kind: 'access_voucher',
      voucherType: 'discount',
      durationMonths: 3,
      discountPercent: 25,
    }));
  });

  it('rejects a discount voucher with no discount percentage', async () => {
    const response = await supertest(app).post('/admin/billing/vouchers').send({
      email: 'owner@example.com',
      voucherType: 'discount',
      durationMonths: 3,
      discountPercent: 0,
    });

    expect(response.status).toBe(400);
    expect(mocks.generateVoucher).not.toHaveBeenCalled();
    expect(mocks.prisma.accessVoucher.create).not.toHaveBeenCalled();
  });

  it('registers a billing destination and persists the returned provider channel', async () => {
    const response = await supertest(app).patch('/admin/billing/provider').send({
      channelType: 'till',
      shortCode: '12345',
    });

    expect(response.status).toBe(200);
    expect(response.body.provider).toMatchObject({
      channelType: 'till',
      shortCode: '12345',
      channelId: 12345,
    });
    expect(mocks.registerPaymentChannel).toHaveBeenCalledWith({
      channelType: 'till',
      shortCode: '12345',
    });
    expect(mocks.database.batch).toHaveBeenCalledTimes(1);
    expect(mocks.database.batch.mock.calls[0][0]).toHaveLength(6);
    expect(mocks.prisma.adminAuditLog.create).toHaveBeenCalledWith({
      data: expect.objectContaining({ action: 'update_billing_provider' }),
    });
  });

  it('migrates the existing destination and keeps multiple methods selectable', async () => {
    mocks.database.settings.set('billing_channel_type', 'till');
    mocks.database.settings.set('billing_channel_id', '12345');
    mocks.database.settings.set('billing_short_code', '12345');
    mocks.database.settings.set('billing_account_number', '');

    const migrated = await supertest(app).get('/admin/billing/provider');
    expect(migrated.status).toBe(200);
    expect(migrated.body).toMatchObject({
      selectedPaymentMethodId: 'legacy-12345',
      paymentMethods: [{ id: 'legacy-12345', channelId: 12345 }],
    });

    mocks.registerPaymentChannel
      .mockResolvedValueOnce({ id: 67890 });
    const added = await supertest(app).post('/admin/billing/provider').send({
      channelType: 'paybill',
      shortCode: '67890',
      label: 'Main paybill',
    });
    expect(added.status).toBe(201);
    expect(added.body.paymentMethods).toHaveLength(2);
    expect(added.body.selectedPaymentMethodId).toBe('legacy-12345');

    mocks.registerPaymentChannel.mockResolvedValueOnce({ id: 67891 });
    const secondMethod = await supertest(app).post('/admin/billing/provider').send({
      channelType: 'bank',
      shortCode: '98765',
      accountNumber: '34567890',
      label: 'Bank account',
    });
    expect(secondMethod.status).toBe(201);
    expect(secondMethod.body.paymentMethods).toHaveLength(3);
    expect(secondMethod.body.selectedPaymentMethodId).toBe('legacy-12345');

    const selected = await supertest(app).patch('/admin/billing/provider').send({
      paymentMethodId: '67890',
    });
    expect(selected.status).toBe(200);
    expect(selected.body.selectedPaymentMethodId).toBe('67890');
    expect(selected.body.provider).toMatchObject({
      channelType: 'paybill',
      channelId: 67890,
      label: 'Main paybill',
    });
    expect(mocks.database.settings.get('billing_channel_id')).toBe('67890');
    expect(mocks.database.settings.get('billing_channel_type')).toBe('paybill');
  });

  it('restricts adding and selecting payment methods to super admins', async () => {
    mocks.isSuperAdmin = false;
    const response = await supertest(app).post('/admin/billing/provider').send({
      channelType: 'till',
      shortCode: '12345',
    });

    expect(response.status).toBe(403);
    expect(mocks.registerPaymentChannel).not.toHaveBeenCalled();
    expect(mocks.database.batch).not.toHaveBeenCalled();
  });

  it('writes announcement settings with required D1 fields', async () => {
    const response = await supertest(app).post('/admin/announcement').send({
      title: 'Staging notice',
      body: 'A staging-only announcement.',
      active: false,
    });

    expect(response.status).toBe(201);
    const settingWrites = mocks.database.batch.mock.calls[0][0].slice(0, 4);
    expect(settingWrites).toHaveLength(4);
    for (const statement of settingWrites) {
      expect(statement.sql).toContain(
        'INSERT INTO system_settings (id, key, value, updated_at)',
      );
      expect(statement.values).toHaveLength(4);
    }
  });

  it('requires an email when no shop owner recipient can be resolved', async () => {
    const response = await supertest(app).post('/admin/billing/vouchers').send({
      durationMonths: 1,
    });

    expect(response.status).toBe(400);
    expect(response.body.code).toBe('VOUCHER_RECIPIENT_REQUIRED');
    expect(mocks.generateVoucher).not.toHaveBeenCalled();
    expect(mocks.prisma.accessVoucher.create).not.toHaveBeenCalled();
  });

  it('rejects unsupported durations before generating a code', async () => {
    const response = await supertest(app).post('/admin/billing/vouchers').send({
      email: 'owner@example.com',
      durationMonths: 2,
    });

    expect(response.status).toBe(400);
    expect(mocks.generateVoucher).not.toHaveBeenCalled();
    expect(mocks.prisma.accessVoucher.create).not.toHaveBeenCalled();
  });

  it('revokes an issued code when its voucher email cannot be sent', async () => {
    mocks.sendEmail.mockRejectedValue(new Error('provider unavailable'));

    const response = await supertest(app).post('/admin/billing/vouchers').send({
      email: 'owner@example.com',
      durationMonths: 1,
    });

    expect(response.status).toBe(502);
    expect(response.body.code).toBe('VOUCHER_EMAIL_UNAVAILABLE');
    expect(mocks.prisma.accessVoucher.update).toHaveBeenCalledWith({
      where: { id: 'voucher-1' },
      data: { revokedAt: expect.any(Date) },
    });
    expect(response.body).not.toHaveProperty('voucher.code');
  });
});
