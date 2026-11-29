import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    membershipRequest: { findMany: vi.fn(), findUnique: vi.fn() },
    membershipMessage: { findMany: vi.fn(), findFirst: vi.fn() },
    membershipOffer: { findUnique: vi.fn() },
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

vi.mock('../middleware/auth', () => ({
  systemAdminMiddleware: (req: express.Request, _res: express.Response, next: () => void) => {
    req.auth = { sub: 'sales-admin-1' };
    next();
  },
}));

describe('admin membership routes', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: adminMembershipRoutes } = await import('../routes/admin_membership');
    app = express();
    app.use(express.json());
    app.use('/admin/membership', adminMembershipRoutes);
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
    mocks.d1.batch.mockResolvedValue([
      { meta: { changes: 0 } },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
      { meta: { changes: 1 } },
    ]);
  });

  it('creates a revisioned offer with request features and records the audit event', async () => {
    mocks.prisma.membershipRequest.findUnique.mockResolvedValue({
      id: 'request-1',
      tenantId: 'tenant-1',
      features: ['Inventory', 'Reports'],
      status: 'pending',
    });
    mocks.prisma.membershipOffer.findUnique.mockResolvedValue({
      id: 'offer-1',
      requestId: 'request-1',
      revision: 1,
      status: 'offered',
      amountMinor: 15_000,
      currency: 'KES',
      termMonths: null,
      includedFeatures: ['Inventory', 'Reports'],
    });

    const response = await supertest(app)
      .post('/admin/membership/requests/request-1/offers')
      .send({
        amountMinor: 15_000,
        paymentArrangement: 'Pay by M-Pesa',
        renewalTerms: 'Renewal as agreed',
      });

    expect(response.status).toBe(201);
    expect(response.body.offer).toMatchObject({
      id: 'offer-1',
      revision: 1,
      amountMinor: 15_000,
    });
    expect(mocks.d1.batch).toHaveBeenCalledTimes(1);
    expect(mocks.d1.statements[1].sql).toContain('MAX(revision)');
    expect(mocks.d1.statements[1].values).toContain(
      JSON.stringify(['Inventory', 'Reports']),
    );
    expect(mocks.d1.statements[3].sql).toContain('admin_audit_logs');
  });

  it('rejects attempts to replace an already accepted agreement', async () => {
    mocks.prisma.membershipRequest.findUnique.mockResolvedValue({
      id: 'request-1',
      tenantId: 'tenant-1',
      features: [],
      status: 'accepted',
    });

    const response = await supertest(app)
      .post('/admin/membership/requests/request-1/offers')
      .send({
        amountMinor: 15_000,
        paymentArrangement: 'Pay by M-Pesa',
        renewalTerms: 'Renewal as agreed',
      });

    expect(response.status).toBe(409);
    expect(mocks.d1.batch).not.toHaveBeenCalled();
  });

  it('redacts membership contact data and omits request, sender, and agreement snapshot identities', async () => {
    mocks.prisma.membershipRequest.findMany.mockResolvedValue([{
      id: 'request-1',
      status: 'negotiating',
      features: ['Inventory', 'Call 0712345678'],
      requirements: 'Email owner@example.com or call 0712345678',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      requestedBy: 'private-profile',
      tenant: { id: 'shop-1', shopName: 'Private owner name' },
      offers: [{
        id: 'offer-1',
        revision: 1,
        status: 'offered',
        amountMinor: 15000,
        currency: 'KES',
        termMonths: null,
        paymentArrangement: 'Contact owner@example.com',
        renewalTerms: 'Renewal terms',
        includedFeatures: ['Inventory'],
        additionalConditions: 'Call 0712345678',
        expiresAt: null,
        createdBy: 'private-admin',
      }],
      messages: [{
        id: 'message-1',
        senderType: 'customer',
        senderId: 'private-profile',
        body: 'Call 0712345678',
        createdAt: new Date('2026-11-28T13:00:00.000Z'),
      }],
      agreement: {
        reference: 'agreement-1',
        acceptedAt: new Date('2026-11-28T14:00:00.000Z'),
        snapshot: { email: 'owner@example.com' },
      },
    }]);

    const response = await supertest(app).get('/admin/membership/requests');

    expect(response.status).toBe(200);
    expect(response.body.requests[0]).toMatchObject({
      id: 'request-1',
      features: ['Inventory', 'Call [redacted]'],
      requirements: 'Email [redacted] or call [redacted]',
      tenant: { id: 'shop-1', shopName: 'Shop shop-1' },
      offers: [{
        paymentArrangement: 'Contact [redacted]',
        additionalConditions: 'Call [redacted]',
      }],
      agreement: { reference: 'agreement-1' },
    });
    expect(response.body.requests[0]).not.toHaveProperty('requestedBy');
    expect(response.body.requests[0]).not.toHaveProperty('messages');
    expect(response.body.requests[0].offers[0]).not.toHaveProperty('createdBy');
    expect(response.body.requests[0].agreement).not.toHaveProperty('snapshot');
  });

  it('paginates membership requests without skipping beyond the returned page', async () => {
    const request = (id: string) => ({
      id,
      status: 'pending',
      features: [],
      requirements: '',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      tenant: { id: `shop-${id}`, shopName: 'Private owner name' },
      offers: [],
      agreement: null,
    });
    mocks.prisma.membershipRequest.findMany.mockResolvedValue([
      request('request-2'),
      request('request-1'),
    ]);

    const response = await supertest(app).get('/admin/membership/requests?limit=1');

    expect(response.status).toBe(200);
    expect(response.body.requests.map((item: { id: string }) => item.id)).toEqual(['request-2']);
    expect(response.body.nextCursor).toBe('request-2');
    expect(mocks.prisma.membershipRequest.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ take: 2 }),
    );
  });

  it('paginates and redacts membership messages from newest to older pages', async () => {
    mocks.prisma.membershipRequest.findUnique.mockResolvedValue({ id: 'request-1' });
    mocks.prisma.membershipMessage.findMany.mockResolvedValue([
      {
        id: 'message-new',
        senderType: 'customer',
        senderId: 'private-profile',
        body: 'Call 0712345678',
        createdAt: new Date('2026-11-28T14:00:00.000Z'),
      },
      {
        id: 'message-old',
        senderType: 'sales',
        senderId: 'private-admin',
        body: 'We will reply soon',
        createdAt: new Date('2026-11-28T13:00:00.000Z'),
      },
    ]);

    const response = await supertest(app)
      .get('/admin/membership/requests/request-1/messages?limit=1');

    expect(response.status).toBe(200);
    expect(response.body.messages).toEqual([{
      id: 'message-new',
      senderType: 'customer',
      body: 'Call [redacted]',
      createdAt: '2026-11-28T14:00:00.000Z',
    }]);
    expect(response.body.nextCursor).toBe('message-new');
    expect(response.body.messages[0]).not.toHaveProperty('senderId');
    expect(mocks.prisma.membershipMessage.findMany).toHaveBeenCalledWith(
      expect.objectContaining({ take: 2 }),
    );

    mocks.prisma.membershipMessage.findFirst.mockResolvedValue({ id: 'message-new' });
    mocks.prisma.membershipMessage.findMany.mockResolvedValue([{
      id: 'message-old',
      senderType: 'sales',
      senderId: 'private-admin',
      body: 'We will reply soon',
      createdAt: new Date('2026-11-28T13:00:00.000Z'),
    }]);
    const olderPage = await supertest(app)
      .get('/admin/membership/requests/request-1/messages?limit=1&cursor=message-new');

    expect(olderPage.status).toBe(200);
    expect(olderPage.body.messages.map((item: { id: string }) => item.id)).toEqual(['message-old']);
    expect(olderPage.body.nextCursor).toBeNull();
    expect(mocks.prisma.membershipMessage.findFirst).toHaveBeenCalledWith({
      where: { id: 'message-new', requestId: 'request-1' },
      select: { id: true },
    });
  });

  it('rejects a message cursor from another request', async () => {
    mocks.prisma.membershipRequest.findUnique.mockResolvedValue({ id: 'request-1' });
    mocks.prisma.membershipMessage.findFirst.mockResolvedValue(null);

    const response = await supertest(app)
      .get('/admin/membership/requests/request-1/messages?cursor=foreign-message');

    expect(response.status).toBe(400);
    expect(mocks.prisma.membershipMessage.findMany).not.toHaveBeenCalled();
  });
});
