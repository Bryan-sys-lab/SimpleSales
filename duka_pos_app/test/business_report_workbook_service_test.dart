import 'dart:io';

import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/services/business_report_section.dart';
import 'package:duka_pos/services/business_report_workbook_service.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:duka_pos/utils/report_date_window.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TemporaryDocumentsPath extends PathProviderPlatform {
  _TemporaryDocumentsPath(this.directory);

  final Directory directory;

  @override
  Future<String?> getApplicationDocumentsPath() async => directory.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory documents;
  late DatabaseHelper database;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('duka_business_book_');
    PathProviderPlatform.instance = _TemporaryDocumentsPath(documents);
    DatabaseHelper.resetForTests();
    database = await DatabaseHelper.openInMemoryForTests();
  });

  tearDown(() async {
    DatabaseHelper.resetForTests();
    await documents.delete(recursive: true);
  });

  test('exports selected sheets with numeric amounts and report scope',
      () async {
    await database.setVatRatePercent(0);
    final int productId = await database.upsertProduct(
      Product(
        name: 'Workbook item',
        category: 'Test',
        costPrice: Money.fromMajor(60),
        sellPrice: Money.fromMajor(100),
        stockQty: 5,
        reorderLevel: 0,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
    final int saleId = await database.recordSale(
      staffName: 'Amina',
      staffId: 7,
      items: <SaleItem>[
        SaleItem(
          saleId: 0,
          productId: productId,
          productName: 'Workbook item',
          qty: 1,
          unitPrice: Money.fromMajor(100),
          unitCost: Money.fromMajor(60),
        ),
      ],
    );
    await (await database.database).update(
      'sales',
      <String, Object?>{'payment_verified': 1},
      where: 'id = ?',
      whereArgs: <Object?>[saleId],
    );

    final DateTime now = DateTime.now();
    final File file =
        await BusinessReportWorkbookService(database: database).export(
      window: ReportDateWindow.trailingDays(anchor: now, days: 1),
      sections: const <BusinessReportSection>{
        BusinessReportSection.summary,
        BusinessReportSection.products,
      },
      staffId: 7,
      shopName: 'Test shop',
    );
    final xl.Excel workbook = xl.Excel.decodeBytes(await file.readAsBytes());
    final List<List<xl.Data?>> summary = workbook.tables['Summary']!.rows;
    final List<List<xl.Data?>> products = workbook.tables['Products']!.rows;
    final List<List<xl.Data?>> reportInfo =
        workbook.tables['Report Info']!.rows;

    expect(workbook.tables.keys,
        containsAll(<String>['Report Info', 'Summary', 'Products']));
    expect(workbook.tables.keys, isNot(contains('Daily')));
    expect(
      (summary[1][1]!.value as xl.IntCellValue).value,
      10000,
    );
    expect(
      (products[1][2]!.value as xl.IntCellValue).value,
      10000,
    );
    expect(
      (reportInfo[3][1]!.value as xl.TextCellValue).value.toString(),
      contains('Staff ID 7'),
    );
  });
}
