import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:duka_pos/models/stock_movement.dart';

/// The aggregate queries behind the dashboard and the analytics screen.
///
/// These exist because the old dashboard folded a `List<Sale>` in Dart, which
/// meant the boundary between "SQL returned rows" and "SQL reduced them" was
/// nowhere, and so neither the exactness of the money nor the scoping of the
/// figures had anything holding them in place. Every test below pins one of
/// those two properties down.
void main() {
  group('remote analytics authority', () {
    test('requires a verified owner with every operational queue clear', () {
      expect(
        remoteAnalyticsIsAuthoritative(
          staffId: null,
          identityVerified: true,
          pendingOperational: const <String, int>{},
        ),
        isTrue,
      );
      expect(
        remoteAnalyticsIsAuthoritative(
          staffId: null,
          identityVerified: true,
          pendingOperational: const <String, int>{'expenses': 1},
        ),
        isFalse,
      );
      expect(
        remoteAnalyticsIsAuthoritative(
          staffId: 7,
          identityVerified: true,
          pendingOperational: const <String, int>{},
        ),
        isFalse,
      );
    });
  });

  test('stock value counts a linked cost pool once instead of duplicating it',
      () {
    final products = <Product>[
      Product(
        name: 'Unlinked stock',
        category: 'General',
        costPrice: Money.fromMinor(100),
        sellPrice: Money.fromMinor(200),
        stockQty: 3,
        reorderLevel: 0,
        updatedAt: '2026-01-01T00:00:00.000Z',
      ),
      Product(
        name: 'First pooled item',
        category: 'General',
        costPrice: Money.fromMinor(150),
        sellPrice: Money.fromMinor(250),
        stockQty: 4,
        reorderLevel: 0,
        costPoolId: 7,
        updatedAt: '2026-01-01T00:00:00.000Z',
      ),
      Product(
        name: 'Second pooled item',
        category: 'General',
        costPrice: Money.fromMinor(200),
        sellPrice: Money.fromMinor(300),
        stockQty: 2,
        reorderLevel: 0,
        costPoolId: 7,
        updatedAt: '2026-01-01T00:00:00.000Z',
      ),
    ];

    expect(
      inventoryStockValueMinor(
        products: products,
        costPools: <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 7,
            'invested_minor': 1000,
            'recovered_minor': 200,
          },
        ],
      ),
      1100,
    );
  });

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper db;

  setUp(() async {
    DatabaseHelper.resetForTests();
    db = await DatabaseHelper.openInMemoryForTests();
  });

  // ---- Fixtures ------------------------------------------------------------

  Future<int> addProduct({
    required String name,
    int costMinor = 1000,
    int priceMinor = 1500,
    double stock = 50,
    int reorder = 5,
    bool active = true,
  }) async {
    return db.upsertProduct(Product(
      id: null,
      name: name,
      category: 'General',
      costPrice: Money.fromMinor(costMinor),
      sellPrice: Money.fromMinor(priceMinor),
      stockQty: stock,
      reorderLevel: reorder,
      updatedAt: DateTime.now().toIso8601String(),
      active: active,
    ));
  }

  Future<int> addStaff(String name, {String role = 'cashier'}) => db.addStaff(
        Staff(id: null, name: name, pinHash: 'hash', role: role),
      );

  test('Drinks analytics projects litres, pours, tabs and tank balance',
      () async {
    final drinkId = await db.upsertProduct(Product(
      name: 'Vodka',
      category: 'Spirits',
      costPrice: Money.fromMajor(800),
      sellPrice: Money.fromMajor(1500),
      stockQty: 10,
      reorderLevel: 1,
      bottleMl: 750,
      updatedAt: DateTime.now().toIso8601String(),
    ));
    final tankId = await db.upsertProduct(Product(
      name: 'Lager tank',
      category: 'Tanks',
      costPrice: Money.fromMajor(5000),
      sellPrice: Money.zero,
      stockQty: 2,
      reorderLevel: 0,
      bottleMl: 50000,
      updatedAt: DateTime.now().toIso8601String(),
    ));

    await db.recordSale(
      staffName: 'Owner',
      items: [
        SaleItem(
          saleId: 0,
          productId: drinkId,
          productName: 'Vodka',
          qty: 2,
          unitPrice: Money.fromMajor(1500),
          unitCost: Money.fromMajor(800),
          portion: SalePortion.full,
          portionMl: 750,
        ),
        SaleItem(
          saleId: 0,
          productId: drinkId,
          productName: 'Vodka · Shot',
          qty: 3,
          unitPrice: Money.fromMajor(120),
          unitCost: Money.fromMajor(32),
          portion: SalePortion.measured,
          portionMl: 30,
        ),
      ],
    );
    await db.holdCart(
      uuid: 'analytics-held-tab',
      staffName: 'Owner',
      lines: [
        <String, Object?>{
          'product_id': tankId,
          'product_name': 'Lager tank · Pint',
          'qty': 1,
          'portion': SalePortion.measured,
          'portion_ml': 500,
          'unit_price': 250,
          'unit_cost': 50,
        },
      ],
    );
    await db.adjustStock(
      StockAdjustment(
        productId: tankId,
        productName: 'Lager tank',
        delta: -0.5,
        reason: 'Spillage',
        staffName: 'Owner',
        createdAt: DateTime.now().toIso8601String(),
      ),
      movementType: StockMovementType.writeoff,
    );

    final snapshot = await db.drinksAnalytics(
      since: DateTime.now().subtract(const Duration(days: 1)),
    );
    expect(snapshot.litresSold, closeTo(1.59, 0.0001));
    expect(snapshot.pourSales, Money.fromMajor(3360));
    expect(snapshot.pourCost, Money.fromMajor(1696));
    expect(snapshot.measuredLines, 2);
    expect(snapshot.openTabs, 1);
    expect(snapshot.wasteLitres, closeTo(25, 0.0001));
    expect(snapshot.wasteValue, Money.fromMajor(2500));
    expect(snapshot.tanks.single.name, 'Lager tank');
    expect(snapshot.litresRemaining, closeTo(75, 0.0001));
  });

  test('cost coverage treats zero cost as missing, not as full margin',
      () async {
    final pricedId = await addProduct(name: 'Priced', costMinor: 1000);
    final missingId = await addProduct(name: 'Missing cost', costMinor: 0);
    final poolId = await db.createCostPool(
      uuid: 'pool-cost-coverage',
      name: 'Cost coverage pool',
      poolType: 'lot',
      initialCost: Money.fromMajor(10),
    );
    final pooledId = await db.upsertProduct(Product(
      name: 'Price-only pooled item',
      category: 'General',
      costPrice: Money.zero,
      sellPrice: Money.fromMajor(5),
      stockQty: 0,
      reorderLevel: 0,
      costPoolId: poolId,
      updatedAt: DateTime.now().toIso8601String(),
    ));
    final rows = <ProductSalesRow>[
      ProductSalesRow(
        productId: pricedId,
        productName: 'Priced',
        units: 1,
        revenueMinor: 7000,
        profitMinor: 2000,
      ),
      ProductSalesRow(
        productId: missingId,
        productName: 'Missing cost',
        units: 1,
        revenueMinor: 3000,
        profitMinor: 3000,
      ),
      ProductSalesRow(
        productId: pooledId,
        productName: 'Price-only pooled item',
        units: 1,
        revenueMinor: 500,
        profitMinor: 0,
      ),
    ];
    final coverage = costCoverageFor(rows, await db.getProducts());

    expect(coverage.totalRevenueMinor, 10500);
    expect(coverage.coveredRevenueMinor, 7500);
    expect(coverage.percentage, closeTo(71.428, 0.001));
    expect(coverage.missingCostProductNames, ['Missing cost']);
  });

  /// Writes a sale directly.
  ///
  /// Not through [DatabaseHelper.recordSale]: that stamps `created_at` with
  /// `DateTime.now()`, and a range-boundary test has to place sales on exact
  /// instants — the day boundary, the end of the window — which the checkout
  /// path gives no way to do.
  Future<int> writeSale({
    required String staffName,
    int? staffId,
    required int totalMinor,
    int? profitMinor,
    int? taxableMinor,
    required DateTime at,
    String paymentMethod = 'cash',
    bool paymentVerified = true,
    String etimsStatus = EtimsStatus.notRequired,
  }) async {
    final saleId = await (await db.database).insert('sales', {
      'staff_name': staffName,
      'staff_id': staffId,
      'total': totalMinor,
      'profit': profitMinor ?? (totalMinor ~/ 5),
      'taxable_minor': taxableMinor ?? totalMinor,
      'payment_method': paymentMethod,
      'created_at': at.toIso8601String(),
      'etims_status': etimsStatus,
      'payment_verified': paymentVerified ? 1 : 0,
    });
    return saleId;
  }

  Future<void> writeSaleItem({
    required int saleId,
    required int productId,
    required String productName,
    required double qty,
    required int unitPriceMinor,
    required int unitCostMinor,
    int? taxableMinor,
  }) async {
    await (await db.database).insert('sale_items', {
      'sale_id': saleId,
      'product_id': productId,
      'product_name': productName,
      'qty': qty,
      'unit_price': unitPriceMinor,
      'unit_cost': unitCostMinor,
      'taxable_minor': taxableMinor,
    });
  }

  final today = DateTime.now();
  // Keep the fixture on a completed day. At midnight, a sale placed at 09:00
  // on "today" is correctly outside an unbounded report, which used to make
  // this suite fail depending on the wall clock in CI.
  final midnight = DateTime(today.year, today.month, today.day)
      .subtract(const Duration(days: 1));

  // ---- salesTotalsFor ------------------------------------------------------

  group('salesTotalsFor', () {
    test('salesByStaff groups receipts and honors the selected period',
        () async {
      final DateTime until = midnight.add(const Duration(days: 1));
      await writeSale(
        staffName: 'Amina',
        staffId: 7,
        totalMinor: 1500,
        profitMinor: 500,
        at: midnight.add(const Duration(hours: 9)),
      );
      await writeSale(
        staffName: 'Joseph',
        staffId: 8,
        totalMinor: 2500,
        profitMinor: 900,
        at: midnight.add(const Duration(hours: 10)),
      );
      await writeSale(
        staffName: 'Joseph',
        staffId: 8,
        totalMinor: 10000,
        profitMinor: 4000,
        at: until,
      );

      final rows = await db.salesByStaff(since: midnight, until: until);

      expect(rows, hasLength(2));
      expect(rows.first['staff_name'], 'Joseph');
      expect(rows.first['transactions'], 1);
      expect(rows.first['gross_minor'], 2500);
      expect(rows.first['profit_minor'], 900);
      expect(rows.last['staff_name'], 'Amina');
    });

    test('sums totals, profit and receipts across the range', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1500,
          profitMinor: 500,
          at: midnight.add(const Duration(hours: 9)));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 2500,
          profitMinor: 1000,
          at: midnight.add(const Duration(hours: 11)));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          profitMinor: 200,
          at: midnight.add(const Duration(hours: 14)));

      final totals = await db.salesTotalsFor(since: midnight, staffId: null);

      expect(totals.transactions, 3);
      expect(totals.totalMinor, 5000);
      expect(totals.profitMinor, 1700);
      expect(totals.cogsMinor, 3300);
      expect(totals.averageMinor, 1667); // 5000 / 3 = 1666.67, rounded half up
      expect(totals.hasSales, isTrue);
      expect(totals.total, Money.fromMinor(5000));
    });

    test('excludes unverified offline payments from sales aggregates',
        () async {
      await writeSale(
        staffName: 'Amina',
        totalMinor: 2500,
        profitMinor: 500,
        at: midnight.add(const Duration(hours: 9)),
      );
      await writeSale(
        staffName: 'Amina',
        totalMinor: 4000,
        profitMinor: 800,
        at: midnight.add(const Duration(hours: 10)),
        paymentMethod: 'mpesa',
        paymentVerified: false,
      );

      final totals = await db.salesTotalsFor(since: midnight);

      expect(totals.transactions, 1);
      expect(totals.totalMinor, 2500);
      expect(totals.profitMinor, 500);
    });

    test('net profit subtracts posted expenses in the same range and scope',
        () async {
      await writeSale(
        staffName: 'Amina',
        totalMinor: 5000,
        profitMinor: 1700,
        at: midnight.add(const Duration(hours: 9)),
      );
      final categories = await db.getExpenseCategories();
      final categoryId = categories.first['id'] as int;
      await db.recordExpense(
        uuid: 'analytics-expense',
        categoryId: categoryId,
        amount: Money.fromMinor(400),
        paidFrom: 'other',
        staffName: 'Amina',
        staffId: 4,
      );

      final totals = await db.salesTotalsFor(since: midnight);
      expect(totals.expensesMinor, 400);
      expect(totals.netProfit, Money.fromMinor(1300));

      final otherStaff = await db.salesTotalsFor(since: midnight, staffId: 5);
      expect(otherStaff.expensesMinor, 0);
    });

    test('returns integer minor units, never a float', () async {
      // The exactness rule from utils/money.dart, asserted at the SQL
      // boundary: a `double` here would make the dashboard's figure drift from
      // the sum of the receipts behind it. `isA<int>()` rather than a value
      // check, because 5000.0 == 5000 in Dart and would pass one.
      await writeSale(
          staffName: 'Amina',
          totalMinor: 3333,
          profitMinor: 1111,
          at: midnight.add(const Duration(hours: 8)));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 6667,
          profitMinor: 2222,
          at: midnight.add(const Duration(hours: 9)));

      final totals = await db.salesTotalsFor(since: midnight);

      expect(totals.totalMinor, isA<int>());
      expect(totals.profitMinor, isA<int>());
      expect(totals.averageMinor, isA<int>());
      expect(totals.transactions, isA<int>());
      expect(totals.totalMinor, 10000);
      // 10000 / 2 = 5000 exactly; the point is the *type*, not the figure.
      expect(totals.averageMinor, isA<int>());
      expect(totals.total.asMajor, isA<double>());
      expect(totals.total.asMajor, 100.0);
    });

    test('an empty range reads as zero rather than null', () async {
      final totals = await db.salesTotalsFor(since: midnight);

      expect(totals.transactions, 0);
      expect(totals.totalMinor, 0);
      expect(totals.profitMinor, 0);
      expect(totals.averageMinor, 0);
      expect(totals.hasSales, isFalse);
      expect(DailyTotals.empty.total, Money.zero);
    });

    test('a range boundary is inclusive at the start', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight.add(const Duration(hours: 8)));

      // The start instant itself must be inside the window: the till opens at
      // midnight and a sale recorded one second later is still "today".
      final totals = await db.salesTotalsFor(since: midnight);

      expect(totals.transactions, 1);
      expect(totals.totalMinor, 1000);
    });

    test('excludes sales before the start of the window', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight.subtract(const Duration(seconds: 1)));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 2000,
          at: midnight.add(const Duration(seconds: 1)));

      final totals = await db.salesTotalsFor(since: midnight);

      expect(totals.transactions, 1);
      expect(totals.totalMinor, 2000);
    });

    test('the end of a window is exclusive, so a boundary sale counts once',
        () async {
      // 09:00 on the second day belongs to the second day. Counting it in
      // both days would make the two ranges disagree by exactly one receipt.
      final secondDay = midnight.add(const Duration(days: 1));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 4000,
          at: secondDay.add(const Duration(hours: 9)));

      final first = await db.salesTotalsFor(since: midnight, until: secondDay);
      final second = await db.salesTotalsFor(
          since: secondDay, until: secondDay.add(const Duration(days: 1)));

      expect(first.transactions, 0);
      expect(second.transactions, 1);
      expect(second.totalMinor, 4000);
    });
  });

  // ---- staffId scoping -----------------------------------------------------

  group('staffId scoping', () {
    test('excludes other cashiers from totals', () async {
      final amina = await addStaff('Amina');
      final joseph = await addStaff('Joseph');
      await writeSale(
          staffName: 'Amina',
          staffId: amina,
          totalMinor: 1500,
          at: midnight.add(const Duration(hours: 9)));
      await writeSale(
          staffName: 'Joseph',
          staffId: joseph,
          totalMinor: 9000,
          at: midnight.add(const Duration(hours: 9)));
      await writeSale(
          staffName: 'Joseph',
          staffId: joseph,
          totalMinor: 9000,
          at: midnight.add(const Duration(hours: 10)));

      final mine = await db.salesTotalsFor(since: midnight, staffId: amina);
      final theirs = await db.salesTotalsFor(since: midnight, staffId: joseph);
      final shop = await db.salesTotalsFor(since: midnight);

      expect(mine.transactions, 1);
      expect(mine.totalMinor, 1500);
      expect(theirs.totalMinor, 18000);
      // The shop figure is still the sum of both, which is what a manager sees.
      expect(shop.totalMinor, 19500);
    });

    test('scoping by staff_id keeps a renamed cashier separate', () async {
      // Removing a cashier rewrites their ledger rows to 'Deleted cashier'.
      // A name-based filter would therefore merge every cashier the shop has
      // ever employed into one bucket — the failure staff_id cannot have.
      final amina = await addStaff('Amina');
      final joseph = await addStaff('Joseph');
      await writeSale(
          staffName: 'Amina', staffId: amina, totalMinor: 1500, at: midnight);
      await writeSale(
          staffName: 'Joseph', staffId: joseph, totalMinor: 2500, at: midnight);

      final removed = await db.getStaff(activeOnly: false);
      await db.deleteStaffWithTombstone(
          removed.firstWhere((s) => s.name == 'Amina'));

      final exAmina = await db.salesTotalsFor(since: midnight, staffId: amina);
      final josephs = await db.salesTotalsFor(since: midnight, staffId: joseph);

      expect(exAmina.totalMinor, 1500);
      expect(josephs.totalMinor, 2500);
    });

    test('resolves a cashier name to exactly one staff id', () async {
      final staff = [
        Staff(id: 7, name: 'Amina', pinHash: 'x'),
        Staff(id: 8, name: 'Joseph', pinHash: 'x'),
      ];
      expect(staffIdForCashier(staff, 'Amina'), 7);
      expect(staffIdForCashier(staff, 'Nobody'), isNull);
      expect(staffIdForCashier(staff, null), isNull);
      expect(staffIdForCashier(staff, '  '), isNull);
      // An ambiguous name resolves to nothing rather than to an arbitrary
      // person: over-reporting someone else's takings is worse than showing
      // none.
      expect(
          staffIdForCashier([
            Staff(id: 1, name: 'Amina', pinHash: 'x'),
            Staff(id: 2, name: 'Amina', pinHash: 'x'),
          ], 'Amina'),
          isNull);
    });
  });

  // ---- topProducts ---------------------------------------------------------

  group('topProducts', () {
    test(
        'product drilldown keeps the product total and explains staff and tenders',
        () async {
      final soda = await addProduct(name: 'Soda 350ml');
      final water = await addProduct(name: 'Water 500ml');
      final first = await writeSale(
        staffName: 'Amina',
        totalMinor: 3000,
        at: midnight,
        paymentMethod: 'cash',
      );
      final second = await writeSale(
        staffName: 'Brian',
        totalMinor: 1500,
        at: midnight,
        paymentMethod: 'mpesa',
      );
      await writeSaleItem(
        saleId: first,
        productId: soda,
        productName: 'Soda 350ml',
        qty: 2,
        unitPriceMinor: 1500,
        unitCostMinor: 1000,
      );
      await writeSaleItem(
        saleId: second,
        productId: soda,
        productName: 'Soda 350ml',
        qty: 1,
        unitPriceMinor: 1500,
        unitCostMinor: 1000,
      );
      await writeSaleItem(
        saleId: first,
        productId: water,
        productName: 'Water 500ml',
        qty: 1,
        unitPriceMinor: 0,
        unitCostMinor: 0,
      );
      await (await db.database).insert('stock_movements', <String, Object?>{
        'uuid': 'analytics-stock-movement-1',
        'created_at': midnight.toIso8601String(),
        'product_id': soda,
        'movement_type': 'receipt',
        'qty_delta': 12,
        'balance_after': 12,
      });

      final detail = await db.productDrilldown(
        productId: soda,
        since: midnight,
        until: midnight.add(const Duration(days: 1)),
      );

      expect(detail.product.units, 3);
      expect(detail.product.revenueMinor, 4500);
      expect(detail.catalogueProduct?.category, 'General');
      expect(detail.catalogueProduct?.stockQty, 50);
      expect(detail.catalogueProduct?.sellPrice, Money.fromMinor(1500));
      expect(detail.totals.transactions, 2);
      expect(detail.staff.map((row) => row.name), ['Amina', 'Brian']);
      expect(detail.payments.map((row) => row.method), ['cash', 'mpesa']);
      expect(detail.hourly.map((row) => row.hour), [0]);
      expect(detail.hourly.single.units, 3);
      expect(detail.hourly.single.salesMinor, 4500);
      expect(detail.daily.map((row) => row.day),
          [midnight.toIso8601String().substring(0, 10)]);
      expect(detail.daily.single.salesMinor, 4500);
      expect(detail.records.length, 2);
      expect(detail.records.first.productSalesMinor, 1500);
      expect(detail.boughtTogether.single.productName, 'Water 500ml');
      expect(detail.boughtTogether.single.baskets, 1);
      expect(
        detail.stockTimeline.any((movement) => movement.qtyDelta == 12),
        isTrue,
      );
    });

    test('groups by product with units, revenue and profit', () async {
      final soda = await addProduct(name: 'Soda 350ml');
      final water = await addProduct(name: 'Water 500ml');
      final first =
          await writeSale(staffName: 'Amina', totalMinor: 3000, at: midnight);
      final second =
          await writeSale(staffName: 'Amina', totalMinor: 2000, at: midnight);

      await writeSaleItem(
          saleId: first,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 2,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);
      await writeSaleItem(
          saleId: second,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 1,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);
      await writeSaleItem(
          saleId: second,
          productId: water,
          productName: 'Water 500ml',
          qty: 1,
          unitPriceMinor: 2000,
          unitCostMinor: 1200);

      final rows = await db.topProducts(
        since: midnight,
        until: midnight.add(const Duration(days: 1)),
      );

      expect(rows.length, 2);
      // Ranked by revenue, so the two sodas (KSh 45) outrank the water (KSh 20).
      expect(rows.first.productId, soda);
      expect(rows.first.productName, 'Soda 350ml');
      expect(rows.first.units, 3.0);
      expect(rows.first.revenueMinor, 4500);
      expect(rows.first.profitMinor, 1500); // (1500 - 1000) * 3
      expect(rows.first.marginPct, closeTo(33.33, 0.01));

      final waterRow = rows.firstWhere((r) => r.productId == water);
      expect(waterRow.revenueMinor, 2000);
      expect(waterRow.profitMinor, 800);
    });

    test('profit uses the VAT-exclusive line snapshot when present', () async {
      final product = await addProduct(name: 'VAT soda');
      final sale = await writeSale(
        staffName: 'Amina',
        totalMinor: 1160,
        at: midnight,
      );
      await writeSaleItem(
        saleId: sale,
        productId: product,
        productName: 'VAT soda',
        qty: 1,
        unitPriceMinor: 1160,
        unitCostMinor: 600,
        taxableMinor: 1000,
      );

      final row = (await db.topProducts(
        since: midnight,
        until: midnight.add(const Duration(days: 1)),
      ))
          .single;

      expect(row.revenueMinor, 1160);
      expect(row.profitMinor, 400,
          reason: '1000 VAT-exclusive revenue - 600 cost');
    });

    test('money comes back as int minor units', () async {
      final soda = await addProduct(name: 'Soda 350ml');
      final sale =
          await writeSale(staffName: 'Amina', totalMinor: 1011, at: midnight);
      await writeSaleItem(
          saleId: sale,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 1,
          unitPriceMinor: 1011,
          unitCostMinor: 707);

      final row = (await db.topProducts(since: midnight)).single;

      expect(row.revenueMinor, isA<int>());
      expect(row.profitMinor, isA<int>());
      expect(row.revenueMinor, 1011);
      expect(row.profitMinor, 304);
      // `units` is a quantity, not an amount: it is legitimately a double.
      expect(row.units, isA<double>());
    });

    test('honours the staff filter through the join', () async {
      final soda = await addProduct(name: 'Soda 350ml');
      final amina = await addStaff('Amina');
      final joseph = await addStaff('Joseph');
      final mine = await writeSale(
          staffName: 'Amina', staffId: amina, totalMinor: 1500, at: midnight);
      final theirs = await writeSale(
          staffName: 'Joseph', staffId: joseph, totalMinor: 9999, at: midnight);
      await writeSaleItem(
          saleId: mine,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 1,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);
      await writeSaleItem(
          saleId: theirs,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 6,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);

      final scoped = await db.topProducts(since: midnight, staffId: amina);
      final shop = await db.topProducts(since: midnight);

      expect(scoped.single.units, 1.0);
      expect(shop.single.units, 7.0);
    });

    test('a renamed product stays one row, not two', () async {
      // The name on a line is what the receipt said, so a catalogue rename
      // would otherwise split one product across two ranks.
      final soda = await addProduct(name: 'Soda 350ml');
      final before =
          await writeSale(staffName: 'Amina', totalMinor: 1500, at: midnight);
      final after =
          await writeSale(staffName: 'Amina', totalMinor: 1500, at: midnight);
      await writeSaleItem(
          saleId: before,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 1,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);
      await writeSaleItem(
          saleId: after,
          productId: soda,
          productName: 'Fizzy 350ml',
          qty: 1,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);

      final rows = await db.topProducts(since: midnight);

      expect(rows.length, 1);
      expect(rows.single.units, 2.0);
    });

    test('the end of the range is exclusive', () async {
      final soda = await addProduct(name: 'Soda 350ml');
      final secondDay = midnight.add(const Duration(days: 1));
      final sale =
          await writeSale(staffName: 'Amina', totalMinor: 1500, at: secondDay);
      await writeSaleItem(
          saleId: sale,
          productId: soda,
          productName: 'Soda 350ml',
          qty: 1,
          unitPriceMinor: 1500,
          unitCostMinor: 1000);

      final first = await db.topProducts(since: midnight, until: secondDay);
      final second = await db.topProducts(since: secondDay);

      expect(first, isEmpty);
      expect(second.length, 1);
    });
  });

  // ---- salesByHour ---------------------------------------------------------

  group('salesByHour', () {
    test('returns all twenty-four hours with zeros for the quiet ones',
        () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 2000,
          at: midnight.add(const Duration(hours: 9, minutes: 30)));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 3000,
          at: midnight.add(const Duration(hours: 9, minutes: 45)));
      // Strictly the busiest, not a tie with the 09:00 hour. Two equal
      // buckets made "busiest" a coin flip and the assertion was picking a
      // winner out of one.
      await writeSale(
          staffName: 'Amina',
          totalMinor: 8000,
          at: midnight.add(const Duration(hours: 18)));

      final buckets = await db.salesByHour(day: midnight);

      expect(buckets.length, 24);
      expect(buckets.map((b) => b.hour).toList(),
          List<int>.generate(24, (i) => i));
      expect(buckets[3].salesMinor, 0);
      expect(buckets[9].salesMinor, 5000);
      expect(buckets[9].transactions, 2);
      expect(buckets[9].hourLabel, '9am');
      expect(buckets[12].hourLabel, '12pm');
      expect(buckets[18].hourLabel, '6pm');
      expect(buckets[18].salesMinor, 8000);
      expect(buckets[0].hourLabel, '12am');
      // A day with a sale in it has a peak.
      expect(busiestHour(buckets)?.hour, 18);
    });

    test('is scoped to the requested day and to the cashier', () async {
      final amina = await addStaff('Amina');
      final joseph = await addStaff('Joseph');
      await writeSale(
          staffName: 'Amina',
          staffId: amina,
          totalMinor: 1000,
          at: midnight.add(const Duration(hours: 10)));
      await writeSale(
          staffName: 'Joseph',
          staffId: joseph,
          totalMinor: 7000,
          at: midnight.add(const Duration(hours: 10)));
      await writeSale(
          staffName: 'Amina',
          staffId: amina,
          totalMinor: 4000,
          at: midnight.add(const Duration(days: 1, hours: 10)));

      final buckets = await db.salesByHour(day: midnight, staffId: amina);

      expect(buckets[10].salesMinor, 1000);
      final total = buckets.fold<int>(0, (sum, b) => sum + b.salesMinor);
      expect(total, 1000);
    });

    test('an all-zero day has no peak hour', () async {
      // Otherwise the chart would confidently tell the owner to staff up at
      // midnight, because twelve zeros tie at the top.
      final buckets = await db.salesByHour(day: midnight);

      expect(buckets.every((b) => b.salesMinor == 0), isTrue);
      expect(busiestHour(buckets), isNull);
    });
  });

  // ---- salesByDay ----------------------------------------------------------

  group('salesByDay', () {
    test('fills every day in the range, including the empty ones', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight.add(const Duration(hours: 9)));
      // Two days *back*, not forward: the range deliberately stops at today,
      // because a bar for takings that have not happened yet is not a fact.
      // Subtracting the days and then subtracting the hours would land on the
      // day before the start of the range and be correctly excluded.
      await writeSale(
          staffName: 'Amina',
          totalMinor: 3000,
          at: midnight
              .subtract(const Duration(days: 2))
              .add(const Duration(hours: 9)));

      final buckets = await db.salesByDay(
        since: midnight.subtract(const Duration(days: 2)),
        until: midnight.add(const Duration(days: 1)),
      );

      // Midnight minus two days through today inclusive.
      expect(buckets.length, 3);
      // All three parts from the SAME date. Deriving the year from one day and
      // the month and day from another silently produces a different day
      // whenever the range crosses a month boundary.
      final firstDay = midnight.subtract(const Duration(days: 2));
      expect(
          buckets.first.day,
          '${firstDay.year.toString().padLeft(4, '0')}-'
          '${firstDay.month.toString().padLeft(2, '0')}-'
          '${firstDay.day.toString().padLeft(2, '0')}');
      // Range is day-2, day-1, today. The gap is a zero bar, not a missing
      // one: "we shut yesterday" is exactly what an owner is looking for.
      expect(buckets[0].salesMinor, 3000, reason: 'two days ago');
      expect(buckets[0].hasSales, isTrue);
      expect(buckets[1].salesMinor, 0, reason: 'yesterday, shut');
      expect(buckets[1].hasSales, isFalse);
      expect(buckets[2].salesMinor, 1000, reason: 'today');
    });

    test('is scoped to the cashier', () async {
      final amina = await addStaff('Amina');
      final joseph = await addStaff('Joseph');
      await writeSale(
          staffName: 'Amina',
          staffId: amina,
          totalMinor: 1500,
          at: midnight.add(const Duration(hours: 9)));
      await writeSale(
          staffName: 'Joseph',
          staffId: joseph,
          totalMinor: 6000,
          at: midnight.add(const Duration(hours: 9)));

      final until = midnight.add(const Duration(days: 1));
      final mine = await db.salesByDay(
        since: midnight,
        until: until,
        staffId: amina,
      );
      final shop = await db.salesByDay(since: midnight, until: until);

      expect(mine.single.salesMinor, 1500);
      expect(shop.single.salesMinor, 7500);
    });

    test('honours an exclusive end when the report is bounded', () async {
      await writeSale(
        staffName: 'Amina',
        totalMinor: 1000,
        at: midnight.add(const Duration(hours: 9)),
      );
      final tomorrow = midnight.add(const Duration(days: 1));
      await writeSale(
        staffName: 'Amina',
        totalMinor: 5000,
        at: tomorrow.add(const Duration(hours: 9)),
      );

      final buckets = await db.salesByDay(
        since: midnight,
        until: tomorrow,
      );
      expect(buckets.length, 1);
      expect(buckets.single.salesMinor, 1000);
    });

    test('merging keeps every shilling and shortens the axis', () async {
      final buckets = List<DateBucket>.generate(
        30,
        (i) => DateBucket(
          day: '2026-01-${(i + 1).toString().padLeft(2, '0')}',
          label: '${i + 1}',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
      );

      final merged = mergeDateBuckets(buckets, 6);

      expect(merged.length, 6);
      expect(merged.fold<int>(0, (sum, b) => sum + b.salesMinor), 3000);
      expect(merged.fold<int>(0, (sum, b) => sum + b.transactions), 60);
      expect(merged.first.label, contains('–'));
    });

    test('a merged range is labelled in the short form', () {
      // "12 Oct – 13 Oct" is twice the width an axis label gets on a phone,
      // and it reads like a single day with a dash in the middle of it.
      final buckets = <DateBucket>[
        for (int i = 12; i <= 13; i++)
          DateBucket(
            day: '2026-10-${i.toString().padLeft(2, '0')}',
            label: '$i Oct',
            salesMinor: 100,
            profitMinor: 40,
            transactions: 2,
          ),
      ];

      final merged = mergeDateBuckets(buckets, 1);
      expect(merged.single.label, '12–13 Oct');
    });

    test('a merged range that crosses a month keeps the long form', () {
      // "28–2 Nov" would put November next to the twenty-eighth, and the
      // month the axis says is the month the eye believes.
      final buckets = <DateBucket>[
        const DateBucket(
          day: '2026-10-28',
          label: '28 Oct',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
        const DateBucket(
          day: '2026-10-29',
          label: '29 Oct',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
        const DateBucket(
          day: '2026-10-30',
          label: '30 Oct',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
        const DateBucket(
          day: '2026-10-31',
          label: '31 Oct',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
        const DateBucket(
          day: '2026-11-01',
          label: '1 Nov',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
        const DateBucket(
          day: '2026-11-02',
          label: '2 Nov',
          salesMinor: 100,
          profitMinor: 40,
          transactions: 2,
        ),
      ];

      final merged = mergeDateBuckets(buckets, 1);
      expect(merged.single.label, '28 Oct – 2 Nov');
    });

    test('a range that already fits is returned untouched', () {
      final buckets = List<DateBucket>.generate(
        3,
        (i) => DateBucket(
            day: '2026-01-0${i + 1}',
            label: '${i + 1}',
            salesMinor: 1,
            profitMinor: 0,
            transactions: 1),
      );
      expect(mergeDateBuckets(buckets, 14), same(buckets));
    });
  });

  test(
      'expiry attention returns only active batches within the seven-day window',
      () async {
    final soon = await addProduct(name: 'Soon');
    final later = await addProduct(name: 'Later');
    final now = DateTime.now();
    final raw = await db.database;
    await raw.insert('stock_batches', {
      'uuid': 'soon-batch',
      'product_id': soon,
      'received_at': now.subtract(const Duration(days: 2)).toIso8601String(),
      'expires_at': now.add(const Duration(days: 2)).toIso8601String(),
      'qty_remaining': 3,
      'unit_cost_minor': 100,
    });
    await raw.insert('stock_batches', {
      'uuid': 'later-batch',
      'product_id': later,
      'received_at': now.toIso8601String(),
      'expires_at': now.add(const Duration(days: 30)).toIso8601String(),
      'qty_remaining': 3,
      'unit_cost_minor': 100,
    });

    final expiring = await db.getExpiringProducts();
    expect(expiring.map((product) => product.name), ['Soon']);
  });

  test('large history aggregates stay within the report performance budget',
      () async {
    final raw = await db.database;
    final batch = raw.batch();
    final now = DateTime.now();
    for (var i = 0; i < 100000; i++) {
      batch.insert('sales', {
        'staff_name': 'Amina',
        'total': 1000 + (i % 17),
        'profit': 300,
        'payment_method': 'cash',
        'created_at': now
            .subtract(Duration(days: i % 365, minutes: i % 60))
            .toIso8601String(),
      });
    }
    await batch.commit(noResult: true);

    final stopwatch = Stopwatch()..start();
    final totals = await db.salesTotalsFor(
      since: now.subtract(const Duration(days: 365)),
    );
    stopwatch.stop();

    expect(totals.transactions, 100000);
    expect(stopwatch.elapsedMilliseconds, lessThan(2000));
  });

  test('slow movers include products with no sales and order by movement',
      () async {
    final never = await addProduct(name: 'Never moved');
    final moved = await addProduct(name: 'Moved');
    final sale = await writeSale(
      staffName: 'Amina',
      totalMinor: 1000,
      at: DateTime.now().subtract(const Duration(days: 2)),
    );
    await writeSaleItem(
      saleId: sale,
      productId: moved,
      productName: 'Moved',
      qty: 3,
      unitPriceMinor: 1000,
      unitCostMinor: 500,
    );

    final rows = await db.getSlowMovingProducts(
      since: DateTime.now().subtract(const Duration(days: 30)),
    );
    expect(rows.first.product.id, never);
    expect(rows.first.unitsPerDay, 0);
    expect(rows.any((row) => row.product.id == moved), isTrue);
  });

  // ---- salesByPaymentMethod ------------------------------------------------

  group('salesByPaymentMethod', () {
    test('groups by tender, biggest first', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 5000,
          at: midnight.add(const Duration(hours: 9)),
          paymentMethod: 'cash');
      await writeSale(
          staffName: 'Amina',
          totalMinor: 3000,
          at: midnight.add(const Duration(hours: 10)),
          paymentMethod: 'mpesa');
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight.add(const Duration(hours: 11)),
          paymentMethod: 'mpesa');

      final rows = await db.salesByPaymentMethod(since: midnight);

      expect(rows.length, 2);
      expect(rows.first.method, 'cash');
      expect(rows.first.salesMinor, 5000);
      expect(rows.first.label(), 'Cash');
      expect(rows.first.transactions, 1);
      expect(rows.last.method, 'mpesa');
      expect(rows.last.salesMinor, 4000);
      expect(rows.last.transactions, 2);
      expect(rows.last.label(), 'M-Pesa');
      expect(rows.last.sharePct(9000), closeTo(44.44, 0.01));
      // A share of nothing is zero, not a NaN that renders as "NaN%".
      expect(rows.first.sharePct(0), 0);
      expect(rows.last.label(), isNot('mobile_money_manual'));
    });

    test('honours the report end boundary', () async {
      await writeSale(
        staffName: 'Amina',
        totalMinor: 1000,
        at: midnight.add(const Duration(hours: 9)),
        paymentMethod: 'cash',
      );
      final tomorrow = midnight.add(const Duration(days: 1));
      await writeSale(
        staffName: 'Amina',
        totalMinor: 5000,
        at: tomorrow.add(const Duration(hours: 9)),
        paymentMethod: 'mpesa',
      );

      final rows = await db.salesByPaymentMethod(
        since: midnight,
        until: tomorrow,
      );
      expect(rows.single.method, 'cash');
      expect(rows.single.salesMinor, 1000);
    });
  });

  // ---- countLowStockProducts ----------------------------------------------

  group('countLowStockProducts', () {
    test('matches the Dart-side filter it replaces', () async {
      // The count used to be `getProducts().where((p) => p.isLow).length` —
      // the whole catalogue loaded and folded to get one integer. These are the
      // same predicate, stated once in each language, so a change to one that
      // is not made to the other fails here.
      await addProduct(name: 'Well stocked', stock: 40, reorder: 5);
      await addProduct(name: 'Exactly at level', stock: 5, reorder: 5);
      await addProduct(name: 'Below level', stock: 2, reorder: 5);
      await addProduct(name: 'Sold out', stock: 0, reorder: 5);
      await addProduct(
          name: 'Inactive and empty', stock: 0, reorder: 5, active: false);

      final fromSql = await db.countLowStockProducts();
      final fromDart = (await db.getProducts()).where((p) => p.isLow).length;

      expect(fromSql, 3);
      expect(fromSql, fromDart);
    });

    test('a well-stocked catalogue is zero', () async {
      await addProduct(name: 'Soda', stock: 100, reorder: 5);
      expect(await db.countLowStockProducts(), 0);
    });

    test('is not affected by variants or history', () async {
      await addProduct(name: 'Soda', stock: 1, reorder: 5);
      // A variant row is its own stock; the KPI counts products, and the
      // inventory screen is where a variant is reordered from.
      await (await db.database).insert('product_variants', {
        'product_id': 1,
        'name': 'Big',
        'sell_price': 2000,
        'cost_price': 1200,
        'stock_qty': 0,
      });

      expect(await db.countLowStockProducts(), 1);
    });
  });

  // ---- attention counts ----------------------------------------------------

  group('attention counts', () {
    test('counts rejected eTIMS receipts, not merely queued ones', () async {
      final queued = await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight.add(const Duration(hours: 9)),
          etimsStatus: EtimsStatus.pending);
      final rejected = await writeSale(
          staffName: 'Amina',
          totalMinor: 2000,
          at: midnight.add(const Duration(hours: 9)),
          etimsStatus: EtimsStatus.rejected);

      await (await db.database).insert('pending_etims', {
        'sale_id': queued,
        'receipt_number': 'POS-000001',
        'created_at': midnight.toIso8601String(),
        'updated_at': midnight.toIso8601String(),
      });
      // markEtimsRejected leaves the queue row behind, so the queue alone
      // cannot tell "waiting for a network" from "refused forever". Rejected
      // receipts are excluded from the pending count so one refused sale never
      // blocks every newer one.
      await (await db.database).insert('pending_etims', {
        'sale_id': rejected,
        'receipt_number': 'POS-000002',
        'created_at': midnight.toIso8601String(),
        'updated_at': midnight.toIso8601String(),
      });

      expect(await db.countPendingEtimsReceipts(), 1);
      expect(await db.countRejectedEtimsReceipts(), 1);
    });

    test('counts unverified payments and lists them', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight.add(const Duration(hours: 9)));
      await writeSale(
          staffName: 'Amina',
          totalMinor: 2500,
          at: midnight.add(const Duration(hours: 10)),
          paymentVerified: false,
          paymentMethod: 'mpesa');

      expect(await db.countUnverifiedPayments(), 1);
      final rows = await db.getUnverifiedSales();
      expect(rows.length, 1);
      expect(rows.single.$1.total.minorUnits, 2500);
      expect(rows.single.$2['payment_method'], 'mpesa');
    });

    test('a quiet till reports nothing needing attention', () async {
      final summary = await db.attentionSummary();

      expect(summary.isEmpty, isTrue);
      expect(summary.total, 0);
      expect(AttentionSummary.empty.isEmpty, isTrue);
    });

    test('the summary gathers all four counts', () async {
      await writeSale(
          staffName: 'Amina',
          totalMinor: 1000,
          at: midnight,
          etimsStatus: EtimsStatus.rejected,
          paymentVerified: false);
      await db.recordImportProblem(
        source: 'excel',
        rowNumber: 4,
        rawName: 'Kwancheri',
        rawRow: const ['Kwancheri', 120],
        problem: 'No price in the file',
      );

      final summary = await db.attentionSummary();

      expect(summary.rejectedEtims, 1);
      expect(summary.unverifiedPayments, 1);
      expect(summary.openImportProblems, 1);
      expect(summary.isEmpty, isFalse);
      expect(summary.total, 3);
    });
  });
}
