import '../services/analytics.dart';

enum ReportProductSort { revenue, units, profit }

List<ProductSalesRow> sortReportProducts(
  List<ProductSalesRow> products,
  ReportProductSort sort,
) {
  final List<ProductSalesRow> rows = List<ProductSalesRow>.of(products);
  rows.sort((ProductSalesRow a, ProductSalesRow b) {
    final int bySort = switch (sort) {
      ReportProductSort.revenue => b.revenueMinor.compareTo(a.revenueMinor),
      ReportProductSort.units => b.units.compareTo(a.units),
      ReportProductSort.profit => b.profitMinor.compareTo(a.profitMinor),
    };
    return bySort != 0 ? bySort : a.productName.compareTo(b.productName);
  });
  return rows;
}

double? reportProductRevenueShare(
  ProductSalesRow product,
  int totalRevenueMinor,
) =>
    totalRevenueMinor <= 0
        ? null
        : product.revenueMinor / totalRevenueMinor * 100;
