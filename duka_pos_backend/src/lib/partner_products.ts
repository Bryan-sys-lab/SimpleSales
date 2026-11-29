import type { CommercialContributionProjection } from './commercial_ledger';
import { COMMERCIAL_DISCLOSURE_THRESHOLDS, isEligibleForCommercialOutput } from './commercial_controls';

export const PARTNER_DISCLOSURE_THRESHOLDS = Object.freeze({
  minimumBusinesses: COMMERCIAL_DISCLOSURE_THRESHOLDS.minimumContributions,
  minimumTransactions: COMMERCIAL_DISCLOSURE_THRESHOLDS.minimumTransactions,
});

export type PartnerProductKind =
  | 'ngo_digitisation_pulse'
  | 'manufacturer_category_brand_demand'
  | 'supplier_replenishment_supply';

export type PartnerCellInput = {
  productId: PartnerProductKind;
  periodStartUtc: string;
  periodEndUtc: string;
  geography: 'county' | 'region' | 'national';
  categoryCode: string;
  currency?: string | null;
  contributingBusinesses: number;
  underlyingTransactions: number;
  metrics: Record<string, number | null>;
  methodology: string;
};

export type PartnerProductOutput = {
  productId: PartnerProductKind;
  productName: string;
  period: { startUtc: string; endUtc: string };
  geography: PartnerCellInput['geography'];
  categoryCode: string;
  currency: string | null;
  suppressed: boolean;
  suppressionReason: string | null;
  metrics: Record<string, number | null>;
  disclosure: {
    minimumBusinesses: number;
    minimumTransactions: number;
    prohibitedDimensions: readonly string[];
  };
  methodology: string;
};

type PartnerContributionRow = Pick<CommercialContributionProjection,
  | 'recordId' | 'tenantId' | 'status' | 'retentionState' | 'acceptedAt'
  | 'deletedAt' | 'consentPurposeVersion' | 'periodStart' | 'periodEnd'
  | 'categoryFamily' | 'currency' | 'transactionCount' | 'grossRevenueMinor'
  | 'discountMinor' | 'refundMinor' | 'cogsMinor' | 'stockoutCount'
>;

const names: Record<PartnerProductKind, string> = {
  ngo_digitisation_pulse: 'SME Digitisation & Market Activity Pulse',
  manufacturer_category_brand_demand: 'Category / Brand Demand Pulse',
  supplier_replenishment_supply: 'Replenishment & Category Supply Pulse',
};

const prohibited: Record<PartnerProductKind, readonly string[]> = {
  ngo_digitisation_pulse: ['shop_id', 'beneficiary_id', 'customer_id', 'staff_id', 'exact_location'],
  manufacturer_category_brand_demand: ['shop_id', 'exact_price', 'exact_stock', 'basket', 'competitor_store'],
  supplier_replenishment_supply: ['supplier_contact', 'shop_supplier_relationship', 'private_terms', 'exact_shop'],
};

export function buildPartnerProductCell(input: PartnerCellInput): PartnerProductOutput {
  if (input.periodStartUtc >= input.periodEndUtc) throw new Error('Invalid partner product period');
  if (input.contributingBusinesses < 0 || input.underlyingTransactions < 0) {
    throw new Error('Partner cohort counts must be non-negative');
  }
  const reasons: string[] = [];
  if (input.contributingBusinesses < PARTNER_DISCLOSURE_THRESHOLDS.minimumBusinesses) {
    reasons.push('minimum_business_threshold');
  }
  if (input.underlyingTransactions < PARTNER_DISCLOSURE_THRESHOLDS.minimumTransactions) {
    reasons.push('minimum_transaction_threshold');
  }
  return {
    productId: input.productId,
    productName: names[input.productId],
    period: { startUtc: input.periodStartUtc, endUtc: input.periodEndUtc },
    geography: input.geography,
    categoryCode: input.categoryCode,
    currency: input.currency ?? null,
    suppressed: reasons.length > 0,
    suppressionReason: reasons.length ? reasons.join(',') : null,
    metrics: reasons.length ? {} : input.metrics,
    disclosure: {
      minimumBusinesses: PARTNER_DISCLOSURE_THRESHOLDS.minimumBusinesses,
      minimumTransactions: PARTNER_DISCLOSURE_THRESHOLDS.minimumTransactions,
      prohibitedDimensions: prohibited[input.productId],
    },
    methodology: input.methodology,
  };
}

export function buildPartnerProductFromContributions(
  productId: PartnerProductKind,
  sourceRows: PartnerContributionRow[],
): PartnerProductOutput {
  const rowsByShopPeriod = new Map<string, PartnerContributionRow>();
  for (const row of sourceRows) {
    if (!isEligibleForCommercialOutput(row) || !row.tenantId) continue;
    const key = [
      row.tenantId,
      row.periodStart.toISOString(),
      row.periodEnd.toISOString(),
      row.categoryFamily,
    ].join('\0');
    const current = rowsByShopPeriod.get(key);
    if (!current || row.acceptedAt > current.acceptedAt ||
        (row.acceptedAt.getTime() === current.acceptedAt.getTime() && row.recordId > current.recordId)) {
      rowsByShopPeriod.set(key, row);
    }
  }
  const rows = [...rowsByShopPeriod.values()];
  const businesses = new Set(rows.map((row) => row.tenantId));
  const categories = new Set(rows.map((row) => row.categoryFamily));
  const currencies = new Set(rows.map((row) => row.currency.trim()).filter(Boolean));
  const hasMissingCurrency = rows.some((row) => row.currency.trim().length === 0);
  const periodStart = rows.reduce<Date | null>(
    (earliest, row) => earliest === null || row.periodStart < earliest ? row.periodStart : earliest,
    null,
  );
  const periodEnd = rows.reduce<Date | null>(
    (latest, row) => latest === null || row.periodEnd > latest ? row.periodEnd : latest,
    null,
  );

  const output = buildPartnerProductCell({
    productId,
    periodStartUtc: periodStart?.toISOString() ?? '1970-01-01T00:00:00Z',
    periodEndUtc: periodEnd?.toISOString() ?? '1970-01-01T00:00:01Z',
    geography: 'national',
    categoryCode: categories.size === 1 ? [...categories][0] : 'MULTI_CATEGORY',
    currency: currencies.size === 1 ? [...currencies][0] : null,
    contributingBusinesses: businesses.size,
    underlyingTransactions: rows.reduce((sum, row) => sum + row.transactionCount, 0),
    metrics: {
      transaction_count: rows.reduce((sum, row) => sum + row.transactionCount, 0),
      gross_sales_minor: rows.reduce((sum, row) => sum + row.grossRevenueMinor, 0),
      discount_minor: rows.reduce((sum, row) => sum + row.discountMinor, 0),
      refund_minor: rows.reduce((sum, row) => sum + row.refundMinor, 0),
      stockout_count: rows.reduce((sum, row) => sum + row.stockoutCount, 0),
    },
    methodology:
      'Backend aggregate across distinct eligible businesses; minimum 10 businesses and 100 transactions; data may be suppressed.',
  });
  if (currencies.size !== 1 || hasMissingCurrency) {
    const reasons = [output.suppressionReason, 'mixed_or_missing_currency'].filter(Boolean);
    return {
      ...output,
      suppressed: true,
      suppressionReason: reasons.join(','),
      metrics: {},
    };
  }
  return output;
}
