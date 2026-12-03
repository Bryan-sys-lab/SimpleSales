import 'dart:convert';

import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/profile/commercial_consent.dart';
import 'package:duka_pos/services/commercial_contribution_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    DatabaseHelper.resetForTests();
    await DatabaseHelper.openInMemoryForTests();
  });

  test('dedicated queue produces no batch without an active grant', () async {
    final enqueued = await CommercialContributionService.enqueueMonthlyBatch(
      periodStartUtc: DateTime.utc(2026, 10),
    );
    expect(enqueued, isFalse);
  });

  test('active grant queues a coarse period aggregate and never an owner ID',
      () async {
    await DatabaseHelper.instance.saveCommercialConsentGrant(
      CommercialConsentGrant(
        grantUuid: 'c33b2cb2-8c19-4bb4-9e7d-14bd6fe26c52',
        status: 'active',
        scopes: CommercialConsentGrant.enabledScopes,
        noticeVersion: CommercialConsentGrant.currentNoticeVersion,
        noticeDigest:
            'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        schemaVersion: 'ci-contribution-v2',
        dictionaryVersion: '2.0.0',
        appVersion: '100+100',
        captureMethod: 'registration_terms_privacy',
        authorityEvidence: 'terms_and_privacy_accepted',
        effectiveAtUtc: '2026-10-01T00:00:00Z',
      ),
    );
    final db = await DatabaseHelper.instance.database;
    await db.insert('sales', {
      'staff_name': 'Amina',
      'total': 5000,
      'profit': 1000,
      'payment_method': 'cash',
      'amount_tendered': 5000,
      'change_given': 0,
      'created_at': '2026-10-10T10:00:00Z',
      'subtotal_minor': 5000,
      'order_discount_minor': 500,
      'vat_minor': 0,
      'taxable_minor': 5000,
      'payment_verified': 1,
      'etims_status': 'not_required',
      'document_type': 'sale',
    });

    final batch = await CommercialContributionService.prepareMonthlyBatch(
      periodStartUtc: DateTime.utc(2026, 10),
    );
    expect(batch, isNotNull);
    expect(batch!.containsKey('tenant_id'), isFalse);
    expect(batch.containsKey('customer_name'), isFalse);
    expect(batch['metrics'], isA<Map>());
    expect((batch['metrics'] as Map)['transaction_count'], 1);
    expect(batch['scope_codes'], CommercialConsentGrant.enabledScopes);
    expect(batch['scope_metrics'], isA<Map>());
    expect(
      (batch['scope_metrics'] as Map).keys,
      containsAll(CommercialConsentGrant.enabledScopes),
    );
    final duplicate = await CommercialContributionService.prepareMonthlyBatch(
      periodStartUtc: DateTime.utc(2026, 10),
    );
    expect(duplicate?['batch_id'], batch['batch_id']);
    await CommercialContributionService.enqueueMonthlyBatch(
      periodStartUtc: DateTime.utc(2026, 10),
    );
    await CommercialContributionService.enqueueMonthlyBatch(
      periodStartUtc: DateTime.utc(2026, 10),
    );
    expect(
      await db.query('commercial_contribution_queue'),
      hasLength(1),
    );
  });

  test('all six scopes use minimized sales, stock, procurement and cost data',
      () async {
    await DatabaseHelper.instance.saveCommercialConsentGrant(
      CommercialConsentGrant(
        grantUuid: 'f77c2cb2-8c19-4bb4-9e7d-14bd6fe26c52',
        status: 'active',
        scopes: CommercialConsentGrant.enabledScopes,
        noticeVersion: CommercialConsentGrant.currentNoticeVersion,
        noticeDigest:
            'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        schemaVersion: 'ci-contribution-v2',
        dictionaryVersion: '2.0.0',
        appVersion: '100+100',
        captureMethod: 'registration_terms_privacy',
        authorityEvidence: 'terms_and_privacy_accepted',
        effectiveAtUtc: '2026-10-01T00:00:00Z',
      ),
    );
    final db = await DatabaseHelper.instance.database;
    final productId = await db.insert('products', {
      'name': 'private product name',
      'cost_price': 3000,
      'sell_price': 10000,
      'stock_qty': 0,
      'item_kind': 'good',
      'gpc_code': '12345678',
      'gpc_mapping_status': 'mapped',
      'unit_scheme': 'UNECE-REC20',
      'external_unit_code': 'PCE',
      'unit_mapping_status': 'mapped',
    });
    final saleId = await db.insert('sales', {
      'staff_name': 'private staff name',
      'total': 18500,
      'profit': 10000,
      'payment_method': 'cash',
      'amount_tendered': 18500,
      'change_given': 0,
      'created_at': '2026-10-10T10:00:00Z',
      'subtotal_minor': 20000,
      'order_discount_minor': 1500,
      'vat_minor': 1000,
      'taxable_minor': 17500,
      'payment_verified': 1,
      'etims_status': 'not_required',
      'document_type': 'sale',
    });
    final saleItemId = await db.insert('sale_items', {
      'sale_id': saleId,
      'product_id': productId,
      'product_name': 'private product name',
      'qty': 2.0,
      'unit_price': 10000,
      'unit_cost': 3000,
      'portion': 'full',
      'portion_ml': 0,
      'list_unit_price_minor': 10000,
      'discount_minor': 1500,
    });
    final returnId = await db.insert('sale_returns', {
      'sale_id': saleId,
      'kind': 'refund',
      'reason': 'private return note',
      'total': 2500,
      'vat_total': 250,
      'staff_name': 'private staff name',
      'created_at': '2026-10-12T10:00:00Z',
    });
    await db.insert('sale_return_items', {
      'return_id': returnId,
      'sale_item_id': saleItemId,
      'product_id': productId,
      'product_name': 'private product name',
      'qty': 0.5,
      'unit_price': 10000,
      'unit_cost': 3000,
      'refund_minor': 2500,
      'vat_minor': 250,
    });
    await db.insert('stock_movements', {
      'uuid': 'stock-opening-test',
      'created_at': '2026-09-30T10:00:00Z',
      'product_id': productId,
      'movement_type': 'opening',
      'qty_delta': 2.0,
      'balance_after': 2.0,
      'note': 'private stock note',
    });
    await db.insert('stock_movements', {
      'uuid': 'stockout-test',
      'created_at': '2026-10-11T10:00:00Z',
      'product_id': productId,
      'movement_type': 'sale',
      'qty_delta': -2.0,
      'balance_after': 0.0,
      'note': 'private stock note',
    });
    final supplierId = await db.insert('suppliers', {
      'uuid': 'supplier-test',
      'name': 'private supplier name',
      'created_at': '2026-10-01T09:00:00Z',
    });
    final orderId = await db.insert('purchase_orders', {
      'uuid': 'purchase-order-test',
      'order_number': 'private-order-number',
      'supplier_id': supplierId,
      'status': 'received',
      'ordered_at': '2026-10-01T09:00:00Z',
      'created_at': '2026-10-01T09:00:00Z',
      'staff_name': 'private staff name',
    });
    final orderLineId = await db.insert('purchase_order_lines', {
      'uuid': 'purchase-order-line-test',
      'purchase_order_id': orderId,
      'product_id': productId,
      'product_name': 'private product name',
      'qty': 10.0,
      'unit_cost_minor': 3000,
      'received_qty': 6.0,
    });
    final receiptId = await db.insert('stock_receipts', {
      'supplier_id': supplierId,
      'supplier_ref': 'private supplier reference',
      'received_at': '2026-10-02T09:00:00Z',
      'staff_name': 'private staff name',
      'purchase_order_id': orderId,
    });
    await db.insert('stock_receipt_items', {
      'receipt_id': receiptId,
      'product_id': productId,
      'product_name': 'private product name',
      'qty': 6.0,
      'unit_cost_minor': 3000,
      'purchase_order_line_id': orderLineId,
    });
    final rentCategory = (await db.query(
      'expense_categories',
      where: 'name = ?',
      whereArgs: ['Rent'],
      limit: 1,
    ))
        .single;
    final customCategoryId = await db.insert('expense_categories', {
      'name': 'private custom category',
      'active': 1,
      'system': 0,
    });
    await db.insert('expenses', {
      'uuid': 'rent-expense-test',
      'category_id': rentCategory['id'],
      'amount_minor': 125000,
      'note': 'private rent note',
      'staff_name': 'private staff name',
      'created_at': '2026-10-05T10:00:00Z',
      'status': 'posted',
    });
    await db.insert('expenses', {
      'uuid': 'custom-expense-test',
      'category_id': customCategoryId,
      'amount_minor': 250000,
      'note': 'private expense note',
      'staff_name': 'private staff name',
      'created_at': '2026-10-06T10:00:00Z',
      'status': 'posted',
    });

    final batch = await CommercialContributionService.prepareMonthlyBatch(
      periodStartUtc: DateTime.utc(2026, 10),
    );
    expect(batch, isNotNull);
    final metrics = batch!['scope_metrics'] as Map;
    expect(metrics.keys, containsAll(CommercialConsentGrant.enabledScopes));
    expect(metrics['business_activity'], {
      'transaction_count': 1,
      'gross_sales_minor': 20000,
      'discount_minor': 1500,
      'refund_minor': 2500,
      'net_sales_ex_tax_minor': 15250,
      'tax_collected_minor': 750,
    });
    expect((metrics['product_demand'] as Map)['groups'], [
      {
        'category_code': '12345678',
        'unit_code': 'PCE',
        'sold_quantity': 2.0,
        'returned_quantity': 0.5,
        'transaction_count': 1,
        'return_count': 1,
      },
    ]);
    expect(
      (metrics['availability'] as Map)['stockout_event_count'],
      1,
    );
    expect(
      (metrics['procurement_patterns'] as Map)['fill_rate'],
      closeTo(0.6, 0.001),
    );
    expect(
      (metrics['operating_cost_bands'] as Map)['groups'],
      containsAll([
        {'category_code': 'rent', 'amount_band': '50000_to_199999_minor'},
        {'category_code': 'other', 'amount_band': '200000_to_999999_minor'},
      ]),
    );
    expect(
      (metrics['digitisation_metrics'] as Map)['sales_record_completeness'],
      1.0,
    );
    final encoded = jsonEncode(batch);
    for (final sensitiveValue in [
      'private product name',
      'private staff name',
      'private supplier name',
      'private supplier reference',
      'private custom category',
      'private rent note',
      'private expense note',
      'private stock note',
      'private return note',
      'private-order-number',
      '125000',
      '250000',
    ]) {
      expect(encoded, isNot(contains(sensitiveValue)));
    }
  });

  test('does not backfill a period that started before consent', () async {
    await DatabaseHelper.instance.saveCommercialConsentGrant(
      CommercialConsentGrant(
        grantUuid: 'd55c2cb2-8c19-4bb4-9e7d-14bd6fe26c52',
        status: 'active',
        scopes: CommercialConsentGrant.enabledScopes,
        noticeVersion: CommercialConsentGrant.currentNoticeVersion,
        noticeDigest:
            'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        schemaVersion: 'ci-contribution-v2',
        dictionaryVersion: '2.0.0',
        appVersion: '100+100',
        captureMethod: 'registration_terms_privacy',
        authorityEvidence: 'terms_and_privacy_accepted',
        effectiveAtUtc: '2026-10-15T00:00:00Z',
      ),
    );
    expect(
      await CommercialContributionService.prepareMonthlyBatch(
        periodStartUtc: DateTime.utc(2026, 10),
      ),
      isNull,
    );
  });

  test('withdrawal purges queued unsent contribution batches', () async {
    await DatabaseHelper.instance.saveCommercialConsentGrant(
      CommercialConsentGrant(
        grantUuid: 'b44c2cb2-8c19-4bb4-9e7d-14bd6fe26c52',
        status: 'active',
        scopes: CommercialConsentGrant.enabledScopes,
        noticeVersion: CommercialConsentGrant.currentNoticeVersion,
        noticeDigest:
            'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        schemaVersion: 'ci-contribution-v2',
        dictionaryVersion: '2.0.0',
        appVersion: '100+100',
        captureMethod: 'registration_terms_privacy',
        authorityEvidence: 'terms_and_privacy_accepted',
        effectiveAtUtc: '2026-10-01T00:00:00Z',
      ),
    );
    final db = await DatabaseHelper.instance.database;
    await db.insert('commercial_contribution_queue', {
      'batch_uuid': '7d2a7b6a-6d74-4d4b-a5d5-0c5b5b5b5b5b',
      'scope_codes_json': '["business_activity"]',
      'payload_json': '{}',
      'status': 'queued',
      'created_at_utc': '2026-10-01T00:00:00Z',
    });
    final withdrawnAtUtc =
        await DatabaseHelper.instance.withdrawCommercialConsentGrants();
    expect(
      await db.query(
        'commercial_contribution_queue',
        where: "status = 'queued'",
      ),
      isEmpty,
    );
    expect(
      await DatabaseHelper.instance.getPendingCommercialConsentWithdrawal(),
      withdrawnAtUtc,
    );
    await DatabaseHelper.instance
        .markCommercialConsentWithdrawalsSynced(withdrawnAtUtc);
    expect(
      await DatabaseHelper.instance.getPendingCommercialConsentWithdrawal(),
      isNull,
    );
  });

  test('discards queued contribution batches from the previous schema',
      () async {
    await DatabaseHelper.instance.saveCommercialConsentGrant(
      CommercialConsentGrant(
        grantUuid: 'e66c2cb2-8c19-4bb4-9e7d-14bd6fe26c52',
        status: 'active',
        scopes: CommercialConsentGrant.enabledScopes,
        noticeVersion: CommercialConsentGrant.currentNoticeVersion,
        noticeDigest:
            'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        schemaVersion: 'ci-contribution-v2',
        dictionaryVersion: '2.0.0',
        appVersion: '100+100',
        captureMethod: 'registration_terms_privacy',
        authorityEvidence: 'terms_and_privacy_accepted',
        effectiveAtUtc: '2026-10-01T00:00:00Z',
      ),
    );
    final db = await DatabaseHelper.instance.database;
    await db.insert('commercial_contribution_queue', {
      'batch_uuid': '8e3b7c42-3a1a-4b89-a4e3-627eab5d4367',
      'scope_codes_json': '["business_activity"]',
      'payload_json': jsonEncode({
        'schema_version': 'ci-contribution-v1',
        'scope_codes': ['business_activity'],
        'scope_metrics': {},
        'period': {'from_utc': '2026-10-01T00:00:00Z'},
      }),
      'status': 'queued',
      'created_at_utc': '2026-10-01T00:00:00Z',
    });

    expect(await CommercialContributionService.uploadQueued(), 0);
    expect(await db.query('commercial_contribution_queue'), isEmpty);
  });
}
