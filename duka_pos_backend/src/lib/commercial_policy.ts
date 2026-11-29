/**
 * The commercial-intelligence purpose is a separate policy from owner backup,
 * financial evidence, telemetry and lender-authorized sharing. Production
 * collection is limited to the approved notice and explicitly granted scopes;
 * partner release remains separately gated.
 */
const collectionEnabled: boolean = process.env.COMMERCIAL_COLLECTION_ENABLED !== 'false';

export const COMMERCIAL_POLICY = Object.freeze({
  policyId: 'commercial-intelligence',
  version: 'v2',
  noticeVersion: 'commercial-notice-v2',
  status: 'approved_for_production',
  collectionEnabled,
  partnerReleaseEnabled: false,
  purpose:
    'Produce monthly Kenyan commerce aggregates across six minimized intelligence scopes; never expose an individual shop, customer, receipt, or source transaction.',
  disclosure:
    'Collection follows the Terms of Service and Privacy Policy accepted during shop registration. Partner distribution is not enabled. Checkout, owner analytics and financial evidence remain separate from this purpose.',
  notice:
    'Commercial market intelligence is covered by the SimpleSales Terms of Service and Privacy Policy accepted during shop registration. SimpleSales uploads monthly aggregates for business activity, product demand by standard category and unit, inventory availability, procurement patterns, operating-cost bands and digitisation metrics. The data excludes customer, supplier, staff and owner identities, receipts, product names, exact expense values and free text. Access is restricted to system administrators for quality checks; external partner release is not enabled. Accepted contributions are retained for 365 days. You can stop future collection in Settings; queued batches are removed and accepted contributions are excluded from future aggregates. POS checkout and other app features do not depend on commercial data collection.',
  scopes: Object.freeze([
    'business_activity',
    'product_demand',
    'availability',
    'procurement_patterns',
    'operating_cost_bands',
    'digitisation_metrics',
  ]),
  enabledScopes: Object.freeze([
    'business_activity',
    'product_demand',
    'availability',
    'procurement_patterns',
    'operating_cost_bands',
    'digitisation_metrics',
  ] as const),
  activeContributionFields: Object.freeze([
    'period_start_utc',
    'period_end_utc',
    'business_profile',
    'category_family',
    'unit_kind',
    'currency',
    'transaction_count',
    'gross_revenue_minor_aggregate',
    'discount_minor_aggregate',
    'refund_minor_aggregate',
    'net_sales_ex_tax_minor_aggregate',
    'tax_collected_minor_aggregate',
    'scope_metrics.business_activity',
    'scope_metrics.product_demand',
    'scope_metrics.availability',
    'scope_metrics.procurement_patterns',
    'scope_metrics.operating_cost_bands',
    'scope_metrics.digitisation_metrics',
    'schema_version',
  ]),
  legalGates: Object.freeze({
    controllerProcessorAssessment: 'approved_by_legal',
    odpcRegistrationAssessment: 'approved_by_legal',
    privacyNoticeVersion: 'commercial-notice-v2',
    dpia: 'approved_by_legal',
    crossBorderTransferAssessment: 'approved_by_legal',
    partnerContracts: 'required_before_partner_release',
    productionContribution: collectionEnabled ? 'enabled' : 'disabled',
  }),
  allowlist: Object.freeze([
    'period_start_utc',
    'period_end_utc',
    'business_profile',
    'category_family',
    'unit_kind',
    'currency',
    'transaction_count',
    'gross_revenue_minor_aggregate',
    'discount_minor_aggregate',
    'refund_minor_aggregate',
    'cogs_minor_aggregate',
    'stockout_count_aggregate',
    'payment_method_mix_aggregate',
    'coverage_level',
    'scope_metrics',
    'schema_version',
  ]),
  prohibited: Object.freeze([
    'customer_name',
    'customer_phone',
    'customer_tin',
    'prescription_text',
    'free_form_notes',
    'photo',
    'product_name',
    'receipt_number',
    'exact_shop_id',
    'source_transaction_id',
    'stable_contributor_token_in_partner_output',
  ]),
});

export type CommercialPolicy = typeof COMMERCIAL_POLICY;
