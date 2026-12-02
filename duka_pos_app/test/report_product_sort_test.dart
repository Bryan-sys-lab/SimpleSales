import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/utils/report_product_sort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ProductSalesRow higherRevenue = ProductSalesRow(
    productId: 1,
    productName: 'Tea',
    units: 1,
    revenueMinor: 10000,
    profitMinor: 3000,
  );
  const ProductSalesRow higherUnits = ProductSalesRow(
    productId: 2,
    productName: 'Coffee',
    units: 2,
    revenueMinor: 9000,
    profitMinor: 5000,
  );

  test('sorts by revenue, units, and profit without mutating source rows', () {
    const List<ProductSalesRow> products = <ProductSalesRow>[
      higherUnits,
      higherRevenue,
    ];

    expect(
      sortReportProducts(products, ReportProductSort.revenue)
          .map((ProductSalesRow row) => row.productName),
      <String>['Tea', 'Coffee'],
    );
    expect(
      sortReportProducts(products, ReportProductSort.units)
          .map((ProductSalesRow row) => row.productName),
      <String>['Coffee', 'Tea'],
    );
    expect(
      sortReportProducts(products, ReportProductSort.profit)
          .map((ProductSalesRow row) => row.productName),
      <String>['Coffee', 'Tea'],
    );
    expect(products.first.productName, 'Coffee');
  });

  test('reports revenue contribution only with a positive denominator', () {
    expect(
      reportProductRevenueShare(higherRevenue, 20000),
      50,
    );
    expect(reportProductRevenueShare(higherRevenue, 0), isNull);
    expect(reportProductRevenueShare(higherRevenue, -1), isNull);
  });
}
