import crypto from 'node:crypto';
import { Router } from 'express';
import { z } from 'zod';
import { asyncHandler, requireUser } from '../lib/http';
import { parseBody } from '../lib/validation';
import { prisma } from '../lib/prisma';
import { COMMERCIAL_POLICY } from '../lib/commercial_policy';

const router = Router();

const metricRatio = z.number().finite().min(0).max(1).nullable();
const quantity = z.number().finite().nonnegative();
const productCategoryCode = z.union([
  z.literal('unmapped'),
  z.string().regex(/^\d{8}$/),
]);
const reportableUnitCode = z.enum([
  'unknown',
  'C62',
  'GRM',
  'HUR',
  'KGM',
  'LTR',
  'MTR',
  'MTK',
  'MTQ',
  'NAR',
  'PCE',
  'PR',
  'SET',
]);

function canonicalJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(',')}]`;
  if (value !== null && typeof value === 'object') {
    const record = value as Record<string, unknown>;
    return `{${Object.keys(record).sort().map((key) => `${JSON.stringify(key)}:${canonicalJson(record[key])}`).join(',')}}`;
  }
  return JSON.stringify(value);
}

const scopeMetricsSchema = z.object({
  business_activity: z.object({
    transaction_count: z.number().int().nonnegative(),
    gross_sales_minor: z.number().int().nonnegative(),
    discount_minor: z.number().int().nonnegative(),
    refund_minor: z.number().int().nonnegative(),
    net_sales_ex_tax_minor: z.number().int(),
    tax_collected_minor: z.number().int(),
  }).strict(),
  product_demand: z.object({
    groups: z.array(z.object({
      category_code: productCategoryCode,
      unit_code: reportableUnitCode,
      sold_quantity: quantity,
      returned_quantity: quantity,
      transaction_count: z.number().int().nonnegative(),
      return_count: z.number().int().nonnegative(),
    }).strict()).max(500),
    category_mapping_coverage: metricRatio,
    unit_mapping_coverage: metricRatio,
  }).strict(),
  availability: z.object({
    eligible_product_count: z.number().int().nonnegative(),
    tracked_product_count: z.number().int().nonnegative(),
    stockout_event_count: z.number().int().nonnegative(),
    stock_tracking_coverage: metricRatio,
  }).strict(),
  procurement_patterns: z.object({
    purchase_order_count: z.number().int().nonnegative(),
    ordered_quantity: quantity,
    received_quantity: quantity,
    fill_rate: metricRatio,
    receipt_count: z.number().int().nonnegative(),
    lead_time_days: z.number().finite().nonnegative().nullable(),
    eligible_purchase_order_count: z.number().int().nonnegative(),
    digitized_purchase_order_count: z.number().int().nonnegative(),
    digitisation_rate: metricRatio,
  }).strict(),
  operating_cost_bands: z.object({
    groups: z.array(z.object({
      category_code: z.enum([
        'rent',
        'utilities',
        'transport',
        'wages',
        'supplies',
        'telecommunications',
        'licences_fees',
        'bad_debts',
        'other',
      ]),
      amount_band: z.enum([
        'under_50000_minor',
        '50000_to_199999_minor',
        '200000_to_999999_minor',
        '1000000_or_more_minor',
      ]),
    }).strict()).max(16),
  }).strict(),
  digitisation_metrics: z.object({
    business_profile_completeness: metricRatio,
    business_profile_fields_complete: z.number().int().nonnegative(),
    business_profile_fields_applicable: z.number().int().nonnegative(),
    sales_record_completeness: metricRatio,
    completed_sale_count: z.number().int().nonnegative(),
    sales_with_valid_lines: z.number().int().nonnegative(),
    stock_tracking_coverage: metricRatio,
    tracked_product_count: z.number().int().nonnegative(),
    eligible_product_count: z.number().int().nonnegative(),
    procurement_digitisation: metricRatio,
    eligible_purchase_order_count: z.number().int().nonnegative(),
    digitized_purchase_order_count: z.number().int().nonnegative(),
    active_sales_days: z.number().int().min(0).max(31),
  }).strict(),
}).strict();

const batchSchema = z.object({
  batch_id: z.string().uuid(),
  schema_version: z.literal('ci-contribution-v2'),
  dictionary_version: z.literal('2.0.0'),
  period: z.object({
    from_utc: z.string().datetime({ offset: true }),
    to_utc: z.string().datetime({ offset: true }),
    grain: z.literal('month'),
    reporting_timezone: z.literal('Africa/Nairobi'),
  }).strict(),
  app_profile: z.enum(['drinks', 'duka', 'fashion', 'open']),
  scope_codes: z.array(z.enum(COMMERCIAL_POLICY.enabledScopes))
    .length(COMMERCIAL_POLICY.enabledScopes.length)
    .refine((scopes) => new Set(scopes).size === scopes.length),
  dimensions: z.object({
    product_taxonomy: z.literal('GS1-GPC').optional(),
    taxonomy_version: z.string().trim().max(32).optional(),
    category_code: z.string().trim().max(32).optional(),
    unit_scheme: z.enum(['UNECE-REC20', 'local']).optional(),
    unit_code: z.string().trim().max(16).optional(),
    currency: z.literal('KES'),
  }).strict(),
  metrics: z.object({
    transaction_count: z.number().int().nonnegative(),
    quantity_base_units: z.number().finite().nonnegative().optional(),
    gross_sales_minor: z.number().int().nonnegative(),
    discount_minor: z.number().int().nonnegative(),
    refund_minor: z.number().int().nonnegative(),
    net_sales_ex_tax_minor: z.number().int(),
    confirmed_payment_minor: z.number().int().nonnegative().optional(),
    receivable_minor: z.number().int().nonnegative().optional(),
    cash_received_minor: z.number().int().nonnegative().optional(),
    tax_collected_minor: z.number().int(),
  }).strict(),
  quality: z.object({
    sale_line_coverage: z.number().min(0).max(1).nullable().optional(),
    category_mapping_coverage: z.number().min(0).max(1).nullable().optional(),
    unit_mapping_coverage: z.number().min(0).max(1).nullable().optional(),
    stock_tracking_coverage: z.number().min(0).max(1).nullable().optional(),
  }).strict(),
  scope_metrics: scopeMetricsSchema,
}).strict();

router.post('/batches', asyncHandler(async (req, res) => {
  const user = requireUser(req);
  if (user.role !== 'admin') return res.status(403).json({ error: 'Commercial contribution requires the shop owner or authorized representative' });
  if (COMMERCIAL_POLICY.collectionEnabled === false && process.env.NODE_ENV === 'production') {
    return res.status(423).json({ error: 'Commercial contribution is disabled by production policy' });
  }

  const input = parseBody(batchSchema, req.body);
  const from = new Date(input.period.from_utc);
  const to = new Date(input.period.to_utc);
  const expectedEnd = new Date(Date.UTC(from.getUTCFullYear(), from.getUTCMonth() + 1, 1));
  if (
    from.getTime() >= to.getTime()
    || from.getUTCDate() !== 1
    || from.getUTCHours() !== 0
    || from.getUTCMinutes() !== 0
    || from.getUTCSeconds() !== 0
    || from.getUTCMilliseconds() !== 0
    || to.getTime() !== expectedEnd.getTime()
    || to.getTime() > Date.now()
  ) {
    return res.status(400).json({ error: 'Contribution period must be a completed UTC calendar month' });
  }

  const grant = await prisma.commercialConsentGrant.findFirst({
    where: {
      tenantId: user.tenantId,
      status: 'active',
      noticeVersion: COMMERCIAL_POLICY.noticeVersion,
    },
    orderBy: { effectiveAt: 'desc' },
  });
  if (!grant) return res.status(403).json({ error: 'No active commercial contribution grant' });
  if (grant.effectiveAt > from) {
    return res.status(403).json({ error: 'Consent does not cover the submitted contribution period' });
  }
  const grantedScopes = new Set(grant.scopes as string[]);
  if (input.scope_codes.some((scope) => !grantedScopes.has(scope)) ||
      input.scope_codes.length !== grantedScopes.size) {
    return res.status(403).json({ error: 'Batch includes a scope not covered by the active grant' });
  }

  const hash = crypto.createHash('sha256').update(canonicalJson(input)).digest('hex');
  const existing = await prisma.commercialContribution.findFirst({
    where: { tenantId: user.tenantId, batchId: input.batch_id },
  });
  if (existing) {
    if (existing.payloadChecksum !== hash) {
      return res.status(409).json({ error: 'Batch ID already used with a different payload' });
    }
    return res.status(200).json({
      batch_id: input.batch_id,
      status: 'accepted',
      idempotent: true,
      received: false,
    });
  }

  const gross = input.metrics.gross_sales_minor;
  const discount = input.metrics.discount_minor;
  const refund = input.metrics.refund_minor;
  const tax = input.metrics.tax_collected_minor ?? 0;
  const net = input.metrics.net_sales_ex_tax_minor;
  const normalizedNet = gross - discount - refund - tax;
  if (net !== normalizedNet) {
    return res.status(422).json({ error: 'Submitted net sales do not reconcile with gross, discounts and refunds' });
  }
  const scopedActivity = input.scope_metrics.business_activity;
  if (
    scopedActivity.transaction_count !== input.metrics.transaction_count ||
    scopedActivity.gross_sales_minor !== gross ||
    scopedActivity.discount_minor !== discount ||
    scopedActivity.refund_minor !== refund ||
    scopedActivity.net_sales_ex_tax_minor !== net ||
    scopedActivity.tax_collected_minor !== tax
  ) {
    return res.status(422).json({ error: 'Business activity scope does not match canonical batch metrics' });
  }

  await prisma.commercialContribution.create({
    data: {
      tenantId: user.tenantId,
      batchId: input.batch_id,
      recordId: crypto.randomUUID(),
      policyVersion: COMMERCIAL_POLICY.version,
      schemaVersion: input.schema_version,
      businessProfile: input.app_profile,
      periodStart: from,
      periodEnd: to,
      currency: input.dimensions.currency,
      categoryFamily: input.dimensions.category_code ?? 'unmapped',
      unitKind: input.dimensions.unit_code ?? 'unknown',
      transactionCount: input.metrics.transaction_count,
      grossRevenueMinor: gross,
      discountMinor: discount,
      refundMinor: refund,
      scopeMetrics: input.scope_metrics,
      cogsMinor: 0,
      stockoutCount: 0,
      paymentMethodMix: {},
      coverageLevel: input.quality.sale_line_coverage === null
        ? 'unknown'
        : input.quality.sale_line_coverage === undefined
          ? 'partial'
          : input.quality.sale_line_coverage >= 0.8 ? 'complete' : 'partial',
      normalizedVersion: 'commercial-normalizer-v1',
      status: 'accepted',
      consentPurposeVersion: COMMERCIAL_POLICY.version,
      qualityFlags: [],
      payloadChecksum: hash,
      retentionState: 'active',
      acceptedAt: new Date(),
    },
  });

  return res.status(201).json({
    batch_id: input.batch_id,
    status: 'accepted',
    idempotent: false,
    received: true,
  });
}));

export default router;
