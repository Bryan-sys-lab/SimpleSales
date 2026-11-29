type JsonRecord = Record<string, unknown>;

type CommercialScopeRow = {
  scopeMetrics: unknown;
};

function record(value: unknown): JsonRecord | null {
  return value !== null && typeof value === 'object' && !Array.isArray(value)
    ? value as JsonRecord
    : null;
}

function number(value: unknown): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

function addAverage(
  target: { total: number; count: number },
  value: unknown,
): void {
  if (typeof value !== 'number' || !Number.isFinite(value)) return;
  target.total += value;
  target.count++;
}

function ratio(numerator: number, denominator: number): number | null {
  return denominator === 0 ? null : numerator / denominator;
}

export function aggregateCommercialScopeMetrics(rows: CommercialScopeRow[]) {
  const business = {
    contribution_count: 0,
    transaction_count: 0,
    gross_sales_minor: 0,
    discount_minor: 0,
    refund_minor: 0,
    net_sales_ex_tax_minor: 0,
    tax_collected_minor: 0,
  };
  const productGroups = new Map<string, {
    category_code: string;
    unit_code: string;
    sold_quantity: number;
    returned_quantity: number;
    transaction_count: number;
    return_count: number;
  }>();
  const productCoverage = {
    category: { total: 0, count: 0 },
    unit: { total: 0, count: 0 },
  };
  let productContributionCount = 0;
  const availability = {
    contribution_count: 0,
    eligible_product_count: 0,
    tracked_product_count: 0,
    stockout_event_count: 0,
  };
  const procurement = {
    contribution_count: 0,
    purchase_order_count: 0,
    ordered_quantity: 0,
    received_quantity: 0,
    receipt_count: 0,
    eligible_purchase_order_count: 0,
    digitized_purchase_order_count: 0,
    lead_time_total: 0,
    lead_time_count: 0,
  };
  const costGroups = new Map<string, {
    category_code: string;
    amount_band: string;
    contribution_count: number;
  }>();
  const digitisation = {
    contribution_count: 0,
    business_profile_completeness: { total: 0, count: 0 },
    sales_record_completeness: { total: 0, count: 0 },
    stock_tracking_coverage: { total: 0, count: 0 },
    procurement_digitisation: { total: 0, count: 0 },
    active_sales_days: { total: 0, count: 0 },
  };

  for (const row of rows) {
    const scopes = record(row.scopeMetrics);
    if (!scopes) continue;

    const activity = record(scopes.business_activity);
    if (activity) {
      business.contribution_count++;
      business.transaction_count += number(activity.transaction_count);
      business.gross_sales_minor += number(activity.gross_sales_minor);
      business.discount_minor += number(activity.discount_minor);
      business.refund_minor += number(activity.refund_minor);
      business.net_sales_ex_tax_minor += number(activity.net_sales_ex_tax_minor);
      business.tax_collected_minor += number(activity.tax_collected_minor);
    }

    const demand = record(scopes.product_demand);
    if (demand) {
      productContributionCount++;
      addAverage(productCoverage.category, demand.category_mapping_coverage);
      addAverage(productCoverage.unit, demand.unit_mapping_coverage);
      if (Array.isArray(demand.groups)) {
        for (const value of demand.groups) {
          const group = record(value);
          if (!group || typeof group.category_code !== 'string' ||
              typeof group.unit_code !== 'string') continue;
          const key = `${group.category_code}|${group.unit_code}`;
          const aggregate = productGroups.get(key) ?? {
            category_code: group.category_code,
            unit_code: group.unit_code,
            sold_quantity: 0,
            returned_quantity: 0,
            transaction_count: 0,
            return_count: 0,
          };
          aggregate.sold_quantity += number(group.sold_quantity);
          aggregate.returned_quantity += number(group.returned_quantity);
          aggregate.transaction_count += number(group.transaction_count);
          aggregate.return_count += number(group.return_count);
          productGroups.set(key, aggregate);
        }
      }
    }

    const stock = record(scopes.availability);
    if (stock) {
      availability.contribution_count++;
      availability.eligible_product_count += number(stock.eligible_product_count);
      availability.tracked_product_count += number(stock.tracked_product_count);
      availability.stockout_event_count += number(stock.stockout_event_count);
    }

    const purchasing = record(scopes.procurement_patterns);
    if (purchasing) {
      procurement.contribution_count++;
      procurement.purchase_order_count += number(purchasing.purchase_order_count);
      procurement.ordered_quantity += number(purchasing.ordered_quantity);
      procurement.received_quantity += number(purchasing.received_quantity);
      procurement.receipt_count += number(purchasing.receipt_count);
      procurement.eligible_purchase_order_count += number(purchasing.eligible_purchase_order_count);
      procurement.digitized_purchase_order_count += number(purchasing.digitized_purchase_order_count);
      const leadTime = purchasing.lead_time_days;
      if (typeof leadTime === 'number' && Number.isFinite(leadTime)) {
        procurement.lead_time_total += leadTime * number(purchasing.receipt_count);
        procurement.lead_time_count += number(purchasing.receipt_count);
      }
    }

    const costs = record(scopes.operating_cost_bands);
    if (costs && Array.isArray(costs.groups)) {
      for (const value of costs.groups) {
        const group = record(value);
        if (!group || typeof group.category_code !== 'string' ||
            typeof group.amount_band !== 'string') continue;
        const key = `${group.category_code}|${group.amount_band}`;
        const aggregate = costGroups.get(key) ?? {
          category_code: group.category_code,
          amount_band: group.amount_band,
          contribution_count: 0,
        };
        aggregate.contribution_count++;
        costGroups.set(key, aggregate);
      }
    }

    const digital = record(scopes.digitisation_metrics);
    if (digital) {
      digitisation.contribution_count++;
      addAverage(
        digitisation.business_profile_completeness,
        digital.business_profile_completeness,
      );
      addAverage(
        digitisation.sales_record_completeness,
        digital.sales_record_completeness,
      );
      addAverage(
        digitisation.stock_tracking_coverage,
        digital.stock_tracking_coverage,
      );
      addAverage(
        digitisation.procurement_digitisation,
        digital.procurement_digitisation,
      );
      addAverage(digitisation.active_sales_days, digital.active_sales_days);
    }
  }

  return {
    business_activity: business,
    product_demand: {
      contribution_count: productContributionCount,
      category_mapping_coverage: productCoverage.category.count === 0
        ? null
        : productCoverage.category.total / productCoverage.category.count,
      unit_mapping_coverage: productCoverage.unit.count === 0
        ? null
        : productCoverage.unit.total / productCoverage.unit.count,
      groups: [...productGroups.values()].sort((a, b) =>
        a.category_code.localeCompare(b.category_code) ||
        a.unit_code.localeCompare(b.unit_code)),
    },
    availability: {
      ...availability,
      stock_tracking_coverage: ratio(
        availability.tracked_product_count,
        availability.eligible_product_count,
      ),
    },
    procurement_patterns: {
      contribution_count: procurement.contribution_count,
      purchase_order_count: procurement.purchase_order_count,
      ordered_quantity: procurement.ordered_quantity,
      received_quantity: procurement.received_quantity,
      fill_rate: ratio(
        Math.min(procurement.received_quantity, procurement.ordered_quantity),
        procurement.ordered_quantity,
      ),
      receipt_count: procurement.receipt_count,
      lead_time_days: procurement.lead_time_count === 0
        ? null
        : procurement.lead_time_total / procurement.lead_time_count,
      eligible_purchase_order_count: procurement.eligible_purchase_order_count,
      digitized_purchase_order_count: procurement.digitized_purchase_order_count,
      digitisation_rate: ratio(
        procurement.digitized_purchase_order_count,
        procurement.eligible_purchase_order_count,
      ),
    },
    operating_cost_bands: {
      contribution_count: rows.filter((row) =>
        record(record(row.scopeMetrics)?.operating_cost_bands) !== null).length,
      groups: [...costGroups.values()].sort((a, b) =>
        a.category_code.localeCompare(b.category_code) ||
        a.amount_band.localeCompare(b.amount_band)),
    },
    digitisation_metrics: {
      contribution_count: digitisation.contribution_count,
      business_profile_completeness: digitisation.business_profile_completeness.count === 0
        ? null
        : digitisation.business_profile_completeness.total /
          digitisation.business_profile_completeness.count,
      sales_record_completeness: digitisation.sales_record_completeness.count === 0
        ? null
        : digitisation.sales_record_completeness.total /
          digitisation.sales_record_completeness.count,
      stock_tracking_coverage: digitisation.stock_tracking_coverage.count === 0
        ? null
        : digitisation.stock_tracking_coverage.total /
          digitisation.stock_tracking_coverage.count,
      procurement_digitisation: digitisation.procurement_digitisation.count === 0
        ? null
        : digitisation.procurement_digitisation.total /
          digitisation.procurement_digitisation.count,
      active_sales_days: digitisation.active_sales_days.count === 0
        ? null
        : digitisation.active_sales_days.total /
          digitisation.active_sales_days.count,
    },
  };
}
