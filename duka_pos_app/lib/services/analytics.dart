import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/models.dart';
import '../models/stock_movement.dart';
import '../utils/money.dart';

/// Remote shop aggregates are authoritative only for an owner with a verified
/// identity and no local operational queue waiting to upload. A pending
/// expense, return, receipt, or stock movement can make a remote net-profit or
/// stock-derived figure stale even when the sales queue itself is empty.
bool remoteAnalyticsIsAuthoritative({
  required int? staffId,
  required bool identityVerified,
  required Map<String, int> pendingOperational,
}) {
  return staffId == null &&
      identityVerified &&
      pendingOperational.values.every((count) => count == 0);
}

/// The shapes an aggregated query returns, and the pure arithmetic that turns
/// them into something a screen can show.
///
/// Deliberately no `sqflite` import: every type here is a *result*, so the SQL
/// that produces it lives in one place (`DatabaseHelper`) and the presentation
/// that consumes it lives somewhere else, with no shared mutable state between
/// them. That also keeps this file testable without a database at all.
///
/// **Money crosses this boundary as `int` minor units, never as a `double`.**
/// The ledger stores integer cents (`sales.total`, `sale_items.unit_price`),
/// and `SUM()` over an INTEGER column is an exact integer. Widening it to a
/// `double` at the SQL boundary would reintroduce the binary-floating-point
/// drift that `utils/money.dart` exists to remove — a day's takings would stop
/// reconciling with the sum of its sales by a fraction of a cent. The
/// `Money.fromMinor` getters below are the only conversion, and they happen at
/// the presentation edge where formatting is allowed.

// ---------------------------------------------------------------------------
// Totals
// ---------------------------------------------------------------------------

/// One row: the selected ledger window reduced to report-ready totals.
///
/// Covers the dashboard's "today" figures and the analytics screen's
/// range figures without either screen ever holding a `List<Sale>`.
@immutable
class DailyTotals {
  const DailyTotals({
    required this.totalMinor,
    required this.profitMinor,
    required this.transactions,
    required this.averageMinor,
    this.expensesMinor = 0,
    this.vatMinor = 0,
    this.taxableMinor = 0,
    this.grossTotalMinor,
    this.refundsMinor = 0,
    this.refundTransactions = 0,
  });

  /// What an empty range aggregates to, rather than the NULL that `SUM`
  /// returns over no rows — so a screen can render a real zero instead of
  /// branching on a null.
  static const DailyTotals empty = DailyTotals(
    totalMinor: 0,
    profitMinor: 0,
    transactions: 0,
    averageMinor: 0,
  );

  /// Sales after refunds in the same report window. Integer minor units.
  final int totalMinor;

  /// Sales before refunds when the local ledger supplied that figure.
  final int? grossTotalMinor;

  /// Refunds issued in the same report window, including VAT.
  final int refundsMinor;

  /// Return documents issued in the same report window.
  final int refundTransactions;

  int get grossSalesMinor => grossTotalMinor ?? totalMinor + refundsMinor;

  /// `SUM(profit)`. Integer minor units.
  final int profitMinor;

  /// Cost of sold goods, derived from taxable revenue less gross profit.
  int get cogsMinor => math.max(0, taxableMinor - profitMinor);

  /// `COUNT(*)`. Distinct receipts, not distinct line items.
  final int transactions;

  /// `AVG(total)` rounded to a whole minor unit.
  ///
  /// SQLite's `AVG` is necessarily a REAL — a mean of integers is rarely an
  /// integer — so it is rounded once here and handed on as an `int`. Rounding
  /// rather than truncating keeps a basket of KSh 10.005 from reading as
  /// KSh 10.00, which is the direction that hides revenue.
  final int averageMinor;

  /// Posted operating expenses in the same range and staff scope.
  final int expensesMinor;

  /// VAT captured in the line-level tax snapshot for this window.
  final int vatMinor;

  /// VAT-exclusive taxable amount captured in the same line snapshot.
  final int taxableMinor;

  Money get total => Money.fromMinor(totalMinor);
  Money get grossSales => Money.fromMinor(grossSalesMinor);
  Money get refunds => Money.fromMinor(refundsMinor);
  Money get profit => Money.fromMinor(profitMinor);

