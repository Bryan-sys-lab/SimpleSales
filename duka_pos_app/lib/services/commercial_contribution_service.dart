import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../profile/commercial_consent.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import 'backend_service.dart';

class CommercialContributionService {
  CommercialContributionService._();

  static const _scopeMetricsSchemaVersion = 'ci-contribution-v2';
  static const _dataDictionaryVersion = '2.0.0';
  static const _reportableUnits = <String>{
    'C62',
    'GRM',
    'HUR',
    'KGM',
    'LTR',
    'MTR',
    'MTK',
    'MTQ',
    'NAR',
    'PCE',
    'PR',
    'SET',
  };

  static String _batchUuid(String grantUuid, DateTime periodStartUtc) {
    final name = '$grantUuid:${periodStartUtc.toIso8601String()}';
    final bytes = sha256.convert(utf8.encode(name)).bytes.take(16).toList();
    bytes[6] = (bytes[6] & 0x0f) | 0x50;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int value) => value.toRadixString(16).padLeft(2, '0');
    final value = bytes.map(hex).join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-${value.substring(20)}';
  }

  static int _intValue(Map<String, Object?> row, String key) =>
      (row[key] as num?)?.toInt() ?? 0;

  static double _doubleValue(Map<String, Object?> row, String key) =>
      (row[key] as num?)?.toDouble() ?? 0;

  static double? _ratio(num numerator, num denominator) =>
      denominator == 0 ? null : numerator / denominator;

  static Future<CommercialConsentGrant?> _ensureTermsPrivacyGrant() async {
    final database = DatabaseHelper.instance;
    final latest = await database.getLatestCommercialConsentGrant();
    if (latest?.status == 'withdrawn') return null;
    if (latest?.noticeVersion == CommercialConsentGrant.currentNoticeVersion) {
      return latest;
    }

    final Owner? owner = await database.getOwner();
    if (owner == null) return null;
    final package = await PackageInfo.fromPlatform();
    final grant = CommercialConsentGrant(
      grantUuid: CommercialConsentGrant.createGrantUuid(),
      status: 'active',
      scopes: CommercialConsentGrant.enabledScopes,
      noticeVersion: CommercialConsentGrant.currentNoticeVersion,
      noticeDigest:
          'sha256:${sha256.convert(utf8.encode(CommercialConsentGrant.currentNotice)).toString()}',
      schemaVersion: _scopeMetricsSchemaVersion,
      dictionaryVersion: _dataDictionaryVersion,
      appVersion: '${package.version}+${package.buildNumber}',
      captureMethod: 'registration_terms_privacy',
      authorityEvidence: 'terms_and_privacy_accepted',
      effectiveAtUtc: DateTime.now().toUtc().toIso8601String(),
    );
    await database.saveCommercialConsentGrant(grant);
    return grant;
  }

  static Future<int> syncPreviousCompletedMonth({DateTime? now}) async {
    await _ensureTermsPrivacyGrant();
    await BackendService.retryPendingCommercialConsentWithdrawal();
    await BackendService.retryPendingCommercialConsentGrant();
    final current = (now ?? DateTime.now()).toUtc();
    final previousMonth = DateTime.utc(current.year, current.month - 1, 1);
    await enqueueMonthlyBatch(periodStartUtc: previousMonth);
    return uploadQueued();
  }

  static Future<Map<String, Object?>> _businessActivity(
    DatabaseExecutor db,
    DateTime start,
    DateTime end,
  ) async {
    final sales = await db.rawQuery(
      '''
      WITH line_totals AS (
        SELECT
          sale_id,
          SUM(COALESCE(list_unit_price_minor, unit_price) * qty) AS gross_minor,
          SUM(discount_minor) AS line_discount_minor
        FROM sale_items
        GROUP BY sale_id
      )
      SELECT
        COUNT(s.id) AS transaction_count,
        COALESCE(SUM(
          CASE WHEN lt.sale_id IS NULL
            THEN COALESCE(s.subtotal_minor, s.total + COALESCE(s.order_discount_minor, 0))
            ELSE lt.gross_minor
          END
        ), 0) AS gross_minor,
        COALESCE(SUM(
          CASE
            WHEN COALESCE(s.order_discount_minor, 0) > 0
              THEN s.order_discount_minor
            ELSE COALESCE(lt.line_discount_minor, 0)
          END
        ), 0) AS discount_minor,
        COALESCE(SUM(s.vat_minor), 0) AS tax_minor
      FROM sales s
      LEFT JOIN line_totals lt ON lt.sale_id = s.id
      WHERE s.payment_verified = 1
        AND s.document_type = 'sale'
        AND s.created_at >= ? AND s.created_at < ?
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final returns = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(i.refund_minor), 0) AS refund_minor,
        COALESCE(SUM(i.vat_minor), 0) AS refund_tax_minor
      FROM sale_return_items i
      JOIN sale_returns r ON r.id = i.return_id
      WHERE r.created_at >= ? AND r.created_at < ?
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    final row = sales.single;
    final refundRow = returns.single;
    final gross = _intValue(row, 'gross_minor');
    final discount = _intValue(row, 'discount_minor');
    final tax = _intValue(row, 'tax_minor');
    final refund = _intValue(refundRow, 'refund_minor');
    final refundTax = _intValue(refundRow, 'refund_tax_minor');
    return {
      'transaction_count': _intValue(row, 'transaction_count'),
      'gross_sales_minor': gross,
      'discount_minor': discount,
      'refund_minor': refund,
      'net_sales_ex_tax_minor': gross - discount - refund - tax + refundTax,
      'tax_collected_minor': tax - refundTax,
    };
  }

  static String _categoryCode(Map<String, Object?> row) {
    final code = row['category_code'] as String?;
    return code != null && RegExp(r'^\d{8}$').hasMatch(code)
        ? code
        : 'unmapped';
  }

  static String _unitCode(Map<String, Object?> row) {
    final code = row['unit_code'] as String?;
    return code != null && _reportableUnits.contains(code) ? code : 'unknown';
  }

  static Future<Map<String, Object?>> _productDemand(
    DatabaseExecutor db,
    DateTime start,
    DateTime end,
  ) async {
    const identity = '''
      CASE WHEN p.gpc_mapping_status = 'mapped'
        AND length(p.gpc_code) = 8 AND p.gpc_code NOT GLOB '*[^0-9]*'
        THEN p.gpc_code ELSE 'unmapped' END AS category_code,
      CASE WHEN p.unit_mapping_status = 'mapped'
        AND p.unit_scheme = 'UNECE-REC20'
        AND p.external_unit_code IN ('C62', 'GRM', 'HUR', 'KGM', 'LTR', 'MTR', 'MTK', 'MTQ', 'NAR', 'PCE', 'PR', 'SET')
        THEN p.external_unit_code ELSE 'unknown' END AS unit_code
    ''';
    final sales = await db.rawQuery(
      '''
      SELECT $identity,
        SUM(si.qty) AS sold_quantity,
        COUNT(DISTINCT s.id) AS transaction_count,
        COUNT(si.id) AS line_count,
        SUM(CASE WHEN p.gpc_mapping_status = 'mapped'
          AND length(p.gpc_code) = 8 AND p.gpc_code NOT GLOB '*[^0-9]*'
          THEN 1 ELSE 0 END) AS mapped_category_lines,
        SUM(CASE WHEN p.unit_mapping_status = 'mapped'
          AND p.unit_scheme = 'UNECE-REC20'
          AND p.external_unit_code IN ('C62', 'GRM', 'HUR', 'KGM', 'LTR', 'MTR', 'MTK', 'MTQ', 'NAR', 'PCE', 'PR', 'SET')
          THEN 1 ELSE 0 END) AS mapped_unit_lines
      FROM sale_items si
      JOIN sales s ON s.id = si.sale_id
      JOIN products p ON p.id = si.product_id
      WHERE s.payment_verified = 1
        AND s.document_type = 'sale'
        AND s.created_at >= ? AND s.created_at < ?
        AND COALESCE(p.item_kind, 'unknown') NOT IN ('service', 'fee')
      GROUP BY category_code, unit_code
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final returns = await db.rawQuery(
      '''
      SELECT $identity,
        SUM(i.qty) AS returned_quantity,
        COUNT(DISTINCT r.id) AS return_count
      FROM sale_return_items i
      JOIN sale_returns r ON r.id = i.return_id
      JOIN products p ON p.id = i.product_id
      WHERE r.created_at >= ? AND r.created_at < ?
        AND COALESCE(p.item_kind, 'unknown') NOT IN ('service', 'fee')
      GROUP BY category_code, unit_code
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final groups = <String, Map<String, Object?>>{};
    void mergeRows(
      List<Map<String, Object?>> rows, {
      required String quantityKey,
      required String countKey,
    }) {
      for (final row in rows) {
        final category = _categoryCode(row);
        final unit = _unitCode(row);
        final key = '$category|$unit';
        final group = groups.putIfAbsent(
          key,
          () => {
            'category_code': category,
            'unit_code': unit,
            'sold_quantity': 0.0,
            'returned_quantity': 0.0,
            'transaction_count': 0,
            'return_count': 0,
          },
        );
        group[quantityKey] =
            (group[quantityKey] as num).toDouble() +
            _doubleValue(row, quantityKey);
        group[countKey] =
            (group[countKey] as num).toInt() + _intValue(row, countKey);
      }
    }

    mergeRows(
      sales,
      quantityKey: 'sold_quantity',
      countKey: 'transaction_count',
    );
    mergeRows(
      returns,
      quantityKey: 'returned_quantity',
      countKey: 'return_count',
    );
    final coverage = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS line_count,
        SUM(CASE WHEN p.gpc_mapping_status = 'mapped'
          AND length(p.gpc_code) = 8 AND p.gpc_code NOT GLOB '*[^0-9]*'
          THEN 1 ELSE 0 END) AS mapped_category_lines,
        SUM(CASE WHEN p.unit_mapping_status = 'mapped'
          AND p.unit_scheme = 'UNECE-REC20'
          AND p.external_unit_code IN ('C62', 'GRM', 'HUR', 'KGM', 'LTR', 'MTR', 'MTK', 'MTQ', 'NAR', 'PCE', 'PR', 'SET')
          THEN 1 ELSE 0 END) AS mapped_unit_lines
      FROM sale_items si
      JOIN sales s ON s.id = si.sale_id
      JOIN products p ON p.id = si.product_id
      WHERE s.payment_verified = 1
        AND s.document_type = 'sale'
        AND s.created_at >= ? AND s.created_at < ?
        AND COALESCE(p.item_kind, 'unknown') NOT IN ('service', 'fee')
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final coverageRow = coverage.single;
    final lineCount = _intValue(coverageRow, 'line_count');
    return {
      'groups': groups.values.toList()
        ..sort((a, b) {
          final category =
              (a['category_code'] as String).compareTo(b['category_code'] as String);
          return category != 0
              ? category
              : (a['unit_code'] as String).compareTo(b['unit_code'] as String);
        }),
      'category_mapping_coverage': _ratio(
        _intValue(coverageRow, 'mapped_category_lines'),
        lineCount,
      ),
      'unit_mapping_coverage': _ratio(
        _intValue(coverageRow, 'mapped_unit_lines'),
        lineCount,
      ),
    };
  }

  static Future<Map<String, Object?>> _availability(
    DatabaseExecutor db,
    DateTime start,
    DateTime end,
  ) async {
    final counts = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS eligible_product_count,
        SUM(CASE WHEN track_stock = 1 THEN 1 ELSE 0 END) AS tracked_product_count
      FROM products
      WHERE active = 1 AND COALESCE(item_kind, 'unknown') NOT IN ('service', 'fee')
      ''',
    );
    final baseline = await db.rawQuery(
      '''
      SELECT m.product_id, m.variant_id, m.balance_after
      FROM stock_movements m
      JOIN (
        SELECT product_id, COALESCE(variant_id, 0) AS variant_key, MAX(created_at) AS latest_at
        FROM stock_movements
        WHERE created_at < ?
        GROUP BY product_id, COALESCE(variant_id, 0)
      ) previous
        ON previous.product_id = m.product_id
        AND previous.variant_key = COALESCE(m.variant_id, 0)
        AND previous.latest_at = m.created_at
      WHERE m.id = (
        SELECT MAX(previous_row.id)
        FROM stock_movements previous_row
        WHERE previous_row.product_id = m.product_id
          AND COALESCE(previous_row.variant_id, 0) = COALESCE(m.variant_id, 0)
          AND previous_row.created_at = m.created_at
      )
      ''',
      [start.toIso8601String()],
    );
    final movements = await db.rawQuery(
      '''
      SELECT m.product_id, m.variant_id, m.balance_after
      FROM stock_movements m
      JOIN products p ON p.id = m.product_id
      WHERE m.created_at >= ? AND m.created_at < ?
        AND p.active = 1 AND p.track_stock = 1
        AND COALESCE(p.item_kind, 'unknown') NOT IN ('service', 'fee')
      ORDER BY m.created_at ASC, m.id ASC
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    String key(Map<String, Object?> row) =>
        '${row['product_id']}:${row['variant_id'] ?? 0}';
    final lastBalances = <String, double>{
      for (final row in baseline)
        key(row): (row['balance_after'] as num).toDouble(),
    };
    var stockoutEvents = 0;
    for (final row in movements) {
      final itemKey = key(row);
      final current = (row['balance_after'] as num).toDouble();
      final previous = lastBalances[itemKey];
      if (previous != null && previous > 0 && current <= 0) {
        stockoutEvents++;
      }
      lastBalances[itemKey] = current;
    }
    final countRow = counts.single;
    final eligible = _intValue(countRow, 'eligible_product_count');
    final tracked = _intValue(countRow, 'tracked_product_count');
    return {
      'eligible_product_count': eligible,
      'tracked_product_count': tracked,
      'stockout_event_count': stockoutEvents,
      'stock_tracking_coverage': _ratio(tracked, eligible),
    };
  }

  static Future<Map<String, Object?>> _procurement(
    DatabaseExecutor db,
    DateTime start,
    DateTime end,
  ) async {
    final orders = await db.rawQuery(
      '''
      SELECT
        COUNT(DISTINCT po.id) AS purchase_order_count,
        COALESCE(SUM(pol.qty), 0) AS ordered_quantity
      FROM purchase_orders po
      LEFT JOIN purchase_order_lines pol ON pol.purchase_order_id = po.id
      WHERE po.ordered_at >= ? AND po.ordered_at < ?
        AND po.status NOT IN ('draft', 'cancelled')
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final receipts = await db.rawQuery(
      '''
      SELECT
        COUNT(DISTINCT sr.id) AS receipt_count,
        COALESCE(SUM(sri.qty), 0) AS received_quantity,
        AVG(julianday(sr.received_at) - julianday(po.ordered_at)) AS lead_time_days
      FROM stock_receipts sr
      JOIN purchase_orders po ON po.id = sr.purchase_order_id
      JOIN stock_receipt_items sri ON sri.receipt_id = sr.id
      WHERE sr.status = 'posted'
        AND sr.received_at >= ? AND sr.received_at < ?
        AND po.ordered_at >= ? AND po.ordered_at < ?
        AND julianday(sr.received_at) >= julianday(po.ordered_at)
        AND sri.purchase_order_line_id IS NOT NULL
      ''',
      [
        start.toIso8601String(),
        end.toIso8601String(),
        start.toIso8601String(),
        end.toIso8601String(),
      ],
    );
    final digitalized = await db.rawQuery(
      '''
      SELECT
        COUNT(DISTINCT po.id) AS eligible_purchase_order_count,
        COUNT(DISTINCT CASE WHEN EXISTS (
          SELECT 1
          FROM stock_receipts sr
          JOIN stock_receipt_items sri ON sri.receipt_id = sr.id
          WHERE sr.purchase_order_id = po.id
            AND sr.status = 'posted'
            AND sr.received_at >= ? AND sr.received_at < ?
            AND sri.purchase_order_line_id IS NOT NULL
        ) THEN po.id END) AS digitized_purchase_order_count
      FROM purchase_orders po
      WHERE po.ordered_at >= ? AND po.ordered_at < ?
        AND po.status = 'received'
        AND EXISTS (
          SELECT 1 FROM purchase_order_lines pol
          WHERE pol.purchase_order_id = po.id
        )
      ''',
      [
        start.toIso8601String(),
        end.toIso8601String(),
        start.toIso8601String(),
        end.toIso8601String(),
      ],
    );
    final orderRow = orders.single;
    final receiptRow = receipts.single;
    final digitalizedRow = digitalized.single;
    final ordered = _doubleValue(orderRow, 'ordered_quantity');
    final received = _doubleValue(receiptRow, 'received_quantity');
    final rawLeadTime = receiptRow['lead_time_days'] as num?;
    final eligible = _intValue(digitalizedRow, 'eligible_purchase_order_count');
    final digitized =
        _intValue(digitalizedRow, 'digitized_purchase_order_count');
    return {
      'purchase_order_count': _intValue(orderRow, 'purchase_order_count'),
      'ordered_quantity': ordered,
      'received_quantity': received,
      'fill_rate': _ratio(received > ordered ? ordered : received, ordered),
      'receipt_count': _intValue(receiptRow, 'receipt_count'),
      'lead_time_days': rawLeadTime?.toDouble(),
      'eligible_purchase_order_count': eligible,
      'digitized_purchase_order_count': digitized,
      'digitisation_rate': _ratio(digitized, eligible),
    };
  }

  static String _expenseCategoryCode(String name) {
    switch (name.trim().toLowerCase()) {
      case 'rent':
        return 'rent';
      case 'electricity and water':
        return 'utilities';
      case 'transport':
        return 'transport';
      case 'wages':
        return 'wages';
      case 'supplies':
        return 'supplies';
      case 'airtime and data':
        return 'telecommunications';
      case 'licences and fees':
        return 'licences_fees';
      case 'bad debts':
        return 'bad_debts';
      case 'other':
      default:
        return 'other';
    }
  }

  static String _costBand(int amountMinor) {
    if (amountMinor < 50000) return 'under_50000_minor';
    if (amountMinor < 200000) return '50000_to_199999_minor';
    if (amountMinor < 1000000) return '200000_to_999999_minor';
    return '1000000_or_more_minor';
  }

  static Future<Map<String, Object?>> _operatingCostBands(
    DatabaseExecutor db,
    DateTime start,
    DateTime end,
  ) async {
    final rows = await db.rawQuery(
      '''
      SELECT c.name, SUM(e.amount_minor) AS amount_minor
      FROM expenses e
      JOIN expense_categories c ON c.id = e.category_id
      WHERE e.status = 'posted'
        AND e.created_at >= ? AND e.created_at < ?
      GROUP BY c.name
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final amounts = <String, int>{};
    for (final row in rows) {
      final category = _expenseCategoryCode(row['name'] as String? ?? 'Other');
      amounts[category] =
          (amounts[category] ?? 0) + _intValue(row, 'amount_minor');
    }
    return {
      'groups': amounts.entries
          .where((entry) => entry.value > 0)
          .map((entry) => {
                'category_code': entry.key,
                'amount_band': _costBand(entry.value),
              })
          .toList()
        ..sort((a, b) => (a['category_code'] as String)
            .compareTo(b['category_code'] as String)),
    };
  }

  static Future<Map<String, Object?>> _digitisationMetrics(
    DatabaseExecutor db,
    DateTime start,
    DateTime end, {
    required Map<String, Object?> availability,
    required Map<String, Object?> procurement,
  }) async {
    final context = await DatabaseHelper.instance.getBusinessContext();
    final profileCompleteness = context.completeness;
    final sales = await db.rawQuery(
      '''
      SELECT
        COUNT(DISTINCT s.id) AS sale_count,
        COUNT(DISTINCT CASE WHEN si.id IS NOT NULL AND si.qty > 0
          THEN s.id END) AS sales_with_valid_lines,
        COUNT(DISTINCT substr(s.created_at, 1, 10)) AS active_sales_days
      FROM sales s
      LEFT JOIN sale_items si ON si.sale_id = s.id
      WHERE s.payment_verified = 1
        AND s.document_type = 'sale'
        AND s.created_at >= ? AND s.created_at < ?
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );
    final row = sales.single;
    final saleCount = _intValue(row, 'sale_count');
    final completeSales = _intValue(row, 'sales_with_valid_lines');
    return {
      'business_profile_completeness': _ratio(
        profileCompleteness.numerator,
        profileCompleteness.denominator,
      ),
      'business_profile_fields_complete': profileCompleteness.numerator,
      'business_profile_fields_applicable': profileCompleteness.denominator,
      'sales_record_completeness': _ratio(completeSales, saleCount),
      'completed_sale_count': saleCount,
      'sales_with_valid_lines': completeSales,
      'stock_tracking_coverage':
          availability['stock_tracking_coverage'] as double?,
      'tracked_product_count': availability['tracked_product_count'],
      'eligible_product_count': availability['eligible_product_count'],
      'procurement_digitisation':
          procurement['digitisation_rate'] as double?,
      'eligible_purchase_order_count':
          procurement['eligible_purchase_order_count'],
      'digitized_purchase_order_count':
          procurement['digitized_purchase_order_count'],
      'active_sales_days': _intValue(row, 'active_sales_days'),
    };
  }

  static Future<Map<String, Object?>?> prepareMonthlyBatch({
    required DateTime periodStartUtc,
  }) async {
    final grant =
        await DatabaseHelper.instance.getActiveCommercialConsentGrant();
    if (grant == null ||
        grant.noticeVersion != CommercialConsentGrant.currentNoticeVersion ||
        grant.scopes.length != CommercialConsentGrant.enabledScopes.length ||
        !CommercialConsentGrant.enabledScopes.every(grant.scopes.contains)) {
      return null;
    }
    final start = periodStartUtc.toUtc();
    if (start.day != 1 ||
        start.hour != 0 ||
        start.minute != 0 ||
        start.second != 0 ||
        start.millisecond != 0 ||
        start.microsecond != 0) {
      throw ArgumentError.value(
        periodStartUtc,
        'periodStartUtc',
        'Must be the first instant of a UTC month.',
      );
    }
    if (DateTime.parse(grant.effectiveAtUtc).toUtc().isAfter(start)) {
      return null;
    }
    final end = DateTime.utc(start.year, start.month + 1, 1);
    final db = await DatabaseHelper.instance.database;
    final businessActivity = await _businessActivity(db, start, end);
    final productDemand = await _productDemand(db, start, end);
    final availability = await _availability(db, start, end);
    final procurement = await _procurement(db, start, end);
    final operatingCosts = await _operatingCostBands(db, start, end);
    final digitisation = await _digitisationMetrics(
      db,
      start,
      end,
      availability: availability,
      procurement: procurement,
    );
    final profile = await db.query('shop_profile', limit: 1);
    final appProfile =
        profile.isEmpty ? 'duka' : profile.first['profile'] as String;

    return {
      'batch_id': _batchUuid(grant.grantUuid, start),
      'schema_version': _scopeMetricsSchemaVersion,
      'dictionary_version': _dataDictionaryVersion,
      'period': {
        'from_utc': start.toIso8601String(),
        'to_utc': end.toIso8601String(),
        'grain': 'month',
        'reporting_timezone': 'Africa/Nairobi',
      },
      'app_profile': appProfile,
      'scope_codes': CommercialConsentGrant.enabledScopes,
      'dimensions': {
        'product_taxonomy': 'GS1-GPC',
        'unit_scheme': 'UNECE-REC20',
        'unit_code': 'unknown',
        'currency': 'KES',
      },
      'metrics': businessActivity,
      'quality': {
        'sale_line_coverage': digitisation['sales_record_completeness'],
        'category_mapping_coverage':
            productDemand['category_mapping_coverage'],
        'unit_mapping_coverage': productDemand['unit_mapping_coverage'],
        'stock_tracking_coverage':
            availability['stock_tracking_coverage'],
      },
      'scope_metrics': {
        'business_activity': businessActivity,
        'product_demand': productDemand,
        'availability': availability,
        'procurement_patterns': procurement,
        'operating_cost_bands': operatingCosts,
        'digitisation_metrics': digitisation,
      },
    };
  }

  static Future<bool> enqueueMonthlyBatch({
    required DateTime periodStartUtc,
  }) async {
    final batch = await prepareMonthlyBatch(periodStartUtc: periodStartUtc);
    if (batch == null) return false;
    final db = await DatabaseHelper.instance.database;
    await db.insert(
      'commercial_contribution_queue',
      {
        'batch_uuid': batch['batch_id'] as String,
        'scope_codes_json': jsonEncode(batch['scope_codes']),
        'payload_json': jsonEncode(batch),
        'status': 'queued',
        'created_at_utc': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return true;
  }

  static Future<int> uploadQueued({int limit = 50}) async {
    final grant =
        await DatabaseHelper.instance.getActiveCommercialConsentGrant();
    if (grant == null ||
        grant.noticeVersion != CommercialConsentGrant.currentNoticeVersion ||
        grant.scopes.length != CommercialConsentGrant.enabledScopes.length ||
        !CommercialConsentGrant.enabledScopes.every(grant.scopes.contains)) {
      return 0;
    }
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query(
      'commercial_contribution_queue',
      where: 'status = ?',
      whereArgs: ['queued'],
      orderBy: 'created_at_utc ASC',
      limit: limit,
    );
    var uploaded = 0;
    for (final row in rows) {
      final payload =
          jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
      final scopeMetrics = payload['scope_metrics'];
      final period = payload['period'] as Map<String, dynamic>?;
      final fromUtc = period?['from_utc'] as String?;
      final scopes = payload['scope_codes'] as List<dynamic>?;
      if (payload['schema_version'] != _scopeMetricsSchemaVersion ||
          scopeMetrics is! Map ||
          !CommercialConsentGrant.enabledScopes
              .every(scopeMetrics.containsKey) ||
          fromUtc == null ||
          scopes == null ||
          scopes.length != CommercialConsentGrant.enabledScopes.length ||
          !CommercialConsentGrant.enabledScopes.every(scopes.contains) ||
          DateTime.parse(grant.effectiveAtUtc)
              .toUtc()
              .isAfter(DateTime.parse(fromUtc).toUtc())) {
        await db.delete(
          'commercial_contribution_queue',
          where: 'batch_uuid = ?',
          whereArgs: [row['batch_uuid']],
        );
        continue;
      }
      await BackendService.submitCommercialContributionBatch(payload);
      await db.update(
        'commercial_contribution_queue',
        {
          'status': 'accepted',
          'last_attempt_at_utc': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'batch_uuid = ?',
        whereArgs: [row['batch_uuid']],
      );
      uploaded++;
    }
    return uploaded;
  }
}
