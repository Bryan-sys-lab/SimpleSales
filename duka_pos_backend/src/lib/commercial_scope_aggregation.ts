import { COMMERCIAL_DISCLOSURE_THRESHOLDS } from './commercial_controls';

type JsonRecord = Record<string, unknown>;

type CommercialScopeRow = {
  tenantId: string | null;
  transactionCount: number;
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
  const { minimumContributions, minimumTransactions } = COMMERCIAL_DISCLOSURE_THRESHOLDS;
  const productGroupsByKey = new Map<string, {
    category_code: string;
    unit_code: string;
    sold_quantity: number;
    returned_quantity: number;
    transaction_count: number;
    return_count: number;
    contributors: Set<string>;
  }>();
  const costGroupsByKey = new Map<string, {
    category_code: string;
    amount_band: string;
    transaction_count: number;
    contributors: Set<string>;
  }>();
  const business = {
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
  const businessContributors = new Set<string>();
  const productContributors = new Set<string>();
  let productTransactions = 0;
  const availabilityContributors = new Set<string>();
  let availabilityTransactions = 0;
  const procurementContributors = new Set<string>();
  let procurementTransactions = 0;
  const costContributors = new Set<string>();
  let costTransactions = 0;
  const digitisationContributors = new Set<string>();
  let digitisationTransactions = 0;
  const availability = {
    eligible_product_count: 0,
    tracked_product_count: 0,
    stockout_event_count: 0,
  };
  const procurement = {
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
    business_profile_completeness: { total: 0, count: 0 },
    sales_record_completeness: { total: 0, count: 0 },
    stock_tracking_coverage: { total: 0, count: 0 },
    procurement_digitisation: { total: 0, count: 0 },
    active_sales_days: { total: 0, count: 0 },
  };

  for (const row of rows) {
    if (!row.tenantId) continue;
    const scopes = record(row.scopeMetrics);
    if (!scopes) continue;

    const activity = record(scopes.business_activity);
    if (activity) {
      businessContributors.add(row.tenantId);
      business.transaction_count += number(activity.transaction_count);
      business.gross_sales_minor += number(activity.gross_sales_minor);
      business.discount_minor += number(activity.discount_minor);
      business.refund_minor += number(activity.refund_minor);
      business.net_sales_ex_tax_minor += number(activity.net_sales_ex_tax_minor);
      business.tax_collected_minor += number(activity.tax_collected_minor);
    }

    const demand = record(scopes.product_demand);
    if (demand) {
      productContributors.add(row.tenantId);
      productTransactions += row.transactionCount;
      addAverage(productCoverage.category, demand.category_mapping_coverage);
      addAverage(productCoverage.unit, demand.unit_mapping_coverage);
      if (Array.isArray(demand.groups)) {
        for (const value of demand.groups) {
          const group = record(value);
          if (!group || typeof group.category_code !== 'string' ||
              typeof group.unit_code !== 'string') continue;
          const key = `${group.category_code}|${group.unit_code}`;
          const aggregate = productGroupsByKey.get(key) ?? {
            category_code: group.category_code,
            unit_code: group.unit_code,
            sold_quantity: 0,
            returned_quantity: 0,
            transaction_count: 0,
            return_count: 0,
            contributors: new Set<string>(),
          };
          aggregate.contributors.add(row.tenantId);
          aggregate.sold_quantity += number(group.sold_quantity);
          aggregate.returned_quantity += number(group.returned_quantity);
          aggregate.transaction_count += number(group.transaction_count);
          aggregate.return_count += number(group.return_count);
          productGroupsByKey.set(key, aggregate);
        }
      }
    }

    const stock = record(scopes.availability);
    if (stock) {
      availabilityContributors.add(row.tenantId);
      availabilityTransactions += row.transactionCount;
      availability.eligible_product_count += number(stock.eligible_product_count);
      availability.tracked_product_count += number(stock.tracked_product_count);
      availability.stockout_event_count += number(stock.stockout_event_count);
    }

    const purchasing = record(scopes.procurement_patterns);
    if (purchasing) {
      procurementContributors.add(row.tenantId);
      procurementTransactions += row.transactionCount;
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
      costContributors.add(row.tenantId);
      costTransactions += row.transactionCount;
      for (const value of costs.groups) {
        const group = record(value);
        if (!group || typeof group.category_code !== 'string' ||
            typeof group.amount_band !== 'string') continue;
        const key = `${group.category_code}|${group.amount_band}`;
        const aggregate = costGroupsByKey.get(key) ?? {
          category_code: group.category_code,
          amount_band: group.amount_band,
          transaction_count: 0,
          contributors: new Set<string>(),
        };
        aggregate.contributors.add(row.tenantId);
        aggregate.transaction_count += row.transactionCount;
        costGroupsByKey.set(key, aggregate);
      }
    }

    const digital = record(scopes.digitisation_metrics);
    if (digital) {
      digitisationContributors.add(row.tenantId);
      digitisationTransactions += row.transactionCount;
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

  for (const [key, group] of productGroupsByKey) {
    if (isDisclosable(productContributors.size, productTransactions) &&
        group.contributors.size >= minimumContributions &&
        group.transaction_count >= minimumTransactions) {
      productGroups.set(key, {
        category_code: group.category_code,
        unit_code: group.unit_code,
        sold_quantity: group.sold_quantity,
        returned_quantity: group.returned_quantity,
        transaction_count: group.transaction_count,
        return_count: group.return_count,
      });
    }
  }
  for (const [key, group] of costGroupsByKey) {
    if (isDisclosable(costContributors.size, costTransactions) &&
        group.contributors.size >= minimumContributions &&
        group.transaction_count >= minimumTransactions) {
      costGroups.set(key, {
        category_code: group.category_code,
        amount_band: group.amount_band,
        contribution_count: group.contributors.size,
      });
    }
  }

  const businessDisclosable = isDisclosable(businessContributors.size, business.transaction_count);
  const productDisclosable = isDisclosable(productContributors.size, productTransactions);
  const availabilityDisclosable = isDisclosable(availabilityContributors.size, availabilityTransactions);
  const procurementDisclosable = isDisclosable(procurementContributors.size, procurementTransactions);
  const costDisclosable = isDisclosable(costContributors.size, costTransactions);
  const digitisationDisclosable = isDisclosable(digitisationContributors.size, digitisationTransactions);

  return {
    business_activity: {
      contribution_count: businessDisclosable ? businessContributors.size : null,
      suppressed: !businessDisclosable,
      transaction_count: businessDisclosable ? business.transaction_count : null,
      gross_sales_minor: businessDisclosable ? business.gross_sales_minor : null,
      discount_minor: businessDisclosable ? business.discount_minor : null,
      refund_minor: businessDisclosable ? business.refund_minor : null,
      net_sales_ex_tax_minor: businessDisclosable ? business.net_sales_ex_tax_minor : null,
      tax_collected_minor: businessDisclosable ? business.tax_collected_minor : null,
    },
    product_demand: {
      contribution_count: productDisclosable ? productContributors.size : null,
      suppressed: !productDisclosable,
      category_mapping_coverage: !productDisclosable || productCoverage.category.count === 0
        ? null
        : productCoverage.category.total / productCoverage.category.count,
      unit_mapping_coverage: !productDisclosable || productCoverage.unit.count === 0
        ? null
        : productCoverage.unit.total / productCoverage.unit.count,
      groups: [...productGroups.values()].sort((a, b) =>
        a.category_code.localeCompare(b.category_code) ||
        a.unit_code.localeCompare(b.unit_code)),
    },
    availability: {
      contribution_count: availabilityDisclosable ? availabilityContributors.size : null,
      suppressed: !availabilityDisclosable,
      eligible_product_count: availabilityDisclosable ? availability.eligible_product_count : null,
      tracked_product_count: availabilityDisclosable ? availability.tracked_product_count : null,
      stockout_event_count: availabilityDisclosable ? availability.stockout_event_count : null,
      stock_tracking_coverage: availabilityDisclosable ? ratio(
        availability.tracked_product_count,
        availability.eligible_product_count,
      ) : null,
    },
    procurement_patterns: {
      contribution_count: procurementDisclosable ? procurementContributors.size : null,
      suppressed: !procurementDisclosable,
      purchase_order_count: procurementDisclosable ? procurement.purchase_order_count : null,
      ordered_quantity: procurementDisclosable ? procurement.ordered_quantity : null,
      received_quantity: procurementDisclosable ? procurement.received_quantity : null,
      fill_rate: procurementDisclosable ? ratio(
        Math.min(procurement.received_quantity, procurement.ordered_quantity),
        procurement.ordered_quantity,
      ) : null,
      receipt_count: procurementDisclosable ? procurement.receipt_count : null,
      lead_time_days: !procurementDisclosable || procurement.lead_time_count === 0
        ? null
        : procurement.lead_time_total / procurement.lead_time_count,
      eligible_purchase_order_count: procurementDisclosable ? procurement.eligible_purchase_order_count : null,
      digitized_purchase_order_count: procurementDisclosable ? procurement.digitized_purchase_order_count : null,
      digitisation_rate: procurementDisclosable ? ratio(
        procurement.digitized_purchase_order_count,
        procurement.eligible_purchase_order_count,
      ) : null,
    },
    operating_cost_bands: {
      contribution_count: costDisclosable ? costContributors.size : null,
      suppressed: !costDisclosable,
      groups: [...costGroups.values()].sort((a, b) =>
        a.category_code.localeCompare(b.category_code) ||
        a.amount_band.localeCompare(b.amount_band)),
    },
    digitisation_metrics: {
      contribution_count: digitisationDisclosable ? digitisationContributors.size : null,
      suppressed: !digitisationDisclosable,
      business_profile_completeness: !digitisationDisclosable || digitisation.business_profile_completeness.count === 0
        ? null
        : digitisation.business_profile_completeness.total /
          digitisation.business_profile_completeness.count,
      sales_record_completeness: !digitisationDisclosable || digitisation.sales_record_completeness.count === 0
        ? null
        : digitisation.sales_record_completeness.total /
          digitisation.sales_record_completeness.count,
      stock_tracking_coverage: !digitisationDisclosable || digitisation.stock_tracking_coverage.count === 0
        ? null
        : digitisation.stock_tracking_coverage.total /
          digitisation.stock_tracking_coverage.count,
      procurement_digitisation: !digitisationDisclosable || digitisation.procurement_digitisation.count === 0
        ? null
        : digitisation.procurement_digitisation.total /
          digitisation.procurement_digitisation.count,
      active_sales_days: !digitisationDisclosable || digitisation.active_sales_days.count === 0
        ? null
        : digitisation.active_sales_days.total /
          digitisation.active_sales_days.count,
    },
  };
}

function isDisclosable(contributors: number, transactions: number): boolean {
  return contributors >= COMMERCIAL_DISCLOSURE_THRESHOLDS.minimumContributions &&
    transactions >= COMMERCIAL_DISCLOSURE_THRESHOLDS.minimumTransactions;
}
