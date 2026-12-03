import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    sale: { findFirst: vi.fn() },
  },
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks.prisma }));
vi.mock('../middleware/auth', () => ({
  requireRole: () => (req: any, _res: any, next: () => void) => {
    req.user = { id: 'manager-1', tenantId: 'tenant-1', role: 'manager', name: 'Manager' };
    next();
  },
}));

describe('sale report pool allocations', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: reportRoutes } = await import('../routes/report');
    app = express();
    app.use('/reports', reportRoutes);
  });

  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('returns the saved pool recovery and profit breakdown with sale details', async () => {
    const poolAllocations = [{
      poolUuid: 'pool-1',
      amountMinor: 800,
      proceedsMinor: 1000,
      recoveryMinor: 800,
      profitMinor: 200,
      quantityMicrounits: 1_000_000,
      lineAllocations: [],
    }];
    mocks.prisma.sale.findFirst.mockResolvedValue({
      id: 'remote-sale',
      createdAt: new Date('2026-10-24T10:00:00.000Z'),
      staffName: 'Cashier',
      paymentMethod: 'cash',
      paymentReference: null,
      total: 10,
      profit: 2,
      discountMinor: 75,
      paymentVerified: false,
      amountTenderedMinor: 900,
      changeGivenMinor: 0,
      poolAllocationsJson: JSON.stringify(poolAllocations),
      buyerName: null,
      buyerTin: null,
      items: [],
      salePayments: [],
    });

    const response = await supertest(app).get('/reports/sales/remote-sale');

    expect(response.status).toBe(200);
    expect(response.body.poolAllocations).toEqual(poolAllocations);
    expect(response.body.discountMinor).toBe(75);
    expect(response.body.paymentVerified).toBe(false);
    expect(response.body.amountTenderedMinor).toBe(900);
  });
});
