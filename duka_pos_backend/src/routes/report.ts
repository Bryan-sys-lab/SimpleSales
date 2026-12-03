import { Router, Request } from 'express';
import { prisma } from '../lib/prisma';
import { Prisma } from '../generated/prisma/client';
import { asyncHandler } from '../lib/http';
import { requireRole } from '../middleware/auth';
import { isReportRangeAllowed } from '../lib/report_range';
import {
  buildCanonicalMetricCoverage,
  calculateCanonicalFinancialStatement,
  DATA_DICTIONARY_VERSION,
} from '../lib/canonical_metrics';

const router = Router();

// Reports are read by a small till over a mobile connection, so the row count
// is capped. A busy tenant's ledger outgrows a single JSON body long before it
// outgrows the database, and hydrating the whole 30-day window into Node on
// every request is what made this endpoint unbounded.
const MAX_REPORT_ROWS = 1000;
const MAX_PAGE_SIZE = 500;
const toMinor = (value: unknown): number => {
  const major = Number(value ?? 0);
  return Number.isFinite(major) ? Math.round(major * 100) : 0;
};
const toIntegerMinor = (value: unknown): number => {
  const minor = Number(value ?? 0);
  return Number.isFinite(minor) ? Math.round(minor) : 0;
};

const netProductSales = Prisma.sql`
  CASE
    WHEN si.taxable_amount IS NOT NULL AND si.vat_amount IS NOT NULL
      THEN si.taxable_amount + si.vat_amount
    ELSE si.qty * si.unit_price
  END
`;

