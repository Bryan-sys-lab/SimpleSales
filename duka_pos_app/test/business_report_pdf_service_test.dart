import 'dart:io';

import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/services/business_report_pdf_service.dart';
import 'package:duka_pos/services/business_report_section.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:duka_pos/utils/report_date_window.dart';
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
    documents = await Directory.systemTemp.createTemp('duka_business_report_');
    PathProviderPlatform.instance = _TemporaryDocumentsPath(documents);
    DatabaseHelper.resetForTests();
    database = await DatabaseHelper.openInMemoryForTests();
  });

  tearDown(() async {
    DatabaseHelper.resetForTests();
    await documents.delete(recursive: true);
  });

  test('exports a PDF when the period contains a refund without its sale',
      () async {
    await database.setVatRatePercent(0);
    await database.openShift(
      staffId: 7,
      staffName: 'Amina',
      startFloat: Money.fromMajor(1000),
    );
    final productId = await database.upsertProduct(
      Product(
        name: 'Crème brûlée',
        category: 'Test',
        costPrice: Money.fromMajor(60),
        sellPrice: Money.fromMajor(100),
        stockQty: 5,
        reorderLevel: 0,
        updatedAt: DateTime.now().toIso8601String(),
      ),
    );
    final saleId = await database.recordSale(
      staffName: 'Amina',
      staffId: 7,
      items: <SaleItem>[
        SaleItem(
          saleId: 0,
          productId: productId,
          productName: 'Crème brûlée',
          qty: 1,
          unitPrice: Money.fromMajor(100),
          unitCost: Money.fromMajor(60),
        ),
      ],
    );
    await (await database.database).update(
      'sales',
      <String, Object?>{'created_at': '2020-01-01T10:00:00.000'},
      where: 'id = ?',
      whereArgs: <Object?>[saleId],
    );
    final sale = (await database.getSaleById(saleId))!;
    await database.recordReturn(
      sale: sale,
      lines: <ReturnLineDraft>[
        ReturnLineDraft(saleItemId: sale.items.single.id!, qty: 1),
      ],
      reason: 'Period-only refund',
      staffName: 'Amina',
      staffId: 7,
    );

    final now = DateTime.now();
    final file = await BusinessReportPdfService(database: database).export(
      window: ReportDateWindow.inclusive(
        start: now.subtract(const Duration(days: 1)),
        end: now.add(const Duration(days: 1)),
      ),
      shopName: 'Café Étoile',
      sections: BusinessReportSection.all,
    );

    expect(await file.exists(), isTrue);
    final bytes = await file.readAsBytes();
    expect(bytes.take(4), <int>[0x25, 0x50, 0x44, 0x46]);
    expect(String.fromCharCodes(bytes).contains('/FontFile2'), isTrue);
  });
}
