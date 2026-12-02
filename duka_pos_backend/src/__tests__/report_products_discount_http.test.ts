import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    $queryRaw: vi.fn(),
    product: { findMany: vi.fn() },
  },
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks.prisma }));
vi.mock('../middleware/auth', () => ({
  requireRole: () => (req: any, _res: any, next: () => void) => {
    req.user = { id: 'manager-1', tenantId: 'tenant-1', role: 'manager', name: 'Manager' };
    next();
  },
}));

describe('discounted product sales report', () => {
  let app: express.Express;

  beforeAll(async () => {
    const { default: reportRoutes } = await import('../routes/report');
    app = express();
    app.use('/reports', reportRoutes);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    mocks.prisma.$queryRaw.mockResolvedValue([]);
  });

  it('uses the discounted tax snapshots for product revenue and coverage', async () => {
    mocks.prisma.$queryRaw
      .mockResolvedValueOnce([{
        product_id: 'product-1',
        product_name: 'Discounted item',
        units: 1,
        net_sales: 185,
        covered_sales: 185,
        gross_profit: 50,
        transactions: 1,
      }])
      .mockResolvedValueOnce([{
        total_revenue: 185,
        covered_revenue: 185,
      }]);
    mocks.prisma.product.findMany.mockResolvedValue([]);

    const response = await supertest(app).get(
      '/reports/products?from=2026-10-01T00:00:00.000Z&to=2026-10-02T00:00:00.000Z',
    );

    expect(response.status).toBe(200);
    expect(response.body.products[0].net_sales).toBe(18500);
    expect(response.body.costCoverage).toMatchObject({
      totalRevenueMinor: 18500,
      coveredRevenueMinor: 18500,
    });
    const productQuery = mocks.prisma.$queryRaw.mock.calls[0][0] as {
      sql: string;
    };
    expect(productQuery.sql).toMatch(
      /si\.taxable_amount IS NOT NULL AND si\.vat_amount IS NOT NULL/,
    );
    expect(productQuery.sql).toMatch(
      /si\.taxable_amount\s*\+\s*si\.vat_amount/,
    );
  });
});
