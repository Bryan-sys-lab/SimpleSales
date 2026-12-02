import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    DatabaseHelper.resetForTests();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await DatabaseHelper.openInMemoryForTests();
  });

  Future<int> addProduct(String name) =>
      DatabaseHelper.instance.upsertProduct(Product(
        name: name,
        category: 'General',
        costPrice: Money.fromMajor(60),
        sellPrice: Money.fromMajor(100),
        stockQty: 20,
        reorderLevel: 1,
        updatedAt: DateTime.now().toIso8601String(),
      ));

  Future<int> record({
    required int cashierId,
    required String cashierName,
    required int productId,
    required String method,
    List<SaleTender>? tenders,
    bool paymentVerified = true,
  }) =>
      DatabaseHelper.instance.recordSale(
        staffName: cashierName,
        staffId: cashierId,
        paymentMethod: method,
        tenders: tenders,
        paymentVerified: paymentVerified,
        items: <SaleItem>[
          SaleItem(
            saleId: 0,
            productId: productId,
            productName: 'Report test product',
            qty: 1,
            unitPrice: Money.fromMajor(100),
            unitCost: Money.fromMajor(60),
          ),
        ],
      );

  test('cashier, product, and payment filters use scoped sale ids', () async {
    final DatabaseHelper db = DatabaseHelper.instance;
    final int aminaId = await db.addStaff(
      Staff(name: 'Amina', pinHash: 'test-hash'),
    );
    final int barakaId = await db.addStaff(
      Staff(name: 'Baraka', pinHash: 'test-hash'),
    );
    final int teaId = await addProduct('Tea');
    final int coffeeId = await addProduct('Coffee');
    final int splitSaleId = await record(
      cashierId: aminaId,
      cashierName: 'Amina',
      productId: teaId,
      method: 'split',
      tenders: <SaleTender>[
        SaleTender(method: 'cash', amount: Money.fromMajor(50)),
        SaleTender(method: 'mpesa', amount: Money.fromMajor(50)),
      ],
    );
    final int mpesaSaleId = await record(
      cashierId: barakaId,
      cashierName: 'Baraka',
      productId: coffeeId,
      method: 'mpesa',
      tenders: <SaleTender>[
        SaleTender(method: 'mpesa', amount: Money.fromMajor(100)),
      ],
    );
    final int offlineMpesaSaleId = await record(
      cashierId: aminaId,
      cashierName: 'Amina',
      productId: teaId,
      method: 'mpesa',
      paymentVerified: false,
    );
    final DateTime since = DateTime.now().subtract(const Duration(days: 1));
    final DateTime until = DateTime.now().add(const Duration(days: 1));

    expect(
      await db.saleIdsForProduct(
        productId: teaId,
        since: since,
        until: until,
      ),
      <int>{splitSaleId, offlineMpesaSaleId},
    );
    expect(
      await db.saleIdsForPaymentMethod(
        method: 'cash',
        since: since,
        until: until,
      ),
      <int>{splitSaleId},
      reason: 'a split sale should match each confirmed tender used',
    );
    expect(
      await db.saleIdsForPaymentMethod(
        method: 'mpesa',
        since: since,
        until: until,
        staffId: barakaId,
      ),
      <int>{mpesaSaleId},
    );
    expect(
      await db.saleIdsForPaymentMethod(
        method: 'mpesa',
        since: since,
        until: until,
        staffId: aminaId,
      ),
      <int>{splitSaleId, offlineMpesaSaleId},
      reason: 'sales filters should retain offline unverified sales',
    );
    expect(
      await db.saleIdsForProduct(
        productId: teaId,
        since: since,
        until: until,
        staffId: barakaId,
      ),
      isEmpty,
    );

    expect(
      (await db.getReportCashiers()).map((ReportCashier row) => row.name),
      <String>['Amina', 'Baraka'],
    );
    final List<PaymentMixRow> mix = await db.salesTenderMix(
      since: since,
      until: until,
    );
    final Map<String, PaymentMixRow> byMethod = <String, PaymentMixRow>{
      for (final PaymentMixRow row in mix) row.method: row,
    };
    expect(byMethod['cash']?.salesMinor, Money.fromMajor(50).minorUnits);
    expect(byMethod['mpesa']?.salesMinor, Money.fromMajor(150).minorUnits);
  });
}
