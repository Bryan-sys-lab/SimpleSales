import express from 'express';
import crypto from 'node:crypto';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';
import { COMMERCIAL_POLICY } from '../lib/commercial_policy';

const mocks = vi.hoisted(() => ({
  prisma: {
    profile: { findFirst: vi.fn() },
    commercialConsentGrant: {
      findFirst: vi.fn(),
      findMany: vi.fn(),
      create: vi.fn(),
      updateMany: vi.fn(),
    },
    commercialContribution: { updateMany: vi.fn() },
    adminAuditLog: { create: vi.fn() },
  },
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks.prisma }));

describe('commercial consent HTTP lifecycle', () => {
  let app: express.Express;
  let role = 'admin';

  beforeAll(async () => {
    const { default: routes } = await import('../routes/commercial_consent');
    app = express();
    app.use(express.json());
    app.use((req, _res, next) => {
      req.user = { id: 'owner-1', tenantId: 'tenant-server-owned', role, name: 'Owner' };
      next();
    });
    app.use('/tenant/commercial-consent', routes);
    app.use(errorHandler);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    role = 'admin';
    mocks.prisma.profile.findFirst.mockResolvedValue({
      createdAt: new Date('2026-09-01T10:00:00Z'),
    });
    mocks.prisma.commercialConsentGrant.findFirst.mockResolvedValue(null);
    mocks.prisma.commercialConsentGrant.findMany.mockResolvedValue([]);
    mocks.prisma.commercialConsentGrant.create.mockImplementation(async ({ data }) => ({ id: 'grant-1', ...data }));
    mocks.prisma.commercialConsentGrant.updateMany.mockResolvedValue({ count: 1 });
    mocks.prisma.commercialContribution.updateMany.mockResolvedValue({ count: 2 });
    mocks.prisma.adminAuditLog.create.mockResolvedValue({ id: 'audit-1' });
  });

  const validGrant = {
    scopes: [...COMMERCIAL_POLICY.enabledScopes],
    noticeVersion: 'commercial-notice-v2',
    noticeDigest: `sha256:${crypto.createHash('sha256').update(COMMERCIAL_POLICY.notice, 'utf8').digest('hex')}`,
    termsVersion: 'terms-privacy-v1',
    schemaVersion: 'ci-contribution-v2',
    dictionaryVersion: '2.0.0',
    appVersion: '100+100',
    captureMethod: 'registration_terms_privacy',
    authorityEvidence: 'terms_and_privacy_accepted',
  };

  it('creates a scoped production grant under the authenticated tenant', async () => {
    const response = await supertest(app).put('/tenant/commercial-consent').send(validGrant);
    expect(response.status).toBe(201);
    expect(response.body.collectionEnabled).toBe(true);
    expect(response.body.grant.tenantId).toBe('tenant-server-owned');
    expect(response.body.grant.scopes).toEqual([...COMMERCIAL_POLICY.enabledScopes].sort());
    expect(response.body.grant.effectiveAt).toBe('2026-09-01T10:00:00.000Z');
    expect(mocks.prisma.commercialConsentGrant.create.mock.calls[0][0].data.effectiveAt)
      .toEqual(new Date('2026-09-01T10:00:00Z'));
  });

  it('rejects unauthorized roles and prohibited extra fields', async () => {
    role = 'cashier';
    expect((await supertest(app).put('/tenant/commercial-consent').send(validGrant)).status).toBe(403);
    role = 'admin';
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      customerName: 'not allowed',
    })).status).toBe(400);
  });

  it('requires an active owner profile before creating a grant', async () => {
    mocks.prisma.profile.findFirst.mockResolvedValue(null);
    const response = await supertest(app).put('/tenant/commercial-consent').send(validGrant);
    expect(response.status).toBe(403);
    expect(mocks.prisma.commercialConsentGrant.create).not.toHaveBeenCalled();
  });

  it('withdraws active grants and records the lifecycle', async () => {
    mocks.prisma.commercialConsentGrant.findMany.mockResolvedValue([{ id: 'grant-1' }]);
    const withdrawnAtUtc = '2026-11-01T00:00:00.000Z';
    const response = await supertest(app).post('/tenant/commercial-consent/withdraw').send({ withdrawnAtUtc });
    expect(response.status).toBe(200);
    expect(response.body.withdrawn).toBe(1);
    expect(response.body.contributionsWithdrawn).toBe(2);
    expect(response.body.collectionEnabled).toBe(true);
    expect(mocks.prisma.commercialConsentGrant.updateMany).toHaveBeenCalledWith({
      where: {
        tenantId: 'tenant-server-owned',
        status: 'active',
        effectiveAt: { lte: new Date(withdrawnAtUtc) },
      },
      data: expect.objectContaining({
        status: 'withdrawn',
        withdrawnAt: new Date(withdrawnAtUtc),
        processingState: 'purge_queued_unsubmitted',
      }),
    });
    expect(mocks.prisma.commercialContribution.updateMany).toHaveBeenCalledWith({
      where: {
        tenantId: 'tenant-server-owned',
        status: 'accepted',
        retentionState: 'active',
        acceptedAt: { lte: new Date(withdrawnAtUtc) },
      },
      data: { status: 'withdrawn', retentionState: 'withdrawn' },
    });
  });

  it('rejects unknown scopes, empty scopes and invalid notice evidence', async () => {
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      scopes: [],
    })).status).toBe(400);
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      scopes: ['unknown_scope'],
    })).status).toBe(400);
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      noticeDigest: 'plain-text',
    })).status).toBe(400);
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      noticeDigest: `sha256:${'0'.repeat(64)}`,
    })).status).toBe(400);
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      noticeVersion: 'commercial-notice-v1-draft',
    })).status).toBe(400);
    expect((await supertest(app).put('/tenant/commercial-consent').send({
      ...validGrant,
      scopes: ['product_demand'],
    })).status).toBe(400);
  });
});