router.get(
  '/sales',
  requireRole('admin', 'manager', 'cashier'),
  asyncHandler(async (req: Request, res) => {
    const from = typeof req.query.from === 'string' ? new Date(req.query.from) : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
    const to = typeof req.query.to === 'string' ? new Date(req.query.to) : new Date();
    // The app's local aggregates and product report use a half-open window
    // [from, to). Keep the sales report identical so an exact boundary sale is
    // never counted twice when adjacent report windows are combined.
    if (!isReportRangeAllowed(from, to)) return res.status(400).json({ error: 'Report range must be between 1 and 366 days' });

    const limit = Math.min(Math.max(Number(req.query.limit) || MAX_PAGE_SIZE, 1), MAX_PAGE_SIZE);
    const offset = Math.max(Number(req.query.offset) || 0, 0);

    const where = {
      tenantId: req.user!.tenantId,
      ...(req.user!.role === 'cashier' ? { staffId: req.user!.id } : {}),
      createdAt: { gte: from, lt: to },
    };

    // Totals are computed in SQL rather than by reducing every hydrated sale in
    // Node, so the cost of the report is the same however long the ledger gets.
    const [
      legacyGrouped,
      tenderGrouped,
      paymentVerification,
      count,
      total,
      profit,
      vatSummary,
      operational,
      daily,
      discountSummary,
      returnSummary,
      dailyReturns,
      collectionQuality,
    ] = await Promise.all([
      prisma.$queryRaw<Array<{ method: string; transactions: unknown; amount_minor: unknown }>>(Prisma.sql`
      SELECT s.payment_method AS method,
             COUNT(*) AS transactions,
             COALESCE(SUM(s.amount_tendered_minor - s.change_given_minor), 0) AS amount_minor
        FROM sales s
       WHERE s.tenant_id = ${req.user!.tenantId}
         AND s.created_at >= ${from}
         AND s.created_at < ${to}
         AND s.payment_verified = 1
         AND lower(s.payment_method) <> 'credit'
         AND s.amount_tendered_minor IS NOT NULL
         AND s.change_given_minor IS NOT NULL
         AND NOT EXISTS (
           SELECT 1 FROM sale_payments p
            WHERE p.sale_id = s.id AND p.tenant_id = s.tenant_id
         )
         ${req.user!.role === 'cashier' ? Prisma.sql`AND s.staff_id = ${req.user!.id}` : Prisma.empty}
       GROUP BY s.payment_method
    `),
      prisma.salePayment.groupBy({
        by: ['method'],
        where: {
          tenantId: req.user!.tenantId,
          status: 'confirmed',
          sale: {
            tenantId: req.user!.tenantId,
            ...(req.user!.role === 'cashier' ? { staffId: req.user!.id } : {}),
            createdAt: { gte: from, lt: to },
          },
        },
        _count: { _all: true },
        _sum: { amount: true },
      }),
      prisma.sale.groupBy({
        by: ['paymentVerified'],
        where,
        _count: { _all: true },
      }),
      prisma.sale.count({ where }),
      prisma.sale.aggregate({ where, _sum: { total: true } }),
      prisma.sale.aggregate({ where, _sum: { profit: true } }),
      prisma.$queryRaw<Array<{ vat_total: unknown; taxable_total: unknown }>>(Prisma.sql`
      SELECT COALESCE(SUM(si.vat_amount), 0) AS vat_total,
             COALESCE(SUM(COALESCE(si.taxable_amount, si.qty * si.unit_price)), 0) AS taxable_total
        FROM sale_items si
        JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
       WHERE si.tenant_id = ${req.user!.tenantId}
         AND s.created_at >= ${from}
         AND s.created_at < ${to}
         ${req.user!.role === 'cashier' ? Prisma.sql`AND s.staff_id = ${req.user!.id}` : Prisma.empty}
    `),
      prisma.syncRecord.findMany({
        where: {
          tenantId: req.user!.tenantId,
          kind: { in: ['expenses'] },
          createdAt: { gte: from, lt: to },
        },
        select: { payload: true },
        take: 5000,
      }),
      prisma.$queryRaw<
        Array<{
          day: string;
          sales: unknown;
          profit: unknown;
          transactions: number;
        }>
      >(Prisma.sql`
      SELECT
        strftime('%Y-%m-%d', s.created_at) AS day,
        COALESCE(SUM(s.total), 0) AS sales,
        COALESCE(SUM(s.profit), 0) AS profit,
        COUNT(*) AS transactions
      FROM sales s
      WHERE s.tenant_id = ${req.user!.tenantId}
        AND s.created_at >= ${from}
        AND s.created_at < ${to}
        ${req.user!.role === 'cashier' ? Prisma.sql`AND s.staff_id = ${req.user!.id}` : Prisma.empty}
      GROUP BY strftime('%Y-%m-%d', s.created_at)
      ORDER BY day ASC
    `),
      prisma.$queryRaw<
        Array<{
          total_sales: unknown;
          known_sales: unknown;
          discount_minor: unknown;
        }>
      >(Prisma.sql`
      SELECT COUNT(*) AS total_sales,
             COUNT(discount_minor) AS known_sales,
             COALESCE(SUM(discount_minor), 0) AS discount_minor
        FROM sales
       WHERE tenant_id = ${req.user!.tenantId}
         AND created_at >= ${from}
         AND created_at < ${to}
         ${req.user!.role === 'cashier' ? Prisma.sql`AND staff_id = ${req.user!.id}` : Prisma.empty}
    `),
      prisma.$queryRaw<
        Array<{
          total_returns: unknown;
          known_returns: unknown;
          refund_minor: unknown;
        }>
      >(Prisma.sql`
      SELECT COUNT(*) AS total_returns,
             COUNT(CASE WHEN json_type(r.payload, '$.total') IN ('integer', 'real') THEN 1 END) AS known_returns,
             COALESCE(SUM(CASE
               WHEN json_type(r.payload, '$.total') IN ('integer', 'real')
                 THEN CAST(json_extract(r.payload, '$.total') AS INTEGER)
               ELSE 0
             END), 0) AS refund_minor
        FROM sync_records r
        ${
          req.user!.role === 'cashier'
            ? Prisma.sql`
          JOIN sales s
            ON s.tenant_id = r.tenant_id
           AND s.device_id = r.device_id
           AND s.local_id = CAST(json_extract(r.payload, '$.originalSaleLocalId') AS INTEGER)
           AND s.staff_id = ${req.user!.id}
        `
            : Prisma.empty
        }
       WHERE r.tenant_id = ${req.user!.tenantId}
         AND r.kind = 'returns'
         AND r.created_at >= ${from}
         AND r.created_at < ${to}
    `),
      prisma.$queryRaw<
        Array<{
          day: string;
          total_returns: unknown;
          known_returns: unknown;
          refund_minor: unknown;
        }>
      >(Prisma.sql`
      SELECT strftime('%Y-%m-%d', r.created_at) AS day,
             COUNT(*) AS total_returns,
             COUNT(CASE WHEN json_type(r.payload, '$.total') IN ('integer', 'real') THEN 1 END) AS known_returns,
             COALESCE(SUM(CASE
               WHEN json_type(r.payload, '$.total') IN ('integer', 'real')
                 THEN CAST(json_extract(r.payload, '$.total') AS INTEGER)
               ELSE 0
             END), 0) AS refund_minor
        FROM sync_records r
        ${
          req.user!.role === 'cashier'
            ? Prisma.sql`
          JOIN sales s
            ON s.tenant_id = r.tenant_id
           AND s.device_id = r.device_id
           AND s.local_id = CAST(json_extract(r.payload, '$.originalSaleLocalId') AS INTEGER)
           AND s.staff_id = ${req.user!.id}
        `
            : Prisma.empty
        }
       WHERE r.tenant_id = ${req.user!.tenantId}
         AND r.kind = 'returns'
         AND r.created_at >= ${from}
         AND r.created_at < ${to}
       GROUP BY strftime('%Y-%m-%d', r.created_at)
       ORDER BY day ASC
    `),
      prisma.$queryRaw<
        Array<{
          legacy_collections_unknown: unknown;
          unconfirmed_tenders: unknown;
        }>
      >(Prisma.sql`
      SELECT
        (
          SELECT COUNT(*)
            FROM sales s
           WHERE s.tenant_id = ${req.user!.tenantId}
             AND s.created_at >= ${from}
             AND s.created_at < ${to}
             AND s.payment_verified = 1
             AND lower(s.payment_method) <> 'credit'
             AND (s.amount_tendered_minor IS NULL OR s.change_given_minor IS NULL)
             AND NOT EXISTS (
               SELECT 1 FROM sale_payments p
                WHERE p.sale_id = s.id AND p.tenant_id = s.tenant_id
             )
             ${req.user!.role === 'cashier' ? Prisma.sql`AND s.staff_id = ${req.user!.id}` : Prisma.empty}
        ) AS legacy_collections_unknown,
        (
          SELECT COUNT(*)
            FROM sale_payments p
            JOIN sales s ON s.id = p.sale_id AND s.tenant_id = p.tenant_id
           WHERE s.tenant_id = ${req.user!.tenantId}
             AND s.created_at >= ${from}
             AND s.created_at < ${to}
             AND p.status <> 'confirmed'
             ${req.user!.role === 'cashier' ? Prisma.sql`AND s.staff_id = ${req.user!.id}` : Prisma.empty}
        ) AS unconfirmed_tenders
    `),
    ]);

    const financialEvidenceRows =
      req.user!.role === 'cashier'
        ? []
        : await prisma.$queryRaw<
            Array<{
              event_count: unknown;
              hash_verified_count: unknown;
              chain_verified_count: unknown;
              revenue_minor: unknown;
              cash_in_minor: unknown;
              cash_out_minor: unknown;
              cogs_minor: unknown;
              operating_expense_minor: unknown;
              tax_collected_minor: unknown;
              receivable_delta_minor: unknown;
              payable_delta_minor: unknown;
              customer_deposit_delta_minor: unknown;
              inventory_delta_milliunits: unknown;
            }>
          >(Prisma.sql`
    SELECT COUNT(*) AS event_count,
           COUNT(CASE WHEN chain_status LIKE 'sanitized_v1_%' THEN 1 END) AS hash_verified_count,
           COUNT(CASE WHEN chain_status IN (
             'sanitized_v1_verified', 'sanitized_v1_root_verified'
           ) THEN 1 END) AS chain_verified_count,
           COALESCE(SUM(revenue_minor), 0) AS revenue_minor,
           COALESCE(SUM(cash_in_minor), 0) AS cash_in_minor,
           COALESCE(SUM(cash_out_minor), 0) AS cash_out_minor,
           COALESCE(SUM(cogs_minor), 0) AS cogs_minor,
           COALESCE(SUM(operating_expense_minor), 0) AS operating_expense_minor,
           COALESCE(SUM(tax_collected_minor), 0) AS tax_collected_minor,
           COALESCE(SUM(receivable_delta_minor), 0) AS receivable_delta_minor,
           COALESCE(SUM(payable_delta_minor), 0) AS payable_delta_minor,
           COALESCE(SUM(customer_deposit_delta_minor), 0) AS customer_deposit_delta_minor,
           COALESCE(SUM(inventory_delta_milliunits), 0) AS inventory_delta_milliunits
      FROM financial_evidence_events
     WHERE tenant_id = ${req.user!.tenantId}
       AND occurred_at_utc >= ${from.toISOString()}
       AND occurred_at_utc < ${to.toISOString()}
  `);
    const financialEvidence = financialEvidenceRows?.[0];
    const financialEvidenceCount = Number(financialEvidence?.event_count ?? 0);
    const hashVerifiedEvidenceCount = Number(financialEvidence?.hash_verified_count ?? 0);
    const chainVerifiedEvidenceCount = Number(financialEvidence?.chain_verified_count ?? 0);
    const canonicalFinancialStatement = calculateCanonicalFinancialStatement({
      revenueMinor: toIntegerMinor(financialEvidence?.revenue_minor),
      cashInMinor: toIntegerMinor(financialEvidence?.cash_in_minor),
      cashOutMinor: toIntegerMinor(financialEvidence?.cash_out_minor),
      cogsMinor: toIntegerMinor(financialEvidence?.cogs_minor),
      operatingExpenseMinor: toIntegerMinor(financialEvidence?.operating_expense_minor),
      taxCollectedMinor: toIntegerMinor(financialEvidence?.tax_collected_minor),
      receivableDeltaMinor: toIntegerMinor(financialEvidence?.receivable_delta_minor),
      payableDeltaMinor: toIntegerMinor(financialEvidence?.payable_delta_minor),
      customerDepositDeltaMinor: toIntegerMinor(financialEvidence?.customer_deposit_delta_minor),
      inventoryDeltaMilliunits: toIntegerMinor(financialEvidence?.inventory_delta_milliunits),
    });

    // Expenses are uploaded as opaque, idempotent operational records because
    // the till remains the detailed source of truth. Read only posted expenses
    // in this bounded window; never let a draft or voided payout change net
    // profit in an online report.
    const expensesMinor = operational.reduce((sum, row) => {
      const payload = row.payload as Record<string, unknown>;
      if (payload.status !== 'posted') return sum;
      const amount = Number(payload.amountMinor ?? 0);
      return sum + (Number.isFinite(amount) ? Math.round(amount) : 0);
    }, 0);
    const totalSalesMinor = toMinor(total._sum.total);
    const discountRow = discountSummary[0];
    const discountTotalSales = Number(discountRow?.total_sales ?? 0);
    const discountKnownSales = Number(discountRow?.known_sales ?? 0);
    const discountKnownMinor = toIntegerMinor(discountRow?.discount_minor);
    const returnRow = returnSummary[0];
    const totalReturns = Number(returnRow?.total_returns ?? 0);
    const knownReturns = Number(returnRow?.known_returns ?? 0);
    const refundKnownMinor = toIntegerMinor(returnRow?.refund_minor);
    const refundsComplete = totalReturns === knownReturns;
    const collectionQualityRow = collectionQuality[0];
    const paymentVerificationCounts = {
      verified: 0,
      unverified: 0,
      unknown: 0,
    };
    for (const row of paymentVerification) {
      if (row.paymentVerified === true) paymentVerificationCounts.verified += row._count._all;
      else if (row.paymentVerified === false) paymentVerificationCounts.unverified += row._count._all;
      else paymentVerificationCounts.unknown += row._count._all;
    }
    const dailySalesAfterSyncedReturns = new Map<string, number | null>();
    for (const row of daily) {
      dailySalesAfterSyncedReturns.set(row.day, toMinor(row.sales));
    }
    for (const row of dailyReturns) {
      const total = Number(row.total_returns ?? 0);
      const known = Number(row.known_returns ?? 0);
      dailySalesAfterSyncedReturns.set(row.day, total === known ? (dailySalesAfterSyncedReturns.get(row.day) ?? 0) - toIntegerMinor(row.refund_minor) : null);
    }

    const byPaymentMethod: Record<string, number> = {};
    const paymentMix: Array<{
      method: string;
      sales: number;
      transactions: number;
    }> = [];
    for (const row of legacyGrouped) {
      const method = row.method || 'cash';
      const amount = toIntegerMinor(row.amount_minor);
      byPaymentMethod[method] = (byPaymentMethod[method] ?? 0) + amount;
      paymentMix.push({
        method,
        sales: amount,
        transactions: Number(row.transactions ?? 0),
      });
    }
    for (const row of tenderGrouped) {
      const method = row.method || 'cash';
      const amount = toMinor(row._sum.amount);
      byPaymentMethod[method] = (byPaymentMethod[method] ?? 0) + amount;
      paymentMix.push({
        method,
        sales: amount,
        transactions: row._count._all,
      });
    }
    // A tenant may have both legacy sale-level rows and newer tender rows for
    // the same method. Present one stable legend entry per method.
    const mergedPaymentMix = new Map<string, { method: string; sales: number; transactions: number }>();
    for (const row of paymentMix) {
      const current = mergedPaymentMix.get(row.method);
      if (current) {
        current.sales += row.sales;
        current.transactions += row.transactions;
      } else {
        mergedPaymentMix.set(row.method, { ...row });
      }
    }
    paymentMix.splice(0, paymentMix.length, ...mergedPaymentMix.values());

    const sales = await prisma.sale.findMany({
      where,
      select: {
        id: true,
        total: true,
        profit: true,
        discountMinor: true,
        paymentVerified: true,
        amountTenderedMinor: true,
        changeGivenMinor: true,
        paymentMethod: true,
        staffName: true,
        createdAt: true,
      },
      orderBy: { createdAt: 'asc' },
      take: limit,
      skip: offset,
    });

    res.json({
      from: from.toISOString(),
      to: to.toISOString(),
      canonicalFinancialStatement:
        req.user!.role === 'cashier'
          ? null
          : {
              ...canonicalFinancialStatement,
              qualityState: financialEvidenceCount === 0 ? 'unknown' : 'unverified',
              hashQualityState: financialEvidenceCount > 0 && hashVerifiedEvidenceCount === financialEvidenceCount ? 'valid' : 'unverified',
              evidenceCoverage: {
                eventCount: financialEvidenceCount,
                hashVerifiedEvents: hashVerifiedEvidenceCount,
                chainVerifiedEvents: chainVerifiedEvidenceCount,
                periodSyncCoverage: 'not_verifiable_from_backend',
              },
            },
      canonicalMetricCoverage:
        req.user!.role === 'cashier'
          ? null
          : {
              dictionaryVersion: DATA_DICTIONARY_VERSION,
              metrics: buildCanonicalMetricCoverage(
                canonicalFinancialStatement.metrics,
                financialEvidenceCount === 0 ? 'unknown' : 'unverified',
              ),
            },
      totals: {
        count,
        total: totalSalesMinor,
        discountMinor: discountKnownSales === discountTotalSales ? discountKnownMinor : null,
        discountCoverage: {
          knownSales: discountKnownSales,
          totalSales: discountTotalSales,
          snapshotsComplete: discountKnownSales === discountTotalSales,
          syncCoverage: 'not_verifiable_from_backend',
        },
        refundOfSyncedRecordsMinor: refundsComplete ? refundKnownMinor : null,
        syncedReturnCoverage: {
          knownReturns,
          totalReturns,
          amountsComplete: refundsComplete,
          syncCoverage: 'not_verifiable_from_backend',
        },
        salesAfterSyncedReturnsMinor: refundsComplete ? totalSalesMinor - refundKnownMinor : null,
        netSalesIncludesVat: true,
        profit: toMinor(profit._sum.profit),
        expensesMinor,
        vatMinor: toMinor(vatSummary[0]?.vat_total),
        taxableMinor: toMinor(vatSummary[0]?.taxable_total),
        byPaymentMethod,
        paymentMix,
        paymentVerification: paymentVerificationCounts,
        paymentCollectionQuality: {
          legacyCollectionsUnknown: Number(collectionQualityRow?.legacy_collections_unknown ?? 0),
          unconfirmedTenders: Number(collectionQualityRow?.unconfirmed_tenders ?? 0),
          syncCoverage: 'not_verifiable_from_backend',
        },
      },
      daily: daily.map((row) => ({
        day: row.day,
        sales: toMinor(row.sales),
        profit: toMinor(row.profit),
        transactions: Number(row.transactions ?? 0),
      })),
      dailySalesAfterSyncedReturns: [...dailySalesAfterSyncedReturns.entries()]
        .sort(([left], [right]) => left.localeCompare(right))
        .map(([day, netSalesMinor]) => ({ day, netSalesMinor })),
      pagination: {
        limit,
        offset,
        returned: sales.length,
        hasMore: offset + sales.length < Math.min(count, MAX_REPORT_ROWS),
        // Callers that need to page past the cap must narrow the date range
        // rather than pull an unbounded history into one response.
        truncated: count > MAX_REPORT_ROWS,
      },
      sales: sales.map((sale) => ({
        ...sale,
        total: toMinor(sale.total),
        profit: toMinor(sale.profit),
        discountMinor: sale.discountMinor,
        amountTenderedMinor: sale.amountTenderedMinor,
        changeGivenMinor: sale.changeGivenMinor,
      })),
    });
  }),
);