  Money get netProfit => Money.fromMinor(profitMinor - expensesMinor);

  /// Mean basket size — "what does a typical customer spend".
  Money get averageBasket => Money.fromMinor(averageMinor);

  /// False for a range with no sales at all. Distinct from a *zero-sales day*,
  /// which has sales of KSh 0 and a positive basket average.
  bool get hasSales => transactions > 0;

  /// Profit as a percentage of takings, for display only. The division to a
  /// `double` is deliberate and terminal — a margin is a ratio, not an amount.
  double get marginPct =>
      totalMinor <= 0 ? 0 : (profitMinor / totalMinor) * 100;

  double get netMarginPct =>
      totalMinor <= 0 ? 0 : ((profitMinor - expensesMinor) / totalMinor) * 100;
}

/// The bounded online equivalent of [DailyTotals]. The local database remains
/// the first source; this is used only when a device has no local ledger for a
/// linked shop.
@immutable
class RemoteSalesSummary {
  const RemoteSalesSummary({
    required this.totals,
    required this.payments,
    this.days = const <DateBucket>[],
  });

  final DailyTotals totals;
  final List<PaymentMixRow> payments;
  final List<DateBucket> days;

  factory RemoteSalesSummary.fromJson(Map<String, dynamic> json) {
    final totals = (json['totals'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final rawPayments = json['paymentMix'] as List? ?? const <dynamic>[];
    final rawDays = json['daily'] as List? ?? const <dynamic>[];
    return RemoteSalesSummary(
      totals: DailyTotals(
        totalMinor: _intValue(totals['total']),
        profitMinor: _intValue(totals['profit']),
        expensesMinor: _intValue(totals['expensesMinor']),
        transactions: _intValue(totals['count']),
        averageMinor: _intValue(totals['count']) == 0
            ? 0
            : (_intValue(totals['total']) / _intValue(totals['count'])).round(),
        vatMinor: _intValue(totals['vatMinor']),
        taxableMinor: _intValue(totals['taxableMinor']),
      ),
      payments: rawPayments
          .whereType<Map>()
          .map((row) => PaymentMixRow(
                method: row['method'] as String? ?? 'cash',
                salesMinor: _intValue(row['sales']),
                transactions: _intValue(row['transactions']),
              ))
          .toList(),
      days: rawDays.whereType<Map>().map((row) {
        final day = row['day'] as String? ?? '';
        return DateBucket(
          day: day,
          label: DateBucket.fromDay(day).label,
          salesMinor: _intValue(row['sales']),
          profitMinor: _intValue(row['profit']),
          transactions: _intValue(row['transactions']),
        );
      }).toList(),
    );
  }
}

int _intValue(Object? value) => switch (value) {
      final int v => v,
      final double v => v.round(),
      final String v => int.tryParse(v) ?? 0,
      _ => 0,
    };

/// Values ordinary stock at its unit cost and linked cost groups at their
/// unrecovered balance. A linked group is counted once, not once per product.
int inventoryStockValueMinor({
  required Iterable<Product> products,
  required Iterable<Map<String, dynamic>> costPools,
}) {
  final activeProducts = products.where((Product product) => product.active);
  final poolsById = <int, Map<String, dynamic>>{
    for (final pool in costPools)
      if (pool['id'] is num) (pool['id'] as num).toInt(): pool,
  };
  final linkedPoolIds = activeProducts
      .map((Product product) => product.costPoolId)
      .whereType<int>()
      .toSet();
  var totalMinor = 0;
  for (final product in activeProducts) {
    if (product.costPoolId == null ||
        !poolsById.containsKey(product.costPoolId)) {
      totalMinor += product.stockValue.minorUnits;
    }
  }
  for (final poolId in linkedPoolIds) {
    final pool = poolsById[poolId];
    if (pool == null) continue;
    final invested = (pool['invested_minor'] as num?)?.toInt() ?? 0;
    final recovered = (pool['recovered_minor'] as num?)?.toInt() ?? 0;
    final writtenOff = (pool['written_off_minor'] as num?)?.toInt() ?? 0;
    totalMinor += math.max(0, invested - recovered - writtenOff);
  }
  return totalMinor;
}

// ---------------------------------------------------------------------------
// Per-product
// ---------------------------------------------------------------------------

/// One row of `topProducts`: everything sold under one product id.
@immutable
class ProductSalesRow {
  const ProductSalesRow({
    required this.productId,
    required this.productName,
    required this.units,
    required this.revenueMinor,
    required this.profitMinor,
    this.remoteId,
  });

  final int productId;
  final String? remoteId;

  /// The name carried on the sale lines, not a join against `products`.
  ///
  /// A receipt has to keep saying what the customer was actually charged for,
  /// so the line is the historical record; a rename in the catalogue must not
  /// rewrite last month's takings.
  final String productName;

  /// `SUM(qty)`. A `double` because a quantity is not money: half a bottle is
  /// a real thing and `qty` is deliberately a REAL column.
  final double units;

  /// `SUM(unit_price * qty)`. Integer minor units.
  final int revenueMinor;

  /// `SUM((unit_price - unit_cost) * qty)`. Integer minor units.
  final int profitMinor;

  Money get revenue => Money.fromMinor(revenueMinor);
  Money get profit => Money.fromMinor(profitMinor);

  double get marginPct =>
      revenueMinor <= 0 ? 0 : (profitMinor / revenueMinor) * 100;

  /// Margin as the owner reads it: whole percent, or a dash when there is no
  /// revenue to take a share of. Showing "0%" for a freebie would claim it
  /// sold at zero margin rather than that it has no margin to report.
  String get marginLabel =>
      revenueMinor <= 0 ? '—' : '${marginPct.toStringAsFixed(0)}%';
}

@immutable
class SlowMoverRow {
  const SlowMoverRow({
    required this.product,
    required this.unitsPerDay,
  });

  final Product product;
  final double unitsPerDay;
}

/// Sales coverage for products with a recorded cost. A zero cost is treated as
/// missing data, never as a genuine zero-cost product.
@immutable
class CostCoverage {
  const CostCoverage({
    required this.coveredRevenueMinor,
    required this.totalRevenueMinor,
    required this.missingCostProductNames,
  });

  static const empty = CostCoverage(
    coveredRevenueMinor: 0,
    totalRevenueMinor: 0,
    missingCostProductNames: <String>[],
  );

  final int coveredRevenueMinor;
  final int totalRevenueMinor;
  final List<String> missingCostProductNames;

  double get percentage => totalRevenueMinor <= 0
      ? 0
      : (coveredRevenueMinor / totalRevenueMinor) * 100;

  bool get hasMissingCosts => missingCostProductNames.isNotEmpty;
}

/// Drinks-specific facts projected from the same sale and product rows as the
/// universal analytics screen.  This is a view model, not a second ledger.
@immutable
class DrinksAnalyticsSnapshot {
  const DrinksAnalyticsSnapshot({
    required this.litresSold,
    required this.pourSalesMinor,
    required this.pourCostMinor,
    required this.measuredLines,
    required this.openTabs,
    required this.tanks,
    required this.wasteLitres,
    required this.wasteValueMinor,
    required this.dipVarianceLitres,
  });

  static const empty = DrinksAnalyticsSnapshot(
    litresSold: 0,
    pourSalesMinor: 0,
    pourCostMinor: 0,
    measuredLines: 0,
    openTabs: 0,
    tanks: <DrinkTankLevel>[],
    wasteLitres: 0,
    wasteValueMinor: 0,
    dipVarianceLitres: 0,
  );

  final double litresSold;
  final int pourSalesMinor;
  final int pourCostMinor;
  final int measuredLines;
  final int openTabs;
  final List<DrinkTankLevel> tanks;
  final double wasteLitres;
  final int wasteValueMinor;
  final double dipVarianceLitres;

  Money get pourSales => Money.fromMinor(pourSalesMinor);
  Money get pourCost => Money.fromMinor(pourCostMinor);
  Money get wasteValue => Money.fromMinor(wasteValueMinor);
  double get pourCostPercent =>
      pourSalesMinor <= 0 ? 0 : pourCostMinor / pourSalesMinor * 100;
  double get litresRemaining =>
      tanks.fold<double>(0, (sum, tank) => sum + tank.litresRemaining);
}

@immutable
class DrinkTankLevel {
  const DrinkTankLevel({
    required this.productId,
    required this.name,
    required this.litresRemaining,
    required this.tankCount,
    this.capacityLitres = 0,
    this.costInvestedMinor = 0,
  });

  final int productId;
  final String name;
  final double litresRemaining;
  final double tankCount;
  final double capacityLitres;
  final int costInvestedMinor;

  Money get costInvested => Money.fromMinor(costInvestedMinor);

  double get fillPercent => capacityLitres <= 0
      ? 0
      : (litresRemaining / capacityLitres).clamp(0.0, 1.0);
}

CostCoverage costCoverageFor(
  List<ProductSalesRow> sales,
  List<Product> products,
) {
  final byId = <int, Product>{
    for (final product in products)
      if (product.id != null) product.id!: product,
  };
  var total = 0;
  var covered = 0;
  for (final row in sales) {
    total += row.revenueMinor;
    final Product? product = byId[row.productId];
    if (product != null &&
        (product.costPoolId != null || product.costPrice.minorUnits > 0)) {
      covered += row.revenueMinor;
    }
  }
  final missing = products
      .where((product) =>
          product.costPoolId == null && product.costPrice.minorUnits <= 0)
      .toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return CostCoverage(
    coveredRevenueMinor: covered,
    totalRevenueMinor: total,
    missingCostProductNames: [for (final product in missing) product.name],
  );
}

@immutable
class RemoteProductReport {
  const RemoteProductReport({
    required this.products,
    this.drilldown,
    this.costCoverage,
  });

  final List<ProductSalesRow> products;
  final ProductDrilldownSnapshot? drilldown;
  final CostCoverage? costCoverage;

  factory RemoteProductReport.fromJson(Map<String, dynamic> json) {
    final rows = (json['products'] as List? ?? const <dynamic>[])
        .whereType<Map>()
        .map((row) => ProductSalesRow(
              productId: -1,
              remoteId: row['product_id'] as String?,
              productName: row['product_name'] as String? ?? 'Unnamed product',
              units: _numberValue(row['units']),
              revenueMinor: _intValue(row['net_sales']),
              profitMinor: _intValue(row['gross_profit']),
            ))
        .toList();
    final productId = json['products'] is List &&
            (json['products'] as List).isNotEmpty
        ? (((json['products'] as List).first as Map?)?['product_id']) as String?
        : null;
    final rawCoverage = json['costCoverage'];
    final coverage = rawCoverage is Map
        ? CostCoverage(
            coveredRevenueMinor: _intValue(rawCoverage['coveredRevenueMinor']),
            totalRevenueMinor: _intValue(rawCoverage['totalRevenueMinor']),
            missingCostProductNames:
                (rawCoverage['missingCostProductNames'] as List? ?? const [])
                    .whereType<String>()
                    .toList(),
          )
        : null;
    if (productId == null ||
        json['staff'] is! List ||
        json['payments'] is! List) {
      return RemoteProductReport(products: rows, costCoverage: coverage);
    }
    final product = rows.first;
    return RemoteProductReport(
      products: rows,
      costCoverage: coverage,
      drilldown: ProductDrilldownSnapshot(
        product: product,
        catalogueProduct: null,
        totals: DailyTotals(
          totalMinor: product.revenueMinor,
          profitMinor: product.profitMinor,
          transactions: _intValue(
              ((json['products'] as List).first as Map?)?['transactions']),
          averageMinor: 0,
        ),
        staff: (json['staff'] as List)
            .whereType<Map>()
            .map((row) => (
                  name: row['staff_name'] as String? ?? 'Unknown staff',
                  transactions: _intValue(row['transactions']),
                  revenueMinor: _intValue(row['net_sales']),
                ))
            .toList(),
        payments: (json['payments'] as List)
            .whereType<Map>()
            .map((row) => PaymentMixRow(
                  method: row['payment_method'] as String? ?? 'cash',
                  salesMinor: _intValue(row['net_sales']),
                  transactions: _intValue(row['transactions']),
                ))
            .toList(),
        hourly: (json['hourly'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => ProductHourRow(
                  hour: _intValue(row['hour']),
                  units: _numberValue(row['units']),
                  salesMinor: _intValue(row['net_sales']),
                  transactions: _intValue(row['transactions']),
                ))
            .toList(),
        daily: (json['daily'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) {
          final day = row['day'] as String? ?? '';
          return DateBucket(
            day: day,
            label: DateBucket.fromDay(day).label,
            salesMinor: _intValue(row['net_sales']),
            profitMinor: _intValue(row['gross_profit']),
            transactions: _intValue(row['transactions']),
          );
        }).toList(),
        records: (json['records'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => ProductTransactionRow(
                  saleId: row['sale_id']?.toString() ?? '',
                  createdAt: row['created_at']?.toString() ?? '',
                  staffName: row['staff_name'] as String? ?? 'Unknown staff',
                  paymentMethod: row['payment_method'] as String? ?? 'cash',
                  saleTotalMinor: _intValue(row['sale_total']),
                  productSalesMinor: _intValue(row['product_sales']),
                ))
            .toList(),
        boughtTogether: (json['companions'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => ProductCompanionRow(
                  productId: -1,
                  productName:
                      row['product_name'] as String? ?? 'Unknown product',
                  baskets: _intValue(row['baskets']),
                  units: _numberValue(row['units']),
                ))
            .toList(),
        stockTimeline: (json['stockTimeline'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => StockMovement.fromMap(
                  Map<String, dynamic>.from(row),
                ))
            .toList(),
      ),
    );
  }
}

double _numberValue(Object? value) => switch (value) {
      final num v => v.toDouble(),
      final String v => double.tryParse(v) ?? 0,
      _ => 0,
    };

/// The product-level view behind the analytics drill-down.  It deliberately
/// keeps the first slice small: the same exact aggregates used by the product
/// list, plus the people and tenders that explain them.
@immutable
class ProductDrilldownSnapshot {
  const ProductDrilldownSnapshot({
    required this.product,
    required this.totals,
    required this.staff,
    this.catalogueProduct,
    required this.payments,
    this.hourly = const <ProductHourRow>[],
    this.daily = const <DateBucket>[],
    this.records = const <ProductTransactionRow>[],
    this.boughtTogether = const <ProductCompanionRow>[],
    this.stockTimeline = const <StockMovement>[],
    this.priceHistory = const <ProductPricePoint>[],
  });

  final ProductSalesRow product;
  final Product? catalogueProduct;
  final DailyTotals totals;
  final List<({String name, int transactions, int revenueMinor})> staff;
  final List<PaymentMixRow> payments;
  final List<ProductHourRow> hourly;
  final List<DateBucket> daily;
  final List<ProductTransactionRow> records;
  final List<ProductCompanionRow> boughtTogether;
  final List<StockMovement> stockTimeline;
  final List<ProductPricePoint> priceHistory;
}

@immutable
class ProductPricePoint {
  const ProductPricePoint({
    required this.recordedAt,
    required this.costPriceMinor,
    required this.sellPriceMinor,
    this.reason,
  });

  final String recordedAt;
  final int costPriceMinor;
  final int sellPriceMinor;
  final String? reason;
}

@immutable
class ProductCompanionRow {
  const ProductCompanionRow({
    required this.productId,
    required this.productName,
    required this.baskets,
    required this.units,
  });

  final int productId;
  final String productName;
  final int baskets;
  final double units;
}

@immutable
class ProductHourRow {
  const ProductHourRow({
    required this.hour,
    required this.units,
    required this.salesMinor,
    required this.transactions,
  });

  final int hour;
  final double units;
  final int salesMinor;
  final int transactions;

  Money get sales => Money.fromMinor(salesMinor);
}

@immutable
class ProductTransactionRow {
  const ProductTransactionRow({
    required this.saleId,
    required this.createdAt,
    required this.staffName,
    required this.paymentMethod,
    required this.saleTotalMinor,
    required this.productSalesMinor,
  });

  final String saleId;
  final String createdAt;
  final String staffName;
  final String paymentMethod;
  final int saleTotalMinor;
  final int productSalesMinor;

  Money get saleTotal => Money.fromMinor(saleTotalMinor);
  Money get productSales => Money.fromMinor(productSalesMinor);
}

// ---------------------------------------------------------------------------
// Buckets
// ---------------------------------------------------------------------------

/// `salesByHour`: one of twenty-four slots for a single day.
@immutable
class TimeBucket {
  const TimeBucket({
    required this.hour,
    required this.salesMinor,
    required this.profitMinor,
    required this.transactions,
  });

  final int hour;
  final int salesMinor;
  final int profitMinor;
  final int transactions;

  Money get sales => Money.fromMinor(salesMinor);
  Money get profit => Money.fromMinor(profitMinor);

  /// "9am", "14:00" — the axis label. 24-hour past midday because a shift that
  /// runs to midnight is ambiguous in 12-hour form and a staffing decision
  /// depends on getting it right.
  String get hourLabel {
    if (hour == 0) return '12am';
    if (hour < 12) return '${hour}am';
    if (hour == 12) return '12pm';
    return '${hour - 12}pm';
  }
}

/// `salesByDay`: one calendar day. `day` is the raw `YYYY-MM-DD` SQLite key,
/// which sorts correctly and parses without guessing; [label] is for humans.
@immutable
class DateBucket {
  const DateBucket({
    required this.day,
    required this.label,
    required this.salesMinor,
    required this.profitMinor,
    required this.transactions,
  });

  final String day;
  final String label;
  final int salesMinor;
  final int profitMinor;
  final int transactions;

  Money get sales => Money.fromMinor(salesMinor);
  Money get profit => Money.fromMinor(profitMinor);

  bool get hasSales => transactions > 0;

  DateTime get date => DateTime.parse(day);

  /// The same day rendered as a chart axis label.
  factory DateBucket.fromDay(String day) {
    final parsed = DateTime.tryParse(day);
    return DateBucket(
      day: day,
      label: parsed == null ? day : DateFormat('d MMM').format(parsed),
      salesMinor: 0,
      profitMinor: 0,
      transactions: 0,
    );
  }
}

/// `salesByPaymentMethod`: one row per tender type.
@immutable
class PaymentMixRow {
  const PaymentMixRow({
    required this.method,
    required this.salesMinor,
    required this.transactions,
  });

  /// The `sales.payment_method` wire value — 'cash', 'mpesa', 'card', …
  final String method;
  final int salesMinor;
  final int transactions;

  Money get sales => Money.fromMinor(salesMinor);

  /// The label for this tender type, localized when [l10n] is provided.
  String label({AppLocalizations? l10n}) => switch (method) {
        'cash' => l10n?.analyticsPaymentMethodCash ?? 'Cash',
        'mpesa' => l10n?.analyticsPaymentMethodMpesa ?? 'M-Pesa',
        'mobile_money_manual' =>
          l10n?.analyticsPaymentMethodMobileMoney ?? 'Mobile money',
        'card' => l10n?.analyticsPaymentMethodCard ?? 'Card',
        'bank_transfer' =>
          l10n?.analyticsPaymentMethodBankTransfer ?? 'Bank transfer',
        'split' => l10n?.reportsSplitPayment ?? 'Split payment',
        _ => method,
      };

  /// Share of takings, 0–100. Zero rather than a NaN when nothing was taken.
  double sharePct(int rangeTotalMinor) =>
      rangeTotalMinor <= 0 ? 0 : (salesMinor / rangeTotalMinor) * 100;
}

@immutable
class ReportCashier {
  const ReportCashier({
    required this.staffId,
    required this.name,
  });

  final int staffId;
  final String name;
}

// ---------------------------------------------------------------------------
// Attention
// ---------------------------------------------------------------------------

/// The four things that quietly derail a seller's day, counted.
///
/// Grouped into one value so a screen can decide "is there anything to say?"
/// with a single [isEmpty] check instead of four, and so the zero case is
/// representable rather than being four separate nulls.
@immutable
class AttentionSummary {
  const AttentionSummary({
    required this.pendingEtims,
    required this.rejectedEtims,
    required this.openImportProblems,
    required this.unverifiedPayments,
  });

  static const AttentionSummary empty = AttentionSummary(
    pendingEtims: 0,
    rejectedEtims: 0,
    openImportProblems: 0,
    unverifiedPayments: 0,
  );

  /// Sales recorded locally that KRA has not issued a receipt for yet.
  final int pendingEtims;

  /// KRA has refused and will refuse again until the shop's configuration is
  /// fixed. Distinct from [pendingEtims]: retrying these achieves nothing.
  final int rejectedEtims;

  /// Spreadsheet rows that could not be written and still need re-importing.
  final int openImportProblems;

  /// Sales taken on an offline "Paid" tap whose money has never been matched
  /// to a provider receipt.
  final int unverifiedPayments;

  int get total =>
      pendingEtims + rejectedEtims + openImportProblems + unverifiedPayments;

  bool get isEmpty => total == 0;
}

// ---------------------------------------------------------------------------
// Pure helpers
// ---------------------------------------------------------------------------

/// A `staff_id` that matches no row in `staff`.
///
/// The value used when a cashier's own id cannot be resolved. `null` is NOT
/// used for that: every scoped query treats null as "no filter", so an
/// unresolved cashier would otherwise read the whole shop's takings as their
/// own. `-1` matches nobody, which is the safe answer — an unresolved session
/// sees nothing rather than everything.
///
/// One definition, because the rule is one rule: the id is a query argument,
/// so the places that choose it — `AppState.analyticsStaffId` and the
/// dashboard's own-scoping through [staffIdForCashierOrNobody] — cannot drift
/// into disagreeing about what "unresolved" costs.
const int kUnmatchedStaffId = -1;

/// The `staff.id` a cashier's name resolves to, or null when it resolves to
/// nothing usable.
///
/// The ledger's scoping column is `staff_id`, never `staff_name`: the name is
/// mutable, unindexed, and rewritten wholesale to "Deleted cashier" when a
/// cashier is removed, so scoping by it both scans the table and collapses
/// every former cashier into one bucket.
///
/// Returns null rather than guessing when the name is ambiguous, because an
/// over-broad filter silently under-reports a person's takings, and
/// under-reporting someone's pay is worse than showing nothing.
int? staffIdForCashier(Iterable<Staff> staff, String? name) {
  final wanted = name?.trim() ?? '';
  if (wanted.isEmpty) return null;
  final matches = staff.where((s) => s.name == wanted).toList();
  if (matches.length != 1) return null;
  return matches.first.id;
}

/// The id a cashier's own figures are scoped by, resolving their name.
///
/// The only place `staffIdForCashier`'s null is translated into
/// [kUnmatchedStaffId], and it has to be somewhere: the null it returns means
/// "I could not work out who this is", while the null a scoped query accepts
/// means "every row in the shop". Handing one straight to the other is how a
/// cashier with an unresolvable name ends up reading the whole shop's takings
/// as their own — which is the opposite of what the null was for.
///
/// So an unresolved cashier sees nothing: figures they did not take are not
/// theirs, and showing them a shop total is the worse of the two errors.
int staffIdForCashierOrNobody(Iterable<Staff> staff, String? name) =>
    staffIdForCashier(staff, name) ?? kUnmatchedStaffId;

/// The id a signed-in person's OWN figures are scoped by.
///
/// The session's own id comes first, because `signInAsStaff` carries the local
/// staff row's id — the same id the ledger's `staff_id` column holds — so it
/// is the authoritative answer wherever the session has one. The name lookup
/// is the fallback, for a session restored from a backup that has a name and
/// no id, and it goes through [staffIdForCashierOrNobody] so its "unresolved"
/// still reads as nobody.
///
/// Never null. Null is the one answer a session's own figures must not get,
/// because every scoped query reads it as "every row in the shop".
int ownStaffId({
  required int? sessionStaffId,
  required Iterable<Staff> staff,
  required String? staffName,
}) =>
    sessionStaffId ?? staffIdForCashierOrNobody(staff, staffName);

/// The hour with the most takings, or null when the day has no sales.
///
/// Zero is not a peak: a day where nothing sold must not report "12am was
/// your busiest hour", so ties at zero are treated as no answer.
TimeBucket? busiestHour(List<TimeBucket> buckets) {
  TimeBucket? best;
  for (final bucket in buckets) {
    if (bucket.salesMinor <= 0) continue;
    if (best == null || bucket.salesMinor > best.salesMinor) best = bucket;
  }
  return best;
}

/// Collapses [buckets] to at most [maxBars] by summing consecutive days.
///
/// A ninety-day range is ninety bars wide, which at a phone's width is a
/// grey smear with no readable axis. Merging keeps the *shape* honest — the
/// bar still totals exactly the takings of the days inside it — instead of
/// sampling or silently dropping the middle, either of which would show a
/// trend the ledger does not have.
List<DateBucket> mergeDateBuckets(List<DateBucket> buckets, int maxBars) {
  if (maxBars <= 0 || buckets.length <= maxBars) return buckets;
  final size = (buckets.length / maxBars).ceil();
  final merged = <DateBucket>[];
  for (var start = 0; start < buckets.length; start += size) {
    final end = math.min(start + size, buckets.length);
    final slice = buckets.sublist(start, end);
    var sales = 0;
    var profit = 0;
    var count = 0;
    for (final bucket in slice) {
      sales += bucket.salesMinor;
      profit += bucket.profitMinor;
      count += bucket.transactions;
    }
    merged.add(DateBucket(
      day: slice.first.day,
      label: slice.length == 1
          ? slice.first.label
          : mergedRangeLabel(slice.first, slice.last),
      salesMinor: sales,
      profitMinor: profit,
      transactions: count,
    ));
  }
  return merged;
}

/// The label for a merged range: "12–13 Oct".
///
/// The long form — "12 Oct – 13 Oct" — is twice the width an axis label gets
/// on a phone, and it reads like a single day with a dash in the middle of
/// it. The short form names the two days and the month once.
///
/// A range that crosses a month keeps the long form: "28–2 Nov" would put
/// November next to the twenty-eighth, and the month the axis says is the
/// month the eye believes.
String mergedRangeLabel(DateBucket first, DateBucket last) {
  final DateTime? a = DateTime.tryParse(first.day);
  final DateTime? b = DateTime.tryParse(last.day);
  if (a == null || b == null || a.year != b.year || a.month != b.month) {
    return '${first.label} – ${last.label}';
  }
  final int space = last.label.indexOf(' ');
  if (space < 0) return '${a.day}–${b.day}';
  return '${a.day}–${b.day} ${last.label.substring(space + 1)}';
}

/// The spoken equivalent of a bar chart.
///
/// A painted chart is invisible to a screen reader — it is a canvas of coloured
/// rectangles with no text nodes — so the same figures are handed to
/// `Semantics` as a sentence. This is the whole accessible equivalent, which
/// is why it names the peak and the range rather than just the numbers.
String describeDailyBuckets(String title, List<DateBucket> buckets) {
  if (buckets.isEmpty) return '$title. No sales in this period.';
  var total = 0;
  var salesDays = 0;
  DateBucket? best;
  for (final bucket in buckets) {
    total += bucket.salesMinor;
    if (bucket.transactions > 0) salesDays++;
    if (bucket.transactions > 0 &&
        (best == null || bucket.salesMinor > best.salesMinor)) {
      best = bucket;
    }
  }
  final parts = <String>[
    '$title.',
    'Total ${formatMoney(Money.fromMinor(total))} over ${buckets.length} '
        '${buckets.length == 1 ? 'day' : 'days'}, with sales on $salesDays of them.',
  ];
  if (best != null) {
    parts.add(
        'Best day ${best.label} at ${formatMoney(Money.fromMinor(best.salesMinor))}.');
  }
  return parts.join(' ');
}

/// The spoken equivalent of the payment mix.
String describePaymentMix(
    List<PaymentMixRow> rows, int rangeTotalMinor, AppLocalizations l10n) {
  if (rows.isEmpty) return 'Payment methods. Nothing taken in this period.';
  final head = rows
      .map((row) =>
          '${row.label(l10n: l10n)} ${formatMoney(Money.fromMinor(row.salesMinor))} '
          'across ${row.transactions} ${row.transactions == 1 ? 'sale' : 'sales'}, '
          '${row.sharePct(rangeTotalMinor).toStringAsFixed(0)} percent')
      .join('; ');
  return 'Payment methods. $head.';
}
