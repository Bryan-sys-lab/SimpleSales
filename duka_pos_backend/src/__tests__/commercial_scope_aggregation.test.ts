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

    const summary = aggregateCommercialScopeMetrics([
      { scopeMetrics: makeScopeMetrics(1) },
      { scopeMetrics: makeScopeMetrics(2) },
    ]);

    expect(summary.business_activity).toMatchObject({
      contribution_count: 2,
      transaction_count: 30,
      gross_sales_minor: 150000,
      refund_minor: 600,
    });
    expect(summary.product_demand.groups).toEqual([{
      category_code: '12345678',
      unit_code: 'PCE',
      sold_quantity: 60,
      returned_quantity: 3,
      transaction_count: 24,
      return_count: 3,
    }]);
    expect(summary.availability).toMatchObject({
      eligible_product_count: 15,
      tracked_product_count: 12,
      stockout_event_count: 3,
      stock_tracking_coverage: 0.8,
    });
    expect(summary.procurement_patterns).toMatchObject({
      ordered_quantity: 30,
      received_quantity: 24,
      fill_rate: 0.8,
      lead_time_days: 4,
      digitisation_rate: 1,
    });
    expect(summary.operating_cost_bands.groups).toEqual([{
      category_code: 'rent',
      amount_band: '50000_to_199999_minor',
      contribution_count: 2,
    }]);
    expect(summary.digitisation_metrics).toMatchObject({
      business_profile_completeness: 0.6,
      sales_record_completeness: 0.9,
      active_sales_days: 20,
    });
    expect(JSON.stringify(summary)).not.toContain('not-an-allowed-output');
    expect(JSON.stringify(summary)).not.toContain('tenantId');
  });
});
