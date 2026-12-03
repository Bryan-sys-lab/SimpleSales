import express from 'express';
import supertest from 'supertest';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
  prisma: {
    sale: {
      groupBy: vi.fn(),
      count: vi.fn(),
      aggregate: vi.fn(),
      findMany: vi.fn(),
      findFirst: vi.fn(),
    },
    salePayment: { groupBy: vi.fn() },
    syncRecord: { findMany: vi.fn() },
    $queryRaw: vi.fn(),
  },
}));

vi.mock('../lib/prisma', () => ({ prisma: mocks.prisma }));
vi.mock('../middleware/auth', () => ({
  requireRole: () => (req: any, _res: any, next: () => void) => {
    req.user = {
      id: 'manager-1',
      tenantId: 'tenant-1',
      role: 'manager',
      name: 'Manager',
    };
    next();
  },
}));

describe('sales report financial reconciliation', () => {
  let app: express.Express;
  let rawQueryResults: unknown[];

  beforeAll(async () => {
    const { default: reportRoutes } = await import('../routes/report');
    app = express();
    app.use('/reports', reportRoutes);
  });

  beforeEach(() => {
    vi.clearAllMocks();
    rawQueryResults = [];
    mocks.prisma.$queryRaw.mockImplementation(async () => rawQueryResults.shift());
    mocks.prisma.sale.groupBy.mockResolvedValue([
      {
        paymentVerified: false,
        _count: { _all: 1 },
      },
    ]);
    mocks.prisma.salePayment.groupBy.mockResolvedValue([]);
    mocks.prisma.sale.count.mockResolvedValue(1);
    mocks.prisma.sale.aggregate.mockResolvedValueOnce({ _sum: { total: 100 } }).mockResolvedValueOnce({ _sum: { profit: 20 } });
    mocks.prisma.syncRecord.findMany.mockResolvedValue([]);
    mocks.prisma.sale.findMany.mockResolvedValue([]);
  });

  function setRawResults(knownReturns: number, totalReturns = 1): void {
    rawQueryResults = [
      [],
      [{ vat_total: 0, taxable_total: 0 }],
      [{ day: '2026-10-24', sales: 100, profit: 20, transactions: 1 }],
      [{ total_sales: 1, known_sales: 1, discount_minor: 75 }],
      [
        {
          total_returns: totalReturns,
          known_returns: knownReturns,
          refund_minor: 30,
        },
      ],
      [
        {
          day: '2026-10-24',
          total_returns: totalReturns,
          known_returns: knownReturns,
          refund_minor: 30,
        },
      ],
      [{ legacy_collections_unknown: 1, unconfirmed_tenders: 1 }],
      [
        {
          event_count: 2,
          hash_verified_count: 0,
          chain_verified_count: 0,
          revenue_minor: 10000,
          cash_in_minor: 7500,
          cash_out_minor: 1000,
          cogs_minor: 4000,
          operating_expense_minor: 500,
          tax_collected_minor: 1300,
          receivable_delta_minor: 2500,
          payable_delta_minor: 800,
          customer_deposit_delta_minor: 0,
          inventory_delta_milliunits: -2000,
        },
      ],
    ];
  }

  it('reconciles discounts and synced returns while identifying VAT-inclusive totals', async () => {
    setRawResults(1);

    const response = await supertest(app).get('/reports/sales?from=2026-10-01T00:00:00.000Z&to=2026-11-01T00:00:00.000Z');

    expect(response.status).toBe(200);
    expect(response.body.totals).toMatchObject({
      total: 10000,
      discountMinor: 75,
      refundOfSyncedRecordsMinor: 30,
      salesAfterSyncedReturnsMinor: 9970,
      netSalesIncludesVat: true,
      discountCoverage: {
        knownSales: 1,
        totalSales: 1,
        snapshotsComplete: true,
        syncCoverage: 'not_verifiable_from_backend',
      },
      syncedReturnCoverage: {
        knownReturns: 1,
        totalReturns: 1,
        amountsComplete: true,
        syncCoverage: 'not_verifiable_from_backend',
      },
      paymentVerification: { verified: 0, unverified: 1, unknown: 0 },
      paymentCollectionQuality: {
        legacyCollectionsUnknown: 1,
        unconfirmedTenders: 1,
        syncCoverage: 'not_verifiable_from_backend',
      },
    });
    expect(response.body.dailySalesAfterSyncedReturns).toEqual([{ day: '2026-10-24', netSalesMinor: 9970 }]);
    expect(response.body.canonicalFinancialStatement).toMatchObject({
      dictionaryVersion: expect.any(String),
      totals: {
        revenueMinor: 10000,
        grossProfitMinor: 6000,
        netProfitMinor: 5500,
        netCashFlowMinor: 6500,
      },
      qualityState: 'unverified',
      hashQualityState: 'unverified',
      evidenceCoverage: {
        eventCount: 2,
        periodSyncCoverage: 'not_verifiable_from_backend',
      },
    });
    expect(response.body.canonicalMetricCoverage.metrics).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          key: 'financial_revenue_minor',
          value: 10000,
          qualityState: 'unverified',
        }),
        expect.objectContaining({
          key: 'gross_sales_minor',
          value: null,
          qualityState: 'unknown',
        }),
        expect.objectContaining({
          key: 'stockout_rate',
          value: null,
          qualityState: 'unknown',
        }),
      ]),
    );
  });

  it('keeps net sales unknown when a synced return has no amount snapshot', async () => {
    setRawResults(0);

    const response = await supertest(app).get('/reports/sales?from=2026-10-01T00:00:00.000Z&to=2026-11-01T00:00:00.000Z');

    expect(response.status).toBe(200);
    expect(response.body.totals.refundOfSyncedRecordsMinor).toBeNull();
    expect(response.body.totals.salesAfterSyncedReturnsMinor).toBeNull();
    expect(response.body.totals.syncedReturnCoverage.amountsComplete).toBe(false);
    expect(response.body.dailySalesAfterSyncedReturns).toEqual([{ day: '2026-10-24', netSalesMinor: null }]);
  });
});
