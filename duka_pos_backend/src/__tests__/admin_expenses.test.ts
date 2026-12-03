import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { errorHandler } from '../lib/http';

const mocks = vi.hoisted(() => ({
  prisma: {
    $queryRaw: vi.fn(),
    sale: { findMany: vi.fn(), aggregate: vi.fn() },
    syncRecord: { findMany: vi.fn() },
    creditLedger: { findMany: vi.fn() },
    costPool: { findMany: vi.fn() },
    ownerTransaction: { findMany: vi.fn() },
    payment: { findMany: vi.fn() },
    mpesaIncoming: { findMany: vi.fn() },
    customer: { groupBy: vi.fn() },
    saleSyncConflict: { findMany: vi.fn() },
    authSession: { groupBy: vi.fn() },
    productVariant: { findMany: vi.fn() },
    stockAdjustment: { findMany: vi.fn() },
    etimsDevice: { findMany: vi.fn() },
    etimsReceipt: { findMany: vi.fn() },
    etimsZReport: { findMany: vi.fn() },
    partner: { findMany: vi.fn() },
    partnerDelivery: { findMany: vi.fn() },
    adminAuditLog: { create: vi.fn() },
    authAuditEvent: { findMany: vi.fn() },
    deviceAuthorization: { findMany: vi.fn() },
    cloudBackup: { findMany: vi.fn() },
    receiptLink: { findMany: vi.fn() },
    deletionLedger: { findMany: vi.fn() },
    saleItem: { findMany: vi.fn() },
    salePayment: { findMany: vi.fn() },
    saleEvidence: { findMany: vi.fn() },
    appSession: { groupBy: vi.fn() },
    telemetryEvent: { groupBy: vi.fn(), findMany: vi.fn() },
    tenant: { findMany: vi.fn() },
    payHeroChannelRegistration: { findMany: vi.fn() },
  },
  database: { prepare: vi.fn(), batch: vi.fn() },
  statement: { bind: vi.fn(), all: vi.fn(), first: vi.fn() },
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

describe('admin expense listing', () => {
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
  });

  it('nets refunds and credit notes from the admin sales summary', async () => {
    mocks.prisma.sale.findMany.mockResolvedValue([]);
    mocks.prisma.sale.aggregate.mockResolvedValue({
      _sum: { total: 150, profit: 50 },
      _count: { _all: 1 },
    });
    mocks.prisma.$queryRaw.mockResolvedValue([
      { total_minor: 5000, profit_minor: 1000 },
    ]);

    const response = await supertest(app).get(
      '/admin/sales?from=2026-10-01T00:00:00.000Z&to=2026-10-31T23:59:59.999Z',
    );

    expect(response.status).toBe(200);
    expect(response.body.summary).toEqual({
      total: 100,
      profit: 40,
      transactions: 1,
    });
    expect(mocks.prisma.$queryRaw).toHaveBeenCalledTimes(1);
  });

  it('includes shop expenses and identifies platform expenses separately', async () => {
    const records = [
      {
        id: 'shop-expense',
        tenantId: 'shop-1',
        deviceId: 'till-1',
        payload: { categoryId: 'stock', note: 'Restocked goods', amountMinor: 12500 },
        createdAt: new Date('2026-11-28T12:00:00.000Z'),
        tenant: { id: 'shop-1', shopName: 'Main shop' },
      },
      {
        id: 'platform-expense',
        tenantId: 'shop-1',
        deviceId: 'admin',
        payload: { category: 'Hosting', description: 'Monthly hosting', amount: 5000 },
        createdAt: new Date('2026-11-27T12:00:00.000Z'),
        tenant: { id: 'shop-1', shopName: 'Main shop' },
      },
    ];
    mocks.prisma.syncRecord.findMany.mockResolvedValue(records);

    const response = await supertest(app).get('/admin/expenses');

    expect(response.status).toBe(200);
    expect(response.body.items).toMatchObject([
      {
        id: 'shop-expense',
        source: 'shop',
        tenant: { id: 'shop-1', shopName: 'Main shop' },
        category: 'stock',
        description: 'Restocked goods',
        amount: 12500,
      },
      {
        id: 'platform-expense',
        source: 'platform',
        category: 'Hosting',
        amount: 5000,
      },
    ]);
    expect(mocks.prisma.syncRecord.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { kind: 'expenses' },
      take: 101,
    }));
  });

  it('paginates expense rows with a stable createdAt and ID cursor', async () => {
    const records = [
      {
        id: 'expense-1',
        tenantId: 'shop-1',
        deviceId: 'till-1',
        payload: { amountMinor: 12500 },
        createdAt: new Date('2026-11-28T12:00:00.000Z'),
        tenant: { id: 'shop-1', shopName: 'Main shop' },
      },
      {
        id: 'expense-2',
        tenantId: 'shop-1',
        deviceId: 'till-1',
        payload: { amountMinor: 2500 },
        createdAt: new Date('2026-11-27T12:00:00.000Z'),
        tenant: { id: 'shop-1', shopName: 'Main shop' },
      },
    ];
    mocks.prisma.syncRecord.findMany.mockResolvedValueOnce(records).mockResolvedValueOnce([records[1]]);

    const firstPage = await supertest(app).get('/admin/expenses?limit=1');
    expect(firstPage.status).toBe(200);
    expect(firstPage.body.items.map((item: { id: string }) => item.id)).toEqual(['expense-1']);
    expect(firstPage.body.nextCursor).toBe('expense-1');
    expect(mocks.prisma.syncRecord.findMany).toHaveBeenNthCalledWith(1, expect.objectContaining({
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 2,
    }));

    const secondPage = await supertest(app).get('/admin/expenses?limit=1&cursor=expense-1');
    expect(secondPage.status).toBe(200);
    expect(secondPage.body.items.map((item: { id: string }) => item.id)).toEqual(['expense-2']);
    expect(secondPage.body.nextCursor).toBeNull();
    expect(mocks.prisma.syncRecord.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      cursor: { id: 'expense-1' },
      skip: 1,
      take: 2,
    }));
  });

  it('paginates app-activity session groups without exposing event content', async () => {
    const at = new Date('2026-11-28T12:00:00.000Z');
    mocks.prisma.telemetryEvent.groupBy.mockResolvedValue([
      { sessionJti: 'session-1', tenantId: 'shop-1', _count: { _all: 2 }, _min: { at }, _max: { at } },
      { sessionJti: 'session-2', tenantId: 'shop-2', _count: { _all: 1 }, _min: { at }, _max: { at } },
    ]);
    mocks.prisma.tenant.findMany.mockResolvedValue([
      { id: 'shop-1', shopName: 'Main shop' },
      { id: 'shop-2', shopName: 'Second shop' },
    ]);
    mocks.prisma.telemetryEvent.findMany.mockResolvedValue([
      { sessionJti: 'session-1', deviceId: 'private-device-hash' },
      { sessionJti: 'session-2', deviceId: null },
    ]);

    const response = await supertest(app).get('/admin/sessions?limit=1&offset=2&from=2026-11-01T00%3A00%3A00.000Z');

    expect(response.status).toBe(200);
    expect(response.body.sessions).toHaveLength(1);
    expect(response.body.nextOffset).toBe(3);
    expect(mocks.prisma.telemetryEvent.groupBy).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ at: { gte: new Date('2026-11-01T00:00:00.000Z') } }),
      skip: 2,
      take: 2,
      orderBy: [{ _max: { at: 'desc' } }, { sessionJti: 'asc' }, { tenantId: 'asc' }],
    }));
    expect(response.body.sessions[0].deviceId).toHaveLength(12);
    expect(response.body.sessions[0].deviceId).not.toBe('private-device-hash');
  });

  it('lists cost pools and owner transactions without names, staff identity, or free-form notes', async () => {
    mocks.prisma.costPool.findMany.mockResolvedValue([{
      id: 'pool-1',
      tenantId: 'shop-1',
      poolType: 'lot',
      investedMinor: 12000,
      recoveredMinor: 5000,
      profitMinor: 1500,
      writtenOffMinor: 200,
      remainingQuantityMicrounits: 750000,
      status: 'open',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      updatedAt: new Date('2026-11-29T12:00:00.000Z'),
      name: 'Private pool name',
    }]);
    mocks.prisma.ownerTransaction.findMany.mockResolvedValue([{
      id: 'owner-txn-1',
      tenantId: 'shop-1',
      transactionType: 'capital_in',
      amountMinor: 25000,
      shiftId: 7,
      createdAt: new Date('2026-11-28T13:00:00.000Z'),
      staffId: 'profile-1',
      staffName: 'Private staff name',
      note: 'Private note',
    }]);

    const [poolsResponse, transactionsResponse] = await Promise.all([
      supertest(app).get('/admin/cost-pools?tenantId=shop-1&from=2026-11-01T00:00:00.000Z&to=2026-11-30T00:00:00.000Z'),
      supertest(app).get('/admin/owner-transactions?tenantId=shop-1&from=2026-11-01T00:00:00.000Z&to=2026-11-30T00:00:00.000Z'),
    ]);

    expect(poolsResponse.status).toBe(200);
    expect(poolsResponse.body.costPools[0]).toEqual({
      id: 'pool-1',
      tenantId: 'shop-1',
      poolType: 'lot',
      investedMinor: 12000,
      recoveredMinor: 5000,
      profitMinor: 1500,
      writtenOffMinor: 200,
      remainingQuantityMicrounits: 750000,
      status: 'open',
      createdAt: '2026-11-28T12:00:00.000Z',
      updatedAt: '2026-11-29T12:00:00.000Z',
    });
    expect(transactionsResponse.status).toBe(200);
    expect(transactionsResponse.body.ownerTransactions[0]).toEqual({
      id: 'owner-txn-1',
      tenantId: 'shop-1',
      transactionType: 'capital_in',
      amountMinor: 25000,
      shiftId: 7,
      createdAt: '2026-11-28T13:00:00.000Z',
    });
    expect(mocks.prisma.costPool.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        tenantId: 'shop-1',
        createdAt: {
          gte: new Date('2026-11-01T00:00:00.000Z'),
          lte: new Date('2026-11-30T00:00:00.000Z'),
        },
      }),
      take: 101,
    }));
    expect(mocks.prisma.ownerTransaction.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.not.objectContaining({ staffName: true, staffId: true, note: true }),
    }));
  });

  it('lists payment activity without payer, provider, or receipt identifiers', async () => {
    mocks.prisma.payment.findMany.mockResolvedValue([{
      id: 'payment-1',
      tenantId: 'shop-1',
      amount: 1250,
      status: 'COMPLETED',
      paymentMode: 'stk',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      phoneNumber: '0712345678',
      staffName: 'Private staff name',
      reference: 'private-reference',
      providerReference: 'provider-reference',
    }]);
    mocks.prisma.mpesaIncoming.findMany.mockResolvedValue([{
      id: 'incoming-1',
      tenantId: 'shop-1',
      amount: 250,
      status: 'unclaimed',
      receivedAt: new Date('2026-11-28T13:00:00.000Z'),
      payerLabel: 'Private payer 123',
      transId: 'receipt-code',
      billRef: 'private-bill-reference',
    }]);

    const response = await supertest(app).get('/admin/payment-records?tenantId=shop-1');

    expect(response.status).toBe(200);
    expect(response.body.paymentIntents[0]).toEqual({
      id: 'payment-1',
      tenantId: 'shop-1',
      amountMinor: 125000,
      status: 'COMPLETED',
      paymentMode: 'stk',
      createdAt: '2026-11-28T12:00:00.000Z',
    });
    expect(response.body.incomingCollections[0]).toEqual({
      id: 'incoming-1',
      tenantId: 'shop-1',
      amountMinor: 25000,
      status: 'unclaimed',
      receivedAt: '2026-11-28T13:00:00.000Z',
    });
    expect(mocks.prisma.payment.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { tenantId: 'shop-1' },
      take: 101,
      select: expect.not.objectContaining({ phoneNumber: true, staffName: true, reference: true }),
    }));
    expect(mocks.prisma.mpesaIncoming.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.not.objectContaining({ payerLabel: true, transId: true, billRef: true }),
    }));
  });

  it('reports credit exposure as per-shop aggregates without customer identity', async () => {
    mocks.prisma.customer.groupBy.mockResolvedValue([{
      tenantId: 'shop-1',
      _count: { _all: 4 },
      _sum: { balanceMinor: 17500 },
      name: 'Private customer name',
      phone: '0712345678',
    }]);

    const response = await supertest(app).get('/admin/credit-exposure');

    expect(response.status).toBe(200);
    expect(response.body.shops).toEqual([{
      tenantId: 'shop-1',
      customerAccounts: 4,
      netCreditBalanceMinor: 17500,
    }]);
    expect(mocks.prisma.customer.groupBy).toHaveBeenCalledWith({
      by: ['tenantId'],
      _count: { _all: true },
      _sum: { balanceMinor: true },
    });
  });

  it('lists sale sync conflicts without exposing the original sale payload or device identity', async () => {
    mocks.prisma.saleSyncConflict.findMany.mockResolvedValue([{
      id: 'conflict-1',
      tenantId: 'shop-1',
      reason: 'Stock conflict for order; contact owner at owner@example.com',
      status: 'open',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      resolvedAt: null,
      payload: { customerName: 'Private customer' },
      deviceId: 'private-device',
      resolvedBy: 'private-profile',
    }]);

    const response = await supertest(app).get('/admin/sale-conflicts');

    expect(response.status).toBe(200);
    expect(response.body.conflicts[0]).toEqual({
      id: 'conflict-1',
      tenantId: 'shop-1',
      reason: 'Stock conflict for order; contact owner at [redacted]',
      status: 'open',
      createdAt: '2026-11-28T12:00:00.000Z',
      resolvedAt: null,
    });
    expect(mocks.prisma.saleSyncConflict.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.not.objectContaining({ payload: true, deviceId: true, resolvedBy: true }),
    }));
  });

  it('shows active authenticated session counts without exposing session identity or credential fields', async () => {
    mocks.prisma.authSession.groupBy.mockResolvedValue([{
      tenantId: 'shop-1',
      actorType: 'staff',
      _count: { _all: 3 },
      _max: { lastSeenAt: new Date('2026-11-28T12:00:00.000Z') },
      profileId: 'private-profile',
      refreshTokenHash: 'private-token-hash',
      ip: '192.0.2.1',
      userAgent: 'private-agent',
    }]);
    mocks.prisma.appSession.groupBy.mockResolvedValue([{
      tenantId: 'shop-1',
      _count: { _all: 2 },
      _max: { createdAt: new Date('2026-11-28T10:00:00.000Z') },
      accessToken: 'private-access-token',
      refreshToken: 'private-refresh-token',
    }]);

    const response = await supertest(app).get('/admin/auth-sessions/summary?tenantId=shop-1');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({
      totalActive: 3,
      sessions: [{
        tenantId: 'shop-1',
        actorType: 'staff',
        activeCount: 3,
        lastSeenAt: '2026-11-28T12:00:00.000Z',
      }],
      legacyAppSessions: [{
        tenantId: 'shop-1',
        activeCount: 2,
        latestIssuedAt: '2026-11-28T10:00:00.000Z',
      }],
    });
    expect(mocks.prisma.authSession.groupBy).toHaveBeenCalledWith(expect.objectContaining({
      by: ['tenantId', 'actorType'],
      where: expect.objectContaining({
        tenantId: 'shop-1',
        revokedAt: null,
      }),
    }));
    expect(mocks.prisma.appSession.groupBy).toHaveBeenCalledWith(expect.objectContaining({
      by: ['tenantId'],
      where: expect.objectContaining({ tenantId: 'shop-1' }),
    }));
  });

  it('lists variant stock and adjustments without staff identity or free-form reason text', async () => {
    mocks.prisma.productVariant.findMany.mockResolvedValue([{
      id: 'variant-1',
      tenantId: 'shop-1',
      productId: 'product-1',
      name: 'Large 0712345678',
      sku: 'sku-1',
      unit: 'each',
      sizeMl: 0,
      sellPrice: 125,
      costPrice: 75,
      stockQty: 4,
      reservedQty: 1,
      reorderLevel: 2,
      active: true,
      updatedAt: new Date('2026-11-28T12:00:00.000Z'),
      product: { name: 'Tea', category: 'Drinks' },
      syncKey: 'private-sync-key',
    }]);
    mocks.prisma.stockAdjustment.findMany.mockResolvedValue([{
      id: 'adjustment-1',
      tenantId: 'shop-1',
      productId: 'product-1',
      delta: -2,
      createdAt: new Date('2026-11-28T13:00:00.000Z'),
      product: { name: 'Tea', category: 'Drinks' },
      reason: 'Email owner@example.com',
      staffId: 'private-profile',
    }]);

    const response = await supertest(app).get('/admin/inventory-records?tenantId=shop-1');

    expect(response.status).toBe(200);
    expect(response.body.variants[0]).toEqual({
      id: 'variant-1',
      tenantId: 'shop-1',
      productId: 'product-1',
      productName: 'Tea',
      category: 'Drinks',
      name: 'Large [redacted]',
      sku: 'sku-1',
      unit: 'each',
      sizeMl: 0,
      sellPrice: 125,
      costPrice: 75,
      stockQty: 4,
      reservedQty: 1,
      reorderLevel: 2,
      active: true,
      updatedAt: '2026-11-28T12:00:00.000Z',
    });
    expect(response.body.adjustments[0]).toEqual({
      id: 'adjustment-1',
      tenantId: 'shop-1',
      productId: 'product-1',
      productName: 'Tea',
      category: 'Drinks',
      delta: -2,
      createdAt: '2026-11-28T13:00:00.000Z',
    });
    expect(mocks.prisma.stockAdjustment.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.not.objectContaining({ reason: true, staffId: true }),
    }));
  });

  it('paginates inventory collections independently with stable record cursors', async () => {
    const variant = (id: string, day: number) => ({
      id,
      tenantId: 'shop-1',
      productId: 'product-1',
      name: 'Large',
      sku: 'sku-1',
      unit: 'each',
      sizeMl: 0,
      sellPrice: 125,
      costPrice: 75,
      stockQty: 4,
      reservedQty: 1,
      reorderLevel: 2,
      active: true,
      updatedAt: new Date(`2026-11-${day}T12:00:00.000Z`),
      product: { name: 'Tea', category: 'Drinks' },
    });
    const adjustment = (id: string, day: number) => ({
      id,
      tenantId: 'shop-1',
      productId: 'product-1',
      delta: 1,
      createdAt: new Date(`2026-11-${day}T12:00:00.000Z`),
      product: { name: 'Tea', category: 'Drinks' },
    });
    mocks.prisma.productVariant.findMany
      .mockResolvedValueOnce([variant('variant-1', 29), variant('variant-2', 28)])
      .mockResolvedValueOnce([variant('variant-2', 28)]);
    mocks.prisma.stockAdjustment.findMany
      .mockResolvedValueOnce([adjustment('adjustment-1', 29), adjustment('adjustment-2', 28)])
      .mockResolvedValueOnce([]);

    const firstPage = await supertest(app).get('/admin/inventory-records?limit=1');
    const secondPage = await supertest(app)
      .get('/admin/inventory-records?limit=1&variantsCursor=variant-1');

    expect(firstPage.status).toBe(200);
    expect(firstPage.body.variants.map((row: { id: string }) => row.id)).toEqual(['variant-1']);
    expect(firstPage.body.adjustments.map((row: { id: string }) => row.id)).toEqual(['adjustment-1']);
    expect(firstPage.body.nextCursors).toEqual({ variants: 'variant-1', adjustments: 'adjustment-1' });
    expect(secondPage.status).toBe(200);
    expect(secondPage.body.variants.map((row: { id: string }) => row.id)).toEqual(['variant-2']);
    expect(secondPage.body.nextCursors).toEqual({ variants: null, adjustments: null });
    expect(mocks.prisma.productVariant.findMany).toHaveBeenNthCalledWith(2, expect.objectContaining({
      cursor: { id: 'variant-1' },
      skip: 1,
      take: 2,
    }));
  });

  it('lists eTIMS operational records without tax IDs, device secrets, receipt payloads, or QR data', async () => {
    mocks.prisma.etimsDevice.findMany.mockResolvedValue([{
      id: 'device-1',
      tenantId: 'shop-1',
      status: 'active',
      registeredAt: new Date('2026-11-28T10:00:00.000Z'),
      initialisedAt: new Date('2026-11-28T11:00:00.000Z'),
      tin: 'A123456789B',
      accessKey: 'private-access-key',
      encryptionKey: 'private-encryption-key',
    }]);
    mocks.prisma.etimsReceipt.findMany.mockResolvedValue([{
      id: 'receipt-1',
      tenantId: 'shop-1',
      status: 'rejected',
      documentType: 'invoice',
      total: '1200.00',
      vatTotal: '192.00',
      itemCount: 2,
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      issuedAt: null,
      payload: { buyerTin: 'A123456789B' },
      receiptNumber: 'private-receipt',
      qrPayload: 'private-qr',
    }]);
    mocks.prisma.etimsZReport.findMany.mockResolvedValue([{
      id: 'z-report-1',
      tenantId: 'shop-1',
      zNumber: 8,
      businessDate: new Date('2026-11-28T00:00:00.000Z'),
      invoiceCount: 4,
      total: '4800.00',
      vatTotal: '768.00',
      pendingCount: 1,
      rejectedCount: 1,
      status: 'failed',
      createdAt: new Date('2026-11-29T00:00:00.000Z'),
      failureReason: 'private failure detail',
    }]);

    const response = await supertest(app).get('/admin/etims-records');

    expect(response.status).toBe(200);
    expect(response.body.devices[0]).toEqual({
      id: 'device-1',
      tenantId: 'shop-1',
      status: 'active',
      registeredAt: '2026-11-28T10:00:00.000Z',
      initialisedAt: '2026-11-28T11:00:00.000Z',
    });
    expect(response.body.receipts[0]).toMatchObject({
      id: 'receipt-1',
      status: 'rejected',
      total: '1200.00',
      vatTotal: '192.00',
    });
    expect(response.body.zReports[0]).toMatchObject({
      id: 'z-report-1',
      status: 'failed',
      pendingCount: 1,
      rejectedCount: 1,
    });
    expect(response.body.devices[0]).not.toHaveProperty('accessKey');
    expect(response.body.devices[0]).not.toHaveProperty('tin');
    expect(response.body.receipts[0]).not.toHaveProperty('payload');
    expect(response.body.receipts[0]).not.toHaveProperty('qrPayload');
    expect(response.body.zReports[0]).not.toHaveProperty('failureReason');
  });

  it('shows partner delivery health without returning names, credential prefixes, scopes, snapshots, or hashes', async () => {
    mocks.prisma.partner.findMany.mockResolvedValue([{
      id: 'partner-1',
      status: 'contracted',
      legalName: 'Private partner name',
      purpose: 'Private partner purpose',
      contractRef: 'private-contract',
      grants: [{
        id: 'grant-1',
        productId: 'supplier_replenishment_supply',
        status: 'active',
        expiresAt: new Date('2026-12-01T00:00:00.000Z'),
        quotaPerDay: 100,
        permittedScope: 'Private scope',
        snapshotId: 'private-snapshot',
      }],
      credentials: [{
        id: 'credential-1',
        status: 'active',
        expiresAt: new Date('2026-12-01T00:00:00.000Z'),
        quotaPerDay: 100,
        revokedAt: null,
        keyPrefix: 'secret-prefix',
        keyHash: 'secret-hash',
      }],
      deliveries: [{
        id: 'delivery-1',
        status: 'delivered',
        productId: 'supplier_replenishment_supply',
        createdAt: new Date('2026-11-28T12:00:00.000Z'),
        snapshotId: 'private-snapshot',
        responseHash: 'private-hash',
      }],
    }]);
    mocks.prisma.adminAuditLog.create.mockResolvedValue({ id: 'audit-1' });

    const response = await supertest(app).get('/admin/commercial/partners');

    expect(response.status).toBe(200);
    expect(response.body.partners[0]).toMatchObject({
      id: 'partner-1',
      status: 'contracted',
      grants: [{ id: 'grant-1', status: 'active' }],
      credentials: [{ id: 'credential-1', status: 'active' }],
      deliveries: [{ id: 'delivery-1', status: 'delivered' }],
      nextDeliveryCursor: null,
    });
    expect(response.body.partners[0]).not.toHaveProperty('legalName');
    expect(response.body.partners[0].credentials[0]).not.toHaveProperty('keyPrefix');
    expect(response.body.partners[0].credentials[0]).not.toHaveProperty('keyHash');
    expect(response.body.partners[0].grants[0]).not.toHaveProperty('snapshotId');
    expect(response.body.partners[0].deliveries[0]).not.toHaveProperty('responseHash');
  });

  it('paginates older partner deliveries without returning hashes or snapshot identifiers', async () => {
    mocks.prisma.partnerDelivery.findMany.mockResolvedValue([
      {
        id: 'delivery-2',
        status: 'delivered',
        productId: 'supplier_replenishment_supply',
        createdAt: new Date('2026-11-27T12:00:00.000Z'),
        responseHash: 'private-hash',
        snapshotId: 'private-snapshot',
      },
      {
        id: 'delivery-1',
        status: 'failed',
        productId: 'supplier_replenishment_supply',
        createdAt: new Date('2026-11-26T12:00:00.000Z'),
        responseHash: 'private-hash',
        snapshotId: 'private-snapshot',
      },
    ]);

    const response = await supertest(app)
      .get('/admin/commercial/partners/partner-1/deliveries?limit=1&cursor=delivery-newest');

    expect(response.status).toBe(200);
    expect(response.body.deliveries).toEqual([{
      id: 'delivery-2',
      status: 'delivered',
      productId: 'supplier_replenishment_supply',
      createdAt: '2026-11-27T12:00:00.000Z',
    }]);
    expect(response.body.nextCursor).toBe('delivery-2');
    expect(mocks.prisma.partnerDelivery.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { partnerId: 'partner-1' },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      cursor: { id: 'delivery-newest' },
      skip: 1,
      take: 2,
      select: { id: true, status: true, productId: true, createdAt: true },
    }));
    expect(mocks.prisma.adminAuditLog.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ action: 'view_partner_delivery_history' }),
    }));
  });

  it('shows security activity without user, profile, device, network, or metadata identifiers', async () => {
    mocks.prisma.authAuditEvent.findMany.mockResolvedValue([{
      id: 'auth-event-1',
      tenantId: 'shop-1',
      eventType: 'login',
      outcome: 'success',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      userId: 'private-user',
      profileId: 'private-profile',
      deviceId: 'private-device',
      ip: '192.0.2.1',
      userAgent: 'private-agent',
      metadata: { email: 'owner@example.com' },
    }]);
    mocks.prisma.deviceAuthorization.findMany.mockResolvedValue([{
      id: 'authorization-1',
      tenantId: 'shop-1',
      status: 'active',
      enrolledAt: new Date('2026-11-27T12:00:00.000Z'),
      lastSeenAt: new Date('2026-11-28T12:00:00.000Z'),
      revokedAt: null,
      offlineLeaseExpiresAt: new Date('2026-12-01T12:00:00.000Z'),
      credentialVersion: 3,
      profileId: 'private-profile',
      deviceId: 'private-device',
      label: 'Owner phone',
      platform: 'private-platform',
    }]);

    const response = await supertest(app).get('/admin/security-records');

    expect(response.status).toBe(200);
    expect(response.body.authEvents[0]).toMatchObject({
      id: 'auth-event-1',
      tenantId: 'shop-1',
      eventType: 'login',
      outcome: 'success',
    });
    expect(response.body.authEvents[0]).not.toHaveProperty('userId');
    expect(response.body.authEvents[0]).not.toHaveProperty('ip');
    expect(response.body.authEvents[0]).not.toHaveProperty('metadata');
    expect(response.body.deviceAuthorizations[0]).toMatchObject({
      id: 'authorization-1',
      tenantId: 'shop-1',
      status: 'active',
      credentialVersion: 3,
    });
    expect(response.body.deviceAuthorizations[0]).not.toHaveProperty('deviceId');
    expect(response.body.deviceAuthorizations[0]).not.toHaveProperty('profileId');
    expect(response.body.deviceAuthorizations[0]).not.toHaveProperty('label');
  });

  it('labels client-reported sign-in events and exposes only their reported time', async () => {
    mocks.prisma.authAuditEvent.findMany.mockResolvedValue([{
      id: 'client-event-1',
      tenantId: 'shop-1',
      eventType: 'client_reported_staff_login_denied',
      outcome: 'denied',
      createdAt: new Date('2026-11-28T12:05:00.000Z'),
      metadata: {
        source: 'client_reported',
        reportedAt: '2026-11-28T12:00:00.000Z',
        username: 'must-not-be-returned',
      },
    }]);
    mocks.prisma.deviceAuthorization.findMany.mockResolvedValue([]);

    const response = await supertest(app).get('/admin/security-records');

    expect(response.status).toBe(200);
    expect(response.body.authEvents[0]).toMatchObject({
      id: 'client-event-1',
      source: 'client_reported',
      reportedAt: '2026-11-28T12:00:00.000Z',
    });
    expect(response.body.authEvents[0]).not.toHaveProperty('metadata');
    expect(JSON.stringify(response.body.authEvents[0]))
      .not.toContain('must-not-be-returned');
  });

  it('shows backup, receipt-link, and deletion metadata without opaque payloads or subject identities', async () => {
    mocks.prisma.cloudBackup.findMany.mockResolvedValue([{
      id: 'backup-1',
      tenantId: 'shop-1',
      kind: 'device_bound',
      storageKey: 'private-r2-object-key',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      workspaceKey: 'private-workspace',
      snapshotHash: 'private-hash',
      payload: 'encrypted-private-payload',
    }]);
    mocks.prisma.receiptLink.findMany.mockResolvedValue([{
      id: 'link-1',
      tenantId: 'shop-1',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000),
      revokedAt: null,
      token: 'private-token',
      snapshot: { buyerName: 'Private buyer' },
    }]);
    mocks.prisma.deletionLedger.findMany.mockResolvedValue([{
      id: 'deletion-1',
      tenantId: 'shop-1',
      subjectType: 'customer',
      completedAt: new Date('2026-11-28T12:00:00.000Z'),
      subjectId: 'private-subject',
      reason: 'Private deletion reason',
    }]);

    const response = await supertest(app).get('/admin/privacy-records');

    expect(response.status).toBe(200);
    expect(response.body.backups[0]).toMatchObject({
      id: 'backup-1',
      tenantId: 'shop-1',
      kind: 'device_bound',
      storageMode: 'r2',
    });
    expect(response.body.backups[0]).not.toHaveProperty('storageKey');
    expect(response.body.backups[0]).not.toHaveProperty('payload');
    expect(response.body.receiptLinks[0]).toMatchObject({ id: 'link-1', status: 'active' });
    expect(response.body.receiptLinks[0]).not.toHaveProperty('token');
    expect(response.body.receiptLinks[0]).not.toHaveProperty('snapshot');
    expect(response.body.deletions[0]).toMatchObject({ id: 'deletion-1', subjectType: 'customer' });
    expect(response.body.deletions[0]).not.toHaveProperty('subjectId');
    expect(response.body.deletions[0]).not.toHaveProperty('reason');
  });

  it('shows sale line and evidence metadata without tender, buyer, staff, object-key, or photo URLs', async () => {
    mocks.prisma.saleItem.findMany.mockResolvedValue([{
      id: 'sale-item-1',
      tenantId: 'shop-1',
      saleId: 'sale-1',
      productName: 'Tea owner@example.com',
      qty: '2',
      unitPrice: '50.00',
      unitCost: '25.00',
      taxableAmount: '100.00',
      vatAmount: '16.00',
      taxClass: 'standard',
      vatRateBps: 1600,
      portion: 'full',
      portionMl: 0,
      paymentReference: 'private-reference',
      buyerName: 'Private buyer',
      staffName: 'Private staff',
    }]);
    mocks.prisma.saleEvidence.findMany.mockResolvedValue([{
      id: 'evidence-1',
      tenantId: 'shop-1',
      saleId: 'sale-1',
      mimeType: 'image/jpeg',
      byteSize: 2048,
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      objectKey: 'private-r2-key',
      publicUrl: 'https://private.example/photo',
      createdBy: 'private-profile',
    }]);
    mocks.prisma.salePayment.findMany.mockResolvedValue([{
      id: 'sale-payment-1',
      tenantId: 'shop-1',
      saleId: 'sale-1',
      method: 'cash',
      amount: '100.00',
      tendered: '120.00',
      change: '20.00',
      status: 'confirmed',
      createdAt: new Date('2026-11-28T12:00:00.000Z'),
      localUuid: 'private-local-uuid',
      reference: 'private-tender-reference',
    }]);

    const response = await supertest(app).get('/admin/sale-records');

    expect(response.status).toBe(200);
    expect(response.body.items[0]).toMatchObject({
      id: 'sale-item-1',
      tenantId: 'shop-1',
      saleId: 'sale-1',
      productName: 'Tea [redacted]',
      quantity: 2,
      unitPrice: 50,
      vatAmount: 16,
    });
    expect(response.body.items[0]).not.toHaveProperty('buyerName');
    expect(response.body.items[0]).not.toHaveProperty('paymentReference');
    expect(response.body.payments[0]).toMatchObject({
      id: 'sale-payment-1',
      saleId: 'sale-1',
      method: 'cash',
      amount: 100,
      tendered: 120,
      change: 20,
      status: 'confirmed',
    });
    expect(response.body.payments[0]).not.toHaveProperty('localUuid');
    expect(response.body.payments[0]).not.toHaveProperty('reference');
    expect(response.body.evidence[0]).toMatchObject({
      id: 'evidence-1',
      mimeType: 'image/jpeg',
      byteSize: 2048,
    });
    expect(response.body.evidence[0]).not.toHaveProperty('objectKey');
    expect(response.body.evidence[0]).not.toHaveProperty('publicUrl');
    expect(response.body.evidence[0]).not.toHaveProperty('createdBy');
  });

  it('shows payment-channel registration status without fingerprints or destination account details', async () => {
    mocks.prisma.payHeroChannelRegistration.findMany.mockResolvedValue([{
      fingerprint: 'private-channel-fingerprint',
      tenantId: 'shop-1',
      channelType: 'bank',
      status: 'REGISTERED',
      channelId: 42,
      createdAt: new Date('2026-11-27T12:00:00.000Z'),
      updatedAt: new Date('2026-11-28T12:00:00.000Z'),
      shortCode: 'private-short-code',
      accountNumber: 'private-account-number',
    }]);

    const response = await supertest(app).get('/admin/billing/channel-registrations?limit=500');

    expect(response.status).toBe(200);
    expect(response.body.registrations[0]).toEqual({
      tenantId: 'shop-1',
      channelType: 'bank',
      status: 'REGISTERED',
      channelId: 42,
      createdAt: '2026-11-27T12:00:00.000Z',
      updatedAt: '2026-11-28T12:00:00.000Z',
    });
    expect(response.body.registrations[0]).not.toHaveProperty('fingerprint');
    expect(response.body.registrations[0]).not.toHaveProperty('shortCode');
    expect(response.body.registrations[0]).not.toHaveProperty('accountNumber');
    expect(mocks.prisma.payHeroChannelRegistration.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.not.objectContaining({ fingerprint: true, shortCode: true, accountNumber: true }),
    }));
  });

  it('paginates channel registrations without returning fingerprints as cursors', async () => {
    mocks.prisma.payHeroChannelRegistration.findMany.mockResolvedValue([
      {
        fingerprint: 'private-channel-fingerprint-1',
        tenantId: 'shop-1',
        channelType: 'till',
        status: 'REGISTERED',
        channelId: 41,
        createdAt: new Date('2026-11-27T12:00:00.000Z'),
        updatedAt: new Date('2026-11-28T12:00:00.000Z'),
      },
      {
        fingerprint: 'private-channel-fingerprint-2',
        tenantId: 'shop-2',
        channelType: 'paybill',
        status: 'REGISTERED',
        channelId: 42,
        createdAt: new Date('2026-11-26T12:00:00.000Z'),
        updatedAt: new Date('2026-11-27T12:00:00.000Z'),
      },
    ]);

    const response = await supertest(app).get('/admin/billing/channel-registrations?limit=1&offset=0');

    expect(response.status).toBe(200);
    expect(response.body.registrations).toHaveLength(1);
    expect(response.body.nextOffset).toBe(1);
    expect(JSON.stringify(response.body)).not.toContain('private-channel-fingerprint');
    expect(mocks.prisma.payHeroChannelRegistration.findMany).toHaveBeenCalledWith(expect.objectContaining({
      skip: 0,
      take: 2,
    }));
  });

  it('exposes a paginated, minimized financial evidence ledger for Admin', async () => {
    const records = [
      {
        id: 'evidence-1',
        tenant_id: 'shop-1',
        event_type: 'sale',
        source_type: 'sale',
        occurred_at_utc: '2026-11-28T12:00:00.000Z',
        revenue_minor: 12300,
        cash_in_minor: 12300,
        cash_out_minor: 0,
        cogs_minor: 4500,
        operating_expense_minor: 0,
        tax_collected_minor: 0,
        receivable_delta_minor: 0,
        payable_delta_minor: 0,
        customer_deposit_delta_minor: 0,
        inventory_delta_milliunits: -1000,
        server_integrity_hash: 'a'.repeat(64),
        chain_status: 'sanitized_v1_verified',
        shop_name: 'Main shop',
      },
      {
        id: 'evidence-2',
        tenant_id: 'shop-1',
        event_type: 'refund',
        source_type: 'return',
        occurred_at_utc: '2026-11-27T12:00:00.000Z',
        revenue_minor: -500,
        cash_in_minor: 0,
        cash_out_minor: 500,
        cogs_minor: 0,
        operating_expense_minor: 0,
        tax_collected_minor: 0,
        receivable_delta_minor: 0,
        payable_delta_minor: 0,
        customer_deposit_delta_minor: 0,
        inventory_delta_milliunits: 0,
        server_integrity_hash: null,
        chain_status: 'partial_chain_anchor',
        shop_name: 'Main shop',
      },
    ];
    mocks.database.prepare.mockReturnValue(mocks.statement);
    mocks.statement.bind.mockReturnThis();
    mocks.statement.all
      .mockResolvedValueOnce({ results: records })
      .mockResolvedValueOnce({ results: [records[1]] });
    mocks.statement.first.mockResolvedValueOnce({
      occurred_at_utc: records[0].occurred_at_utc,
    });

    const response = await supertest(app)
      .get('/admin/operational-ledger?collection=financial_evidence&limit=1');

    expect(response.status).toBe(200);
    expect(response.body.records).toHaveLength(1);
    expect(response.body.records[0]).toMatchObject({
      tenantId: 'shop-1',
      shopName: 'Main shop',
      fields: expect.arrayContaining([
        { label: 'Event', value: 'sale' },
        { label: 'Revenue', value: 12300, format: 'kes_minor' },
        { label: 'Server integrity hash', value: 'Present' },
      ]),
    });
    expect(response.body.nextCursor).toBe('evidence-1');
    expect(JSON.stringify(response.body)).not.toContain('private-customer@example.com');
    expect(JSON.stringify(response.body)).not.toContain('Private Staff');
    expect(JSON.stringify(response.body)).not.toContain('private customer note');
    expect(mocks.database.prepare.mock.calls[0][0]).toContain('FROM financial_evidence_events');
    const nextPage = await supertest(app)
      .get('/admin/operational-ledger?collection=financial_evidence&limit=1&cursor=evidence-1');
    expect(nextPage.status).toBe(200);
    expect(nextPage.body.records.map((record: { id: string }) => record.id)).toEqual(['evidence-2']);
    expect(nextPage.body.nextCursor).toBeNull();
    expect(mocks.statement.first).toHaveBeenCalledWith();
    expect(mocks.database.prepare.mock.calls[2][0]).toContain('e.occurred_at_utc < ?');
    expect(mocks.prisma.syncRecord.findMany).not.toHaveBeenCalled();
  });

  it('exposes supplier payable balances without supplier identifiers or invoice references', async () => {
    mocks.database.prepare.mockReturnValue(mocks.statement);
    mocks.statement.bind.mockReturnThis();
    mocks.statement.all.mockResolvedValueOnce({
      results: [{
        id: 'payable-1',
        tenant_id: 'shop-1',
        amount_minor: 12000,
        paid_minor: 3000,
        due_date: '2026-12-10',
        created_at: '2026-11-28T12:00:00.000Z',
        shop_name: 'Main shop',
        supplier_name: 'Private supplier',
        invoice_ref: 'private-invoice',
      }],
    });

    const response = await supertest(app)
      .get('/admin/operational-ledger?collection=supplier-payables&tenantId=shop-1');

    expect(response.status).toBe(200);
    expect(response.body.records[0]).toMatchObject({
      tenantId: 'shop-1',
      shopName: 'Main shop',
      status: 'partially_paid',
      fields: expect.arrayContaining([
        { label: 'Invoice amount', value: 12000, format: 'kes_minor' },
        { label: 'Paid', value: 3000, format: 'kes_minor' },
        { label: 'Outstanding', value: 9000, format: 'kes_minor' },
      ]),
    });
    expect(JSON.stringify(response.body)).not.toContain('Private supplier');
    expect(JSON.stringify(response.body)).not.toContain('private-invoice');
    expect(mocks.database.prepare.mock.calls[0][0]).toContain('FROM supplier_payables');
    expect(mocks.database.prepare.mock.calls[0][0]).toContain('p.tenant_id = ?');
  });

  it('exposes supplier payment amount and method without staff or reference details', async () => {
    mocks.database.prepare.mockReturnValue(mocks.statement);
    mocks.statement.bind.mockReturnThis();
    mocks.statement.all.mockResolvedValueOnce({
      results: [{
        id: 'payment-1',
        tenant_id: 'shop-1',
        amount_minor: 3000,
        payment_method: 'cash',
        created_at: '2026-11-28T12:00:00.000Z',
        payable_uuid: '20000000-0000-4000-8000-000000000001',
        shop_name: 'Main shop',
        staff_name: 'Private staff',
        reference: 'private-reference',
      }],
    });

    const response = await supertest(app)
      .get('/admin/operational-ledger?collection=supplier-payments');

    expect(response.status).toBe(200);
    expect(response.body.records[0].fields).toEqual([
      { label: 'Payment amount', value: 3000, format: 'kes_minor' },
      { label: 'Payment method', value: 'cash' },
      { label: 'Payable ID', value: '20000000-0000-4000-8000-000000000001' },
    ]);
    expect(JSON.stringify(response.body)).not.toContain('Private staff');
    expect(JSON.stringify(response.body)).not.toContain('private-reference');
    expect(mocks.database.prepare.mock.calls[0][0]).toContain('FROM supplier_payments');
    expect(mocks.database.prepare.mock.calls[0][0]).toContain('INNER JOIN supplier_payables');
  });

  it('exposes credit ledger amounts without customer or staff identity', async () => {
    mocks.prisma.creditLedger.findMany.mockResolvedValueOnce([
      {
        id: 'credit-1',
        tenantId: 'shop-1',
        entryType: 'payment',
        amountMinor: 2400,
        paymentMethod: 'cash',
        customerId: 'private-customer-id',
        reference: 'private-reference',
        staffName: 'Private Staff',
        note: 'private note',
        createdAt: new Date('2026-11-28T12:00:00.000Z'),
        tenant: { shopName: 'Main shop' },
      },
      {
        id: 'credit-2',
        tenantId: 'shop-1',
        entryType: 'charge',
        amountMinor: 10000,
        paymentMethod: null,
        createdAt: new Date('2026-11-27T12:00:00.000Z'),
        tenant: { shopName: 'Main shop' },
      },
    ]);

    const response = await supertest(app)
      .get('/admin/operational-ledger?collection=credit-ledger&limit=1');

    expect(response.status).toBe(200);
    expect(response.body.records).toHaveLength(1);
    expect(response.body.records[0].fields).toEqual([
      { label: 'Entry type', value: 'payment' },
      { label: 'Amount', value: 2400, format: 'kes_minor' },
      { label: 'Payment method', value: 'cash' },
    ]);
    expect(response.body.nextCursor).toBe('credit-1');
    expect(JSON.stringify(response.body)).not.toContain('private-customer-id');
    expect(JSON.stringify(response.body)).not.toContain('private-reference');
    expect(JSON.stringify(response.body)).not.toContain('Private Staff');
    expect(JSON.stringify(response.body)).not.toContain('private note');
    expect(mocks.prisma.creditLedger.findMany).toHaveBeenCalledWith(expect.objectContaining({
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 2,
    }));
  });
});
