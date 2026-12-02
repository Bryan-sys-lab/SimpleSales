import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';
import { hashCodeSecret, newSalt } from '../lib/verification';
import { hashPassword } from '../lib/password';
// import { authMiddleware } from '../middleware/auth';

const mocks = vi.hoisted(() => ({
  prisma: {
    adminKey: {
      findMany: vi.fn(),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    user: {
      findUnique: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
    },
    profile: {
      findMany: vi.fn(),
      findFirst: vi.fn(),
      findUnique: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    },
    tenant: {
      create: vi.fn(),
    },
    tenantSubscription: {
      create: vi.fn(),
    },
    verificationChallenge: {
      count: vi.fn(),
      findFirst: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    },
    accessVoucher: {
      updateMany: vi.fn(),
      create: vi.fn(),
      findFirst: vi.fn(),
      findUnique: vi.fn(),
    },
    authSession: {
      create: vi.fn().mockResolvedValue({}),
      updateMany: vi.fn().mockResolvedValue({ count: 0 }),
      update: vi.fn().mockResolvedValue({}),
      findFirst: vi.fn().mockResolvedValue(null),
    },
    authAuditEvent: {
      create: vi.fn().mockResolvedValue({}),
    },
    deviceAuthorization: {
      upsert: vi.fn().mockResolvedValue({}),
      findUnique: vi.fn().mockResolvedValue(null),
      findMany: vi.fn().mockResolvedValue([]),
      update: vi.fn().mockResolvedValue({}),
    },
  },
  sendEmail: vi.fn(),
  redeemVoucherAtomically: vi.fn(),
  emailConfigured: true,
  revokeAccessToken: vi.fn(),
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
vi.mock('../lib/email_sender', () => ({
  createCloudflareEmailTransport: () => ({ configured: mocks.emailConfigured, send: mocks.sendEmail }),
}));
vi.mock('../middleware/auth', () => ({
  authMiddleware: (req: any, _res: any, next: () => void) => {
    req.auth = { sub: 'user-1', email: 'owner@example.com', email_verified: true, token_use: 'access', jti: 'owner-jti', exp: 1_800_000_000 };
    req.user = { id: 'profile-1', tenantId: 'tenant-1', role: 'admin', name: 'Owner' };
    next();
  },
  systemAdminMiddleware: (_req: any, _res: any, next: () => void) => next(),
  requireOwner: (_req: any, _res: any, next: () => void) => next(),
  requireRole: () => (_req: any, _res: any, next: () => void) => next(),
}));
vi.mock('../lib/simple_rate_limit', () => ({
  simpleRateLimit: () => (_req: express.Request, _res: express.Response, next: express.NextFunction) => next(),
}));
vi.mock('../lib/voucher_redemption', () => ({
  redeemVoucherAtomically: mocks.redeemVoucherAtomically,
}));
vi.mock('../lib/access_token_revocation', () => ({
  revokeAccessToken: mocks.revokeAccessToken,
}));

// ensure env
process.env.AUTH_JWT_SECRET = 'test-secret-at-least-32-bytes-long-xxxxxxxx';
process.env.EMAIL_VERIFICATION_SECRET = 'verify-secret';
process.env.NODE_ENV = 'test';

describe('auth http', () => {
  let app: express.Express;
  let passwordHash123456: string;

  beforeAll(async () => {
    passwordHash123456 = await hashPassword('123456');
    const { default: authRoutes } = await import('../routes/auth');
    app = express();
    app.set('trust proxy', 1);
    app.use(express.json());
    app.use('/auth', authRoutes);
    app.use(errorHandler);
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
    mocks.d1.batch.mockImplementation(async (statements: unknown[]) =>
      statements.map(() => ({ meta: { changes: 1 } })));
    mocks.emailConfigured = true;
    mocks.sendEmail.mockResolvedValue(undefined);
    process.env.AUTH_TEST_CODE = '123456';
    delete process.env.VERIFICATION_DEBUG_CODES;
    mocks.prisma.verificationChallenge.count.mockResolvedValue(0);
    mocks.prisma.verificationChallenge.updateMany.mockResolvedValue({ count: 0 });
    mocks.prisma.accessVoucher.updateMany.mockResolvedValue({ count: 0 });
  });

  it('deletes the authenticated account by token subject, not a supplied email', async () => {
    const response = await supertest(app)
      .delete('/auth/account')
      .send({ email: 'someone-else@example.com' });

    expect(response.status).toBe(200);
    expect(response.body).toEqual({ deleted: true });
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements).toHaveLength(5);
    expect(mocks.d1.statements[0].sql).toContain('UPDATE profiles');
    expect(mocks.d1.statements[0].values).toContain('user-1');
    expect(mocks.d1.statements[1].sql).toContain("removed_owner.role = 'admin'");
    expect(mocks.d1.statements[2].sql).toContain('SET active = 0');
    expect(mocks.d1.statements[3].sql).toContain('UPDATE auth_sessions');
    expect(mocks.d1.statements[4].sql).toContain('DELETE FROM users');
    expect(mocks.d1.statements[4].values).toEqual(['user-1', 'user-1']);
    expect(JSON.stringify(mocks.d1.statements)).not.toContain('someone-else@example.com');
  });

  it('sends only an email code and waits for an administrator to issue a voucher', async () => {
    mocks.prisma.user.findUnique.mockResolvedValue(null);
    mocks.prisma.user.create.mockResolvedValue({ id: 'user-1', email: 'owner@example.com', emailVerifiedAt: null });
    mocks.prisma.verificationChallenge.create.mockResolvedValue({ id: 'ch-1', expiresAt: new Date(Date.now() + 600000) });
    mocks.prisma.verificationChallenge.update.mockResolvedValue({});

    const res = await supertest(app).post('/auth/link').send({
      email: 'owner@example.com', password: '123456', shopName: 'Shop', ownerName: 'Owner',
    }).set('x-forwarded-for', '198.51.100.10');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('code_sent');
    expect(mocks.prisma.accessVoucher.create).not.toHaveBeenCalled();
    expect(mocks.sendEmail).toHaveBeenCalledWith(expect.objectContaining({
      to: 'owner@example.com',
      code: '123456',
    }));
    expect(mocks.sendEmail.mock.calls[0][0]).not.toHaveProperty('firstVoucherCode');
  });

  it('rejects account setup when no email transport is configured', async () => {
    mocks.emailConfigured = false;

    const res = await supertest(app).post('/auth/link').send({
      email: 'owner@example.com', password: '123456', shopName: 'Shop', ownerName: 'Owner',
    });

    expect(res.status).toBe(503);
    expect(res.body.code).toBe('EMAIL_NOT_CONFIGURED');
    expect(mocks.prisma.user.findUnique).not.toHaveBeenCalled();
    expect(mocks.prisma.verificationChallenge.create).not.toHaveBeenCalled();
    expect(mocks.prisma.accessVoucher.create).not.toHaveBeenCalled();
  });

  it('allows deterministic email-free verification only in non-production debug mode', async () => {
    mocks.emailConfigured = false;
    process.env.VERIFICATION_DEBUG_CODES = 'true';
    mocks.prisma.user.findUnique.mockResolvedValue(null);
    mocks.prisma.user.create.mockResolvedValue({ id: 'user-1', email: 'owner@example.com', emailVerifiedAt: null });
    mocks.prisma.verificationChallenge.create.mockResolvedValue({ id: 'ch-1', expiresAt: new Date(Date.now() + 600000) });
    mocks.prisma.verificationChallenge.update.mockResolvedValue({});

    const res = await supertest(app).post('/auth/link').send({
      email: 'owner@example.com', password: '123456', shopName: 'Shop', ownerName: 'Owner',
    });

    expect(res.status).toBe(200);
    expect(res.body.debug_code).toBe('123456');
    expect(res.body).not.toHaveProperty('debug_first_voucher_code');
    expect(mocks.sendEmail).not.toHaveBeenCalled();
  });

  it('requires the staging test secret before returning debug codes', async () => {
    const previousEnv = {
      nodeEnv: process.env.NODE_ENV,
      publicApiUrl: process.env.PUBLIC_API_URL,
      verificationDebugCodes: process.env.VERIFICATION_DEBUG_CODES,
      stagingAuthTestSecret: process.env.STAGING_AUTH_TEST_SECRET,
    };
    process.env.NODE_ENV = 'production';
    process.env.PUBLIC_API_URL = 'https://duka-pos-backend-staging.example.workers.dev';
    process.env.VERIFICATION_DEBUG_CODES = 'true';
    process.env.STAGING_AUTH_TEST_SECRET = 'staging-ci-test-secret';
    mocks.prisma.user.findUnique.mockResolvedValue(null);
    mocks.prisma.user.create.mockResolvedValue({ id: 'user-1', email: 'owner@example.com', emailVerifiedAt: null });
    mocks.prisma.verificationChallenge.create.mockResolvedValue({ id: 'ch-1', expiresAt: new Date(Date.now() + 600000) });
    mocks.prisma.verificationChallenge.update.mockResolvedValue({});

    const postLink = (ip: string, secret?: string) => {
      const request = supertest(app).post('/auth/link').send({
        email: 'owner@example.com', password: '123456', shopName: 'Shop', ownerName: 'Owner',
      }).set('x-forwarded-for', ip);
      if (secret) request.set('x-staging-auth-test-secret', secret);
      return request;
    };

    try {
      const unauthenticated = await postLink('198.51.100.11');
      expect(unauthenticated.status).toBe(200);
      expect(unauthenticated.body).not.toHaveProperty('debug_code');
      expect(unauthenticated.body).not.toHaveProperty('debug_first_voucher_code');

      const rejected = await postLink('198.51.100.12', 'invalid-ci-test-secret');
      expect(rejected.status).toBe(200);
      expect(rejected.body).not.toHaveProperty('debug_code');
      expect(rejected.body).not.toHaveProperty('debug_first_voucher_code');

      const authorized = await postLink('198.51.100.13', 'staging-ci-test-secret');
      expect(authorized.status).toBe(200);
      expect(authorized.body.debug_code).toMatch(/^\d{6}$/);
      expect(authorized.body).not.toHaveProperty('debug_first_voucher_code');
    } finally {
      if (previousEnv.nodeEnv === undefined) delete process.env.NODE_ENV;
      else process.env.NODE_ENV = previousEnv.nodeEnv;
      if (previousEnv.publicApiUrl === undefined) delete process.env.PUBLIC_API_URL;
      else process.env.PUBLIC_API_URL = previousEnv.publicApiUrl;
      if (previousEnv.verificationDebugCodes === undefined) delete process.env.VERIFICATION_DEBUG_CODES;
      else process.env.VERIFICATION_DEBUG_CODES = previousEnv.verificationDebugCodes;
      if (previousEnv.stagingAuthTestSecret === undefined) delete process.env.STAGING_AUTH_TEST_SECRET;
      else process.env.STAGING_AUTH_TEST_SECRET = previousEnv.stagingAuthTestSecret;
    }
  });

  it('requires the staging test secret before returning password or PIN reset codes', async () => {
    const previousEnv = {
      nodeEnv: process.env.NODE_ENV,
      publicApiUrl: process.env.PUBLIC_API_URL,
      verificationDebugCodes: process.env.VERIFICATION_DEBUG_CODES,
      stagingAuthTestSecret: process.env.STAGING_AUTH_TEST_SECRET,
    };
    process.env.NODE_ENV = 'production';
    process.env.PUBLIC_API_URL = 'https://duka-pos-backend-staging.example.workers.dev';
    process.env.VERIFICATION_DEBUG_CODES = 'true';
    delete process.env.STAGING_AUTH_TEST_SECRET;
    mocks.prisma.user.findUnique.mockResolvedValue({ id: 'user-1', email: 'owner@example.com' });
    mocks.prisma.verificationChallenge.create.mockResolvedValue({ id: 'challenge-1' });

    const postWithTestSecret = (path: string, ip: string, secret?: string) => {
      const request = supertest(app).post(path).send({ email: 'owner@example.com' }).set('x-forwarded-for', ip);
      if (secret) request.set('x-staging-auth-test-secret', secret);
      return request;
    };

    try {
      for (const [path, ip] of [
        ['/auth/forgot-password', '198.51.100.21'],
        ['/auth/pin-reset/request', '198.51.100.22'],
      ]) {
        const response = await postWithTestSecret(path, ip);
        expect(response.status).toBe(200);
        expect(response.body).not.toHaveProperty('debug_code');
      }

      process.env.STAGING_AUTH_TEST_SECRET = 'staging-ci-test-secret';
      for (const [path, ip] of [
        ['/auth/forgot-password', '198.51.100.23'],
        ['/auth/pin-reset/request', '198.51.100.24'],
      ]) {
        const response = await postWithTestSecret(path, ip, 'staging-ci-test-secret');
        expect(response.status).toBe(200);
        expect(response.body.debug_code).toMatch(/^\d{6}$/);
      }
    } finally {
      if (previousEnv.nodeEnv === undefined) delete process.env.NODE_ENV;
      else process.env.NODE_ENV = previousEnv.nodeEnv;
      if (previousEnv.publicApiUrl === undefined) delete process.env.PUBLIC_API_URL;
      else process.env.PUBLIC_API_URL = previousEnv.publicApiUrl;
      if (previousEnv.verificationDebugCodes === undefined) delete process.env.VERIFICATION_DEBUG_CODES;
      else process.env.VERIFICATION_DEBUG_CODES = previousEnv.verificationDebugCodes;
      if (previousEnv.stagingAuthTestSecret === undefined) delete process.env.STAGING_AUTH_TEST_SECRET;
      else process.env.STAGING_AUTH_TEST_SECRET = previousEnv.stagingAuthTestSecret;
    }
  });

  it('does not expose test verification codes outside NODE_ENV=test', async () => {
    const previousNodeEnv = process.env.NODE_ENV;
    process.env.NODE_ENV = 'production';
    process.env.VERIFICATION_DEBUG_CODES = 'true';
    mocks.prisma.user.findUnique.mockResolvedValue(null);
    mocks.prisma.user.create.mockResolvedValue({ id: 'user-1', email: 'owner@example.com', emailVerifiedAt: null });
    mocks.prisma.verificationChallenge.create.mockResolvedValue({ id: 'ch-1', expiresAt: new Date(Date.now() + 600000) });
    mocks.prisma.verificationChallenge.update.mockResolvedValue({});

    try {
      const res = await supertest(app).post('/auth/link').send({
        email: 'owner@example.com', password: '123456', shopName: 'Shop', ownerName: 'Owner',
      });

      expect(res.status).toBe(200);
      expect(res.body).not.toHaveProperty('debug_code');
      expect(res.body).not.toHaveProperty('debug_first_voucher_code');
      expect(mocks.sendEmail).toHaveBeenCalledWith(expect.objectContaining({
        to: 'owner@example.com',
        code: expect.not.stringMatching(/^123456$/),
      }));
    } finally {
      if (previousNodeEnv === undefined) delete process.env.NODE_ENV;
      else process.env.NODE_ENV = previousNodeEnv;
    }
  });

  it('login rejects unknown user', async () => {
    mocks.prisma.user.findUnique.mockResolvedValue(null);
    const res = await supertest(app).post('/auth/login').send({ email: 'x@example.com', password: '123456' });
    expect(res.status).toBe(401);
    expect(res.headers['cache-control']).toBe('no-store');
    expect(res.headers.pragma).toBe('no-cache');
  });

  it('keeps administrator login out of the app-auth endpoint', async () => {
    const res = await supertest(app).post('/auth/login').send({
      email: 'admin@example.com',
      password: '123456',
      audience: 'admin',
    });

    expect(res.status).toBe(400);
    expect(mocks.prisma.user.findUnique).not.toHaveBeenCalled();
    expect(mocks.prisma.adminKey.findMany).not.toHaveBeenCalled();
  });

  it('verifies an email and creates the shop without auto-issuing a voucher', async () => {
    const salt = newSalt();
    const secret = process.env.EMAIL_VERIFICATION_SECRET!;
    const challenge = {
      id: 'ch-1',
      expiresAt: new Date(Date.now() + 60_000),
      code: [
        salt,
        hashCodeSecret('123456', salt, secret),
        hashCodeSecret('123456', salt, secret),
      ].join(':'),
    };
    mocks.prisma.verificationChallenge.findFirst.mockResolvedValue(challenge);
    mocks.prisma.user.findUnique.mockResolvedValue({
      id: 'user-1',
      email: 'owner@example.com',
      passwordHash: passwordHash123456,
      profiles: [],
    });
    mocks.prisma.user.update.mockResolvedValue({});
    mocks.prisma.tenant.create.mockResolvedValue({ id: 'tenant-1', shopName: 'Shop', profiles: [{ id: 'profile-1' }] });
    mocks.prisma.tenantSubscription.create.mockResolvedValue({});
    mocks.prisma.profile.findFirst.mockResolvedValue(null);
    mocks.prisma.profile.update.mockResolvedValue({});

    const res = await supertest(app).post('/auth/verify').send({
      email: 'owner@example.com',
      password: '123456',
      code: '123456',
      shopName: 'Shop',
      ownerName: 'Owner',
    });

    expect(res.status).toBe(200);
    expect(res.headers['cache-control']).toBe('no-store');
    expect(res.body.voucher_redeemed).toBe(false);
    expect(res.body.access_token).toEqual(expect.any(String));
    expect(mocks.prisma.profile.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        email: 'owner@example.com',
        userId: null,
        role: 'admin',
      }),
    }));
    expect(mocks.prisma.profile.update).not.toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ role: 'admin' }),
    }));
    expect(mocks.prisma.tenant.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        profiles: {
          create: expect.objectContaining({ userId: 'user-1', role: 'admin' }),
        },
      }),
    }));
    expect(mocks.prisma.accessVoucher.findUnique).not.toHaveBeenCalled();
    expect(mocks.redeemVoucherAtomically).not.toHaveBeenCalled();
  });

  it('claims only a currently issued voucher for the verified signup email', async () => {
    const salt = newSalt();
    const secret = process.env.EMAIL_VERIFICATION_SECRET!;
    const challenge = {
      id: 'ch-1',
      expiresAt: new Date(Date.now() + 60_000),
      code: [
        salt,
        hashCodeSecret('123456', salt, secret),
        hashCodeSecret('123456', salt, secret),
      ].join(':'),
    };
    mocks.prisma.verificationChallenge.findFirst.mockResolvedValue(challenge);
    mocks.prisma.user.findUnique.mockResolvedValue({
      id: 'user-1',
      email: 'owner@example.com',
      passwordHash: passwordHash123456,
      profiles: [],
    });
    mocks.prisma.user.update.mockResolvedValue({});
    mocks.prisma.tenant.create.mockResolvedValue({ id: 'tenant-1', shopName: 'Shop', profiles: [{ id: 'profile-1' }] });
    mocks.prisma.tenantSubscription.create.mockResolvedValue({});
    mocks.prisma.profile.findFirst.mockResolvedValue(null);
    mocks.prisma.profile.update.mockResolvedValue({});
    mocks.prisma.accessVoucher.findFirst.mockResolvedValue({
      id: 'voucher-1',
      durationMonths: 3,
      issuedToEmail: 'owner@example.com',
      expiresAt: null,
      redeemedAt: null,
      revokedAt: null,
      pausedAt: null,
      deletedAt: null,
      tenantId: null,
      issuedToProfileId: null,
    });
    mocks.redeemVoucherAtomically.mockResolvedValue(true);

    const res = await supertest(app).post('/auth/verify').send({
      email: 'owner@example.com',
      password: '123456',
      code: '123456',
      claimVoucher: true,
      shopName: 'Shop',
      ownerName: 'Owner',
    });

    expect(res.status).toBe(200);
    expect(res.body.voucher_redeemed).toBe(true);
    expect(res.body.voucher_duration_months).toBe(3);
    expect(mocks.prisma.accessVoucher.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({
        where: expect.objectContaining({ issuedToEmail: 'owner@example.com' }),
      }),
    );
    expect(mocks.redeemVoucherAtomically).toHaveBeenCalledWith(
      expect.objectContaining({
        voucherId: 'voucher-1',
        email: 'owner@example.com',
        durationMonths: 3,
      }),
    );
  });

  it('accepts a valid code without consuming the challenge or creating an account', async () => {
    const salt = newSalt();
    const secret = process.env.EMAIL_VERIFICATION_SECRET!;
    mocks.prisma.verificationChallenge.findFirst.mockResolvedValue({
      id: 'ch-1',
      expiresAt: new Date(Date.now() + 60_000),
      code: [
        salt,
        hashCodeSecret('123456', salt, secret),
        hashCodeSecret('123456', salt, secret),
      ].join(':'),
    });
    mocks.prisma.user.findUnique.mockResolvedValue({
      id: 'user-1',
      email: 'owner@example.com',
      passwordHash: passwordHash123456,
      profiles: [],
    });

    const res = await supertest(app).post('/auth/verify-code').send({
      email: 'owner@example.com',
      password: '123456',
      code: '123456',
    });

    expect(res.status).toBe(200);
    expect(res.body.status).toBe('code_verified');
    expect(mocks.prisma.verificationChallenge.update).not.toHaveBeenCalled();
    expect(mocks.prisma.verificationChallenge.updateMany).not.toHaveBeenCalled();
    expect(mocks.prisma.accessVoucher.findUnique).not.toHaveBeenCalled();
    expect(mocks.prisma.user.create).not.toHaveBeenCalled();
    expect(mocks.prisma.user.update).not.toHaveBeenCalled();
    expect(mocks.prisma.tenant.create).not.toHaveBeenCalled();
    expect(mocks.prisma.profile.create).not.toHaveBeenCalled();
  });

  it('rejects an incorrect code without consuming the challenge', async () => {
    const salt = newSalt();
    const secret = process.env.EMAIL_VERIFICATION_SECRET!;
    mocks.prisma.verificationChallenge.findFirst.mockResolvedValue({
      id: 'ch-1',
      expiresAt: new Date(Date.now() + 60_000),
      code: [
        salt,
        hashCodeSecret('123456', salt, secret),
        hashCodeSecret('123456', salt, secret),
      ].join(':'),
    });

    const res = await supertest(app).post('/auth/verify-code').send({
      email: 'owner@example.com',
      password: '123456',
      code: '654321',
    });

    expect(res.status).toBe(400);
    expect(res.body.code).toBe('VERIFICATION_INVALID');
    expect(mocks.prisma.verificationChallenge.update).not.toHaveBeenCalled();
    expect(mocks.prisma.verificationChallenge.updateMany).not.toHaveBeenCalled();
    expect(mocks.prisma.user.create).not.toHaveBeenCalled();
  });

  it('me returns user', async () => {
    mocks.prisma.user.findUnique.mockResolvedValue({ id: 'user-1', email: 'owner@example.com', emailVerifiedAt: new Date() });
    mocks.prisma.profile.findMany.mockResolvedValue([{ tenantId: 'tenant-1', role: 'admin', tenant: { shopName: 'Shop' } }]);
    const res = await supertest(app).get('/auth/me');
    expect(res.status).toBe(200);
    expect(res.body.email).toBe('owner@example.com');
  });

  it('change-password requires current', async () => {
    mocks.prisma.user.findUnique.mockResolvedValue({ id: 'user-1', email: 'owner@example.com', passwordHash: '$2a$12$' + 'a'.repeat(53), emailVerifiedAt: new Date() });
    const res = await supertest(app).post('/auth/change-password').send({ currentPassword: '000000', newPassword: '123456' });
    expect(res.status).toBe(401);
  });

  it('logout clears', async () => {
    mocks.prisma.profile.updateMany.mockResolvedValue({ count: 1 });
    const res = await supertest(app).post('/auth/logout').send({});
    expect(res.status).toBe(200);
    expect(mocks.revokeAccessToken).toHaveBeenCalledWith('owner-jti', 1_800_000_000);
  });

  it('rejects malformed logout options before changing session state', async () => {
    const res = await supertest(app)
      .post('/auth/logout')
      .send({ all: 'false' });

    expect(res.status).toBe(400);
    expect(mocks.prisma.profile.updateMany).not.toHaveBeenCalled();
    expect(mocks.prisma.authSession.updateMany).not.toHaveBeenCalled();
    expect(mocks.revokeAccessToken).not.toHaveBeenCalled();
  });
});
