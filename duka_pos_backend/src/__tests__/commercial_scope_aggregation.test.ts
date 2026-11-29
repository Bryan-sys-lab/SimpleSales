import { describe, expect, it } from 'vitest';
import { aggregateCommercialScopeMetrics } from '../lib/commercial_scope_aggregation';

describe('commercial scope aggregation', () => {
  it('combines all six scope metrics without carrying contributor identifiers', () => {
    const makeScopeMetrics = (multiplier: number) => ({
      business_activity: {
        transaction_count: 10 * multiplier,
        gross_sales_minor: 50000 * multiplier,
        discount_minor: 1000 * multiplier,
        refund_minor: 200 * multiplier,
        net_sales_ex_tax_minor: 48000 * multiplier,
        tax_collected_minor: 800 * multiplier,
      },
      product_demand: {
        groups: [{
          category_code: '12345678',
          unit_code: 'PCE',
          sold_quantity: 20 * multiplier,
          returned_quantity: multiplier,
          transaction_count: 8 * multiplier,
          return_count: multiplier,
        }],
        category_mapping_coverage: 0.8,
        unit_mapping_coverage: 0.6,
        ownerEmail: 'not-an-allowed-output@example.test',
      },
      availability: {
        eligible_product_count: 5 * multiplier,
        tracked_product_count: 4 * multiplier,
        stockout_event_count: multiplier,
        stock_tracking_coverage: 0.8,
      },
      procurement_patterns: {
        purchase_order_count: 2 * multiplier,
        ordered_quantity: 10 * multiplier,
        received_quantity: 8 * multiplier,
        fill_rate: 0.8,
        receipt_count: multiplier,
        lead_time_days: 4,
        eligible_purchase_order_count: multiplier,
        digitized_purchase_order_count: multiplier,
        digitisation_rate: 1,
      },
      operating_cost_bands: {
        groups: [{
          category_code: 'rent',
          amount_band: '50000_to_199999_minor',
        }],
      },
      digitisation_metrics: {
        business_profile_completeness: 0.6,
        sales_record_completeness: 0.9,
        stock_tracking_coverage: 0.8,
        procurement_digitisation: 1,
        active_sales_days: 20,
      },
    });

    const summary = aggregateCommercialScopeMetrics(
      Array.from({ length: 10 }, (_, index) => ({
        tenantId: `tenant-${index}`,
        transactionCount: 10,
        scopeMetrics: makeScopeMetrics(index + 1),
      })),
    );

    expect(summary.business_activity).toMatchObject({
      contribution_count: 10,
      transaction_count: 550,
      gross_sales_minor: 2750000,
      refund_minor: 11000,
    });
    expect(summary.product_demand.groups).toEqual([{
      category_code: '12345678',
      unit_code: 'PCE',
      sold_quantity: 1100,
      returned_quantity: 55,
      transaction_count: 440,
      return_count: 55,
    }]);
    expect(summary.availability).toMatchObject({
      contribution_count: 10,
      eligible_product_count: 275,
      tracked_product_count: 220,
      stockout_event_count: 55,
      stock_tracking_coverage: 0.8,
    });
    expect(summary.procurement_patterns).toMatchObject({
      contribution_count: 10,
      ordered_quantity: 550,
      received_quantity: 440,
      fill_rate: 0.8,
      lead_time_days: 4,
      digitisation_rate: 1,
    });
    expect(summary.operating_cost_bands.groups).toEqual([{
      category_code: 'rent',
      amount_band: '50000_to_199999_minor',
      contribution_count: 10,
    }]);
    expect(summary.digitisation_metrics.contribution_count).toBe(10);
    expect(summary.digitisation_metrics.business_profile_completeness).toBeCloseTo(0.6);
    expect(summary.digitisation_metrics.sales_record_completeness).toBeCloseTo(0.9);
    expect(summary.digitisation_metrics.active_sales_days).toBe(20);
    expect(JSON.stringify(summary)).not.toContain('not-an-allowed-output');
    expect(JSON.stringify(summary)).not.toContain('tenantId');
  });

  it('suppresses grouped buckets below the independent-shop or transaction thresholds', () => {
    const summary = aggregateCommercialScopeMetrics(
      Array.from({ length: 9 }, (_, index) => ({
        tenantId: `tenant-${index}`,
        transactionCount: 20,
        scopeMetrics: {
          product_demand: {
            groups: [{
              category_code: '12345678',
              unit_code: 'PCE',
              sold_quantity: 1,
              returned_quantity: 0,
              transaction_count: 20,
              return_count: 0,
            }],
          },
        },
      })),
    );
    expect(summary.product_demand.groups).toEqual([]);
  });

  it('suppresses an individual scope even when other scopes meet the overall threshold', () => {
    const summary = aggregateCommercialScopeMetrics(
      Array.from({ length: 10 }, (_, index) => ({
        tenantId: `tenant-${index}`,
        transactionCount: 10,
        scopeMetrics: {
          business_activity: { transaction_count: 10, gross_sales_minor: 5000 },
          ...(index === 0 ? {
            availability: {
              eligible_product_count: 2,
              tracked_product_count: 1,
              stockout_event_count: 1,
            },
          } : {}),
        },
      })),
    );
    expect(summary.business_activity).toMatchObject({
      contribution_count: 10,
      suppressed: false,
      gross_sales_minor: 50000,
    });
    expect(summary.availability).toMatchObject({
      contribution_count: null,
      suppressed: true,
      eligible_product_count: null,
      tracked_product_count: null,
    });
  });
});