router.get(
  '/sales/:saleId',
  requireRole('admin', 'manager', 'cashier'),
  asyncHandler(async (req: Request, res) => {
    const saleId = Array.isArray(req.params.saleId) ? req.params.saleId[0] : req.params.saleId;
    const sale = await prisma.sale.findFirst({
      where: {
        id: saleId,
        tenantId: req.user!.tenantId,
        ...(req.user!.role === 'cashier' ? { staffId: req.user!.id } : {}),
      },
      include: {
        items: {
          select: {
            productName: true,
            qty: true,
            unitPrice: true,
            listUnitPriceMinor: true,
            discountMinor: true,
            unitCost: true,
            vatAmount: true,
            taxableAmount: true,
            portion: true,
            portionMl: true,
          },
        },
        salePayments: {
          select: {
            method: true,
            amount: true,
            tendered: true,
            change: true,
            reference: true,
            status: true,
          },
        },
      },
    });
    if (!sale) return res.status(404).json({ error: 'Sale not found' });
    return res.json({
      id: sale.id,
      createdAt: sale.createdAt.toISOString(),
      staffName: sale.staffName,
      paymentMethod: sale.paymentMethod,
      paymentReference: sale.paymentReference,
      total: toMinor(sale.total),
      profit: toMinor(sale.profit),
      discountMinor: sale.discountMinor,
      paymentVerified: sale.paymentVerified,
      amountTenderedMinor: sale.amountTenderedMinor,
      changeGivenMinor: sale.changeGivenMinor,
      poolAllocations: JSON.parse(sale.poolAllocationsJson),
      buyerName: sale.buyerName,
      buyerTin: sale.buyerTin,
      items: sale.items.map((item) => ({
        productName: item.productName,
        qty: Number(item.qty),
        unitPrice: toMinor(item.unitPrice),
        listUnitPriceMinor: item.listUnitPriceMinor,
        discountMinor: item.discountMinor,
        unitCost: toMinor(item.unitCost),
        vatMinor: toMinor(item.vatAmount),
        taxableMinor: toMinor(item.taxableAmount),
        portion: item.portion,
        portionMl: item.portionMl,
      })),
      tenders: sale.salePayments.map((tender) => ({
        method: tender.method,
        amount: toMinor(tender.amount),
        tendered: tender.tendered == null ? null : toMinor(tender.tendered),
        change: tender.change == null ? null : toMinor(tender.change),
        reference: tender.reference,
        status: tender.status,
      })),
    });
  }),
);

