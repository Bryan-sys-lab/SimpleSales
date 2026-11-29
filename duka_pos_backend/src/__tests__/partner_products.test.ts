import { describe, expect, it } from 'vitest';
import { buildPartnerProductCell, buildPartnerProductFromContributions } from '../lib/partner_products';

const contribution = (index: number, overrides: Record<string, unknown> = {}) => ({
  recordId: `record-${index}`,
  tenantId: `tenant-${index}`,
  status: 'accepted',
  retentionState: 'active',
  deletedAt: null,
  consentPurposeVersion: 'commercial-v1',
  acceptedAt: new Date(`2026-11-${String(index + 1).padStart(2, '0')}T00:00:00Z`),
  periodStart: new Date('2026-10-01T00:00:00Z'),
  periodEnd: new Date('2026-11-01T00:00:00Z'),
  categoryFamily: 'general',
  currency: 'KES',
  transactionCount: 10,
  grossRevenueMinor: 1000,
  discountMinor: 0,
  refundMinor: 0,
  cogsMinor: 500,
  stockoutCount: 0,
  ...overrides,
});

describe('fixed partner data products', () => {
  it('suppresses NGO and manufacturer cells below the 10-business guardrail', () => {
    const ngo = buildPartnerProductCell({
      productId: 'ngo_digitisation_pulse',
      periodStartUtc: '2026-10-01T00:00:00Z',
      periodEndUtc: '2026-11-01T00:00:00Z',
      geography: 'national',
      categoryCode: 'MULTI_CATEGORY',
      contributingBusinesses: 9,
      underlyingTransactions: 500,
      metrics: { sale_record_coverage: 0.8 },
      methodology: 'Synthetic fixture',
    });
    expect(ngo.suppressed).toBe(true);
    expect(ngo.suppressionReason).toContain('minimum_business_threshold');
    expect(ngo.metrics).toEqual({});

    const manufacturer = buildPartnerProductCell({
      productId: 'manufacturer_category_brand_demand',
      periodStartUtc: '2026-10-01T00:00:00Z',
      periodEndUtc: '2026-11-01T00:00:00Z',
      geography: 'county',
      categoryCode: '10000001',
      contributingBusinesses: 12,
      underlyingTransactions: 99,
      metrics: { net_sales_minor: 100000 },
      methodology: 'Synthetic fixture',
    });
    expect(manufacturer.suppressed).toBe(true);
    expect(manufacturer.suppressionReason).toContain('minimum_transaction_threshold');
  });

  it('publishes supplier category metrics only at both disclosure thresholds', () => {
    const supplier = buildPartnerProductCell({
      productId: 'supplier_replenishment_supply',
      periodStartUtc: '2026-10-01T00:00:00Z',
      periodEndUtc: '2026-11-01T00:00:00Z',
      geography: 'national',
      categoryCode: '10000001',
      contributingBusinesses: 10,
      underlyingTransactions: 100,
      metrics: { fill_rate: 0.92, lead_time_median_days: 3 },
      methodology: 'Synthetic fixture',
    });
    expect(supplier.suppressed).toBe(false);
    expect(supplier.suppressionReason).toBeNull();
    expect(supplier.metrics).toEqual({ fill_rate: 0.92, lead_time_median_days: 3 });
  });

  it('keeps prohibited partner dimensions in the disclosure allowlist, never output', () => {
    const output = buildPartnerProductCell({
      productId: 'manufacturer_category_brand_demand',
      periodStartUtc: '2026-10-01T00:00:00Z',
      periodEndUtc: '2026-11-01T00:00:00Z',
      geography: 'county',
      categoryCode: '10000001',
      contributingBusinesses: 10,
      underlyingTransactions: 100,
      metrics: { category_units: 500 },
      methodology: 'Synthetic fixture',
    });
    expect(output.metrics).not.toHaveProperty('shop_id');
    expect(output.disclosure.prohibitedDimensions).toContain('exact_price');
  });

  it('counts unique eligible shops and uses only the latest row per shop-period', () => {
    const contributions = Array.from({ length: 10 }, (_, index) => contribution(index));
    contributions.push(contribution(0, {
      recordId: 'record-0-latest',
      acceptedAt: new Date('2026-12-01T00:00:00Z'),
      transactionCount: 10,
      grossRevenueMinor: 999999,
    }));

    const output = buildPartnerProductFromContributions(
      'manufacturer_category_brand_demand',
      contributions,
    );

    expect(output.suppressed).toBe(false);
    expect(output.metrics).toMatchObject({
      transaction_count: 100,
      gross_sales_minor: 1008999,
    });
  });

  it('suppresses contributions with missing tenant identity or withdrawn consent', () => {
    const output = buildPartnerProductFromContributions(
      'supplier_replenishment_supply',
      Array.from({ length: 10 }, (_, index) => contribution(index, {
        tenantId: index === 0 ? null : `tenant-${index}`,
        status: index === 1 ? 'withdrawn' : 'accepted',
      })),
    );
    expect(output.suppressed).toBe(true);
    expect(output.metrics).toEqual({});
  });

  it('suppresses aggregates that would combine different currencies', () => {
    const output = buildPartnerProductFromContributions(
      'manufacturer_category_brand_demand',
      Array.from({ length: 10 }, (_, index) => contribution(index, {
        currency: index === 0 ? 'USD' : 'KES',
      })),
    );
    expect(output.suppressed).toBe(true);
    expect(output.suppressionReason).toContain('mixed_or_missing_currency');
    expect(output.metrics).toEqual({});
  });

  it('suppresses aggregates with a missing currency', () => {
    const output = buildPartnerProductFromContributions(
      'manufacturer_category_brand_demand',
      Array.from({ length: 10 }, (_, index) => contribution(index, {
        currency: index === 0 ? '' : 'KES',
      })),
    );
    expect(output.suppressed).toBe(true);
    expect(output.suppressionReason).toContain('mixed_or_missing_currency');
    expect(output.metrics).toEqual({});
  });
});