// Product analytics uses the same tenant/date scope as the sales report. The
// aggregation stays in D1 so an online manager can drill into a large
// catalogue without downloading every sale item to the phone.
router.get(
  '/products',
  requireRole('admin', 'manager'),
  asyncHandler(async (req: Request, res) => {
    const from = typeof req.query.from === 'string' ? new Date(req.query.from) : new Date(Date.now() - 30 * 24 * 60 * 60 * 1000);
    const to = typeof req.query.to === 'string' ? new Date(req.query.to) : new Date();
    if (!isReportRangeAllowed(from, to)) {
      return res.status(400).json({ error: 'Report range must be between 1 and 366 days' });
    }

    const tenantId = req.user!.tenantId;
    const productId = typeof req.query.productId === 'string' ? req.query.productId : null;
    const filters = [
      Prisma.sql`si.tenant_id = ${tenantId}`,
      Prisma.sql`s.tenant_id = ${tenantId}`,
      Prisma.sql`s.created_at >= ${from}`,
      Prisma.sql`s.created_at < ${to}`,
      ...(productId ? [Prisma.sql`si.product_id = ${productId}`] : []),
    ];
    const where = Prisma.join(filters, ' AND ');

    const [products, missingCostProducts, coverage] = await Promise.all([
      prisma.$queryRaw<
        Array<{
          product_id: string | null;
          product_name: string;
          units: number;
          net_sales: number | string;
          covered_sales: number | string;
          gross_profit: number | string;
          transactions: number;
        }>
      >(Prisma.sql`
    SELECT si.product_id,
           si.product_name,
           SUM(si.qty) AS units,
           COALESCE(SUM(${netProductSales}), 0) AS net_sales,
           COALESCE(SUM(CASE WHEN COALESCE(p.cost_price, 0) > 0
                             THEN ${netProductSales} ELSE 0 END), 0) AS covered_sales,
           COALESCE(SUM(COALESCE(si.taxable_amount, si.qty * si.unit_price) -
                        si.qty * si.unit_cost), 0) AS gross_profit,
           COUNT(DISTINCT si.sale_id) AS transactions
      FROM sale_items si
      JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
      LEFT JOIN products p ON p.id = si.product_id AND p.tenant_id = si.tenant_id
     WHERE ${where}
     GROUP BY si.product_id, si.product_name
     ORDER BY SUM(${netProductSales}) DESC
     LIMIT 500
  `),
      prisma.product.findMany({
        where: { tenantId, active: true, costPrice: { lte: 0 } },
        select: { name: true },
        orderBy: { name: 'asc' },
        take: 500,
      }),
      // Coverage is a report total, not a top-products display metric. Keep it
      // independent of the 500-row response cap or a large catalogue will make
      // the owner's revenue and margin coverage silently too small.
      prisma.$queryRaw<
        Array<{
          total_revenue: number | string;
          covered_revenue: number | string;
        }>
      >(
        Prisma.sql`
        SELECT COALESCE(SUM(${netProductSales}), 0) AS total_revenue,
               COALESCE(SUM(CASE WHEN COALESCE(p.cost_price, 0) > 0
                                 THEN ${netProductSales} ELSE 0 END), 0)
                 AS covered_revenue
          FROM sale_items si
          JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
          LEFT JOIN products p ON p.id = si.product_id AND p.tenant_id = si.tenant_id
         WHERE ${where}
      `,
      ),
    ]);

    const productRows = products.map((row) => ({
      ...row,
      net_sales: toMinor(row.net_sales),
      covered_sales: toMinor(row.covered_sales),
      gross_profit: toMinor(row.gross_profit),
    }));
    if (!productId)
      return res.json({
        from: from.toISOString(),
        to: to.toISOString(),
        products: productRows,
        costCoverage: {
          coveredRevenueMinor: toMinor(coverage[0]?.covered_revenue),
          totalRevenueMinor: toMinor(coverage[0]?.total_revenue),
          missingCostProductNames: missingCostProducts.map((row) => row.name),
        },
      });

    const [staff, payments, hourly, daily, records, companions, stockMovements] = await Promise.all([
      prisma.$queryRaw<
        Array<{
          staff_name: string;
          transactions: number;
          net_sales: number | string;
        }>
      >(Prisma.sql`
      SELECT s.staff_name, COUNT(DISTINCT s.id) AS transactions,
             COALESCE(SUM(${netProductSales}), 0) AS net_sales
        FROM sale_items si JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
       WHERE ${where}
       GROUP BY s.staff_name ORDER BY SUM(${netProductSales}) DESC
    `),
      // A product can be paid by more than one tender. Allocate each tender
      // against that sale's product-line total, so the product drill-down keeps
      // the same payment mix as the checkout ledger instead of collapsing every
      // split sale to the sale-level `payment_method` summary.
      prisma.$queryRaw<
        Array<{
          payment_method: string;
          transactions: number;
          net_sales: number | string;
        }>
      >(Prisma.sql`
      WITH product_sales AS (
        SELECT s.id AS sale_id,
               s.tenant_id,
               s.total AS sale_total,
               s.payment_method,
               SUM(${netProductSales}) AS product_total
          FROM sale_items si
          JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
         WHERE ${where}
         GROUP BY s.id, s.tenant_id, s.total, s.payment_method
      )
      SELECT COALESCE(sp.method, ps.payment_method) AS payment_method,
             COUNT(DISTINCT ps.sale_id) AS transactions,
             COALESCE(SUM(
               CASE
                 WHEN sp.id IS NULL OR ps.sale_total = 0 THEN ps.product_total
                 ELSE ps.product_total * sp.amount / ps.sale_total
               END
             ), 0) AS net_sales
        FROM product_sales ps
        LEFT JOIN sale_payments sp
          ON sp.sale_id = ps.sale_id AND sp.tenant_id = ps.tenant_id
       GROUP BY COALESCE(sp.method, ps.payment_method)
       ORDER BY SUM(
         CASE
           WHEN sp.id IS NULL OR ps.sale_total = 0 THEN ps.product_total
           ELSE ps.product_total * sp.amount / ps.sale_total
         END
       ) DESC
    `),
      prisma.$queryRaw<
        Array<{
          hour: number;
          units: number;
          transactions: number;
          net_sales: number | string;
        }>
      >(Prisma.sql`
      SELECT CAST(strftime('%H', s.created_at) AS INTEGER) AS hour,
             COALESCE(SUM(si.qty), 0) AS units,
             COUNT(DISTINCT s.id) AS transactions,
             COALESCE(SUM(${netProductSales}), 0) AS net_sales
        FROM sale_items si JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
       WHERE ${where}
       GROUP BY strftime('%H', s.created_at)
       ORDER BY hour
    `),
      prisma.$queryRaw<
        Array<{
          day: string;
          transactions: number;
          net_sales: number | string;
          gross_profit: number | string;
        }>
      >(Prisma.sql`
      SELECT strftime('%Y-%m-%d', s.created_at) AS day,
             COUNT(DISTINCT s.id) AS transactions,
             COALESCE(SUM(${netProductSales}), 0) AS net_sales,
             COALESCE(SUM(COALESCE(si.taxable_amount, si.qty * si.unit_price) -
                          si.qty * si.unit_cost), 0) AS gross_profit
        FROM sale_items si JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
       WHERE ${where}
       GROUP BY day
       ORDER BY day
    `),
      prisma.$queryRaw<
        Array<{
          sale_id: string;
          created_at: Date | string;
          staff_name: string;
          payment_method: string;
          sale_total: number | string;
          product_sales: number | string;
        }>
      >(Prisma.sql`
      SELECT s.id AS sale_id, s.created_at, s.staff_name, s.payment_method,
             s.total AS sale_total,
             COALESCE(SUM(${netProductSales}), 0) AS product_sales
        FROM sale_items si JOIN sales s ON s.id = si.sale_id AND s.tenant_id = si.tenant_id
       WHERE ${where}
       GROUP BY s.id, s.created_at, s.staff_name, s.payment_method, s.total
       ORDER BY s.created_at DESC, s.id DESC
       LIMIT 200
    `),
      prisma.$queryRaw<
        Array<{
          product_id: string;
          product_name: string;
          baskets: number;
          units: number;
        }>
      >(Prisma.sql`
      SELECT si2.product_id, MAX(si2.product_name) AS product_name,
             COUNT(DISTINCT s.id) AS baskets,
             COALESCE(SUM(si2.qty), 0) AS units
        FROM sale_items si1
        JOIN sales s ON s.id = si1.sale_id AND s.tenant_id = si1.tenant_id
        JOIN sale_items si2 ON si2.sale_id = si1.sale_id AND si2.tenant_id = si1.tenant_id
       WHERE si1.tenant_id = ${tenantId}
         AND s.tenant_id = ${tenantId}
         AND s.created_at >= ${from}
         AND s.created_at < ${to}
         AND si1.product_id = ${productId}
         AND si2.product_id IS NOT NULL
         AND si2.product_id <> ${productId}
       GROUP BY si2.product_id
       ORDER BY baskets DESC, units DESC
       LIMIT 5
    `),
      // Stock movements are append-only sync records rather than product
      // balances. Reading the same ledger here keeps the online drill-down
      // explainable when the owner is looking at a device that did the work
      // offline. The product id in the payload is the server product UUID.
      prisma.$queryRaw<Array<{ payload: Prisma.JsonValue }>>(Prisma.sql`
      SELECT payload
        FROM sync_records
       WHERE tenant_id = ${tenantId}
         AND kind = 'stock-movements'
         AND json_extract(payload, '$.productId') = ${productId}
         AND datetime(json_extract(payload, '$.createdAt')) >= datetime(${from})
         AND datetime(json_extract(payload, '$.createdAt')) < datetime(${to})
       ORDER BY datetime(json_extract(payload, '$.createdAt')) DESC, id DESC
       LIMIT 200
    `),
    ]);
    return res.json({
      from: from.toISOString(),
      to: to.toISOString(),
      products: productRows,
      staff: staff.map((row) => ({
        ...row,
        net_sales: toMinor(row.net_sales),
      })),
      payments: payments.map((row) => ({
        ...row,
        net_sales: toMinor(row.net_sales),
      })),
      hourly: hourly.map((row) => ({
        ...row,
        net_sales: toMinor(row.net_sales),
      })),
      daily: daily.map((row) => ({
        ...row,
        net_sales: toMinor(row.net_sales),
        gross_profit: toMinor(row.gross_profit),
      })),
      records: records.map((row) => ({
        ...row,
        created_at: new Date(row.created_at).toISOString(),
        sale_total: toMinor(row.sale_total),
        product_sales: toMinor(row.product_sales),
      })),
      companions: companions.map((row) => ({
        product_id: row.product_id,
        product_name: row.product_name,
        baskets: row.baskets,
        units: row.units,
      })),
      stockTimeline: stockMovements.map(({ payload }) => {
        const row = payload as Record<string, unknown>;
        return {
          uuid: row.uuid,
          created_at: row.createdAt,
          product_id: -1,
          variant_id: row.variantId ?? null,
          movement_type: row.movementType,
          qty_delta: row.qtyDelta,
          unit_cost_minor: row.unitCostMinor ?? null,
          reference_type: row.referenceType ?? null,
          reference_id: row.referenceId ?? null,
          batch_id: row.batchId ?? null,
          staff_id: row.staffId ?? null,
          staff_name: row.staffName ?? null,
          note: row.note ?? null,
          balance_after: row.balanceAfter,
        };
      }),
    });
  }),
);

export default router;
