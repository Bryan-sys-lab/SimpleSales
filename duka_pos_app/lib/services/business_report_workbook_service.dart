import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../db/database_helper.dart';
import '../models/audit_log.dart';
import '../models/models.dart';
import '../utils/report_date_window.dart';
import 'analytics.dart';
import 'business_report_section.dart';

class BusinessReportWorkbookService {
  BusinessReportWorkbookService({DatabaseHelper? database})
      : _database = database ?? DatabaseHelper.instance;

  final DatabaseHelper _database;

  Future<File> export({
    required ReportDateWindow window,
    required Set<BusinessReportSection> sections,
    required int? staffId,
    required String shopName,
  }) async {
    if (sections.isEmpty) {
      throw ArgumentError.value(sections, 'sections', 'Must not be empty');
    }

    final results = await Future.wait<Object>(<Future<Object>>[
      _database.salesTotalsFor(
        since: window.since,
        until: window.until,
        staffId: staffId,
      ),
      _database.salesByDay(
        since: window.since,
        until: window.until,
        staffId: staffId,
      ),
      _database.topProducts(
        since: window.since,
        until: window.until,
        staffId: staffId,
        limit: null,
      ),
      _database.salesTenderMix(
        since: window.since,
        until: window.until,
        staffId: staffId,
      ),
      _database.salesByStaff(
        since: window.since,
        until: window.until,
        staffId: staffId,
      ),
      _database.auditLog(AuditLogQuery(
        actorId: staffId,
        since: window.since.toIso8601String(),
        until: window.until.toIso8601String(),
        limit: DatabaseHelper.auditRetainRows,
      )),
      _database.getShifts(
        staffId: staffId,
        from: window.since,
        until: window.until,
      ),
      _database.getDrawerEvents(
        staffId: staffId,
        since: window.since,
        until: window.until,
      ),
    ]);

    final DailyTotals totals = results[0] as DailyTotals;
    final List<DateBucket> daily = results[1] as List<DateBucket>;
    final List<ProductSalesRow> products = results[2] as List<ProductSalesRow>;
    final List<PaymentMixRow> payments = results[3] as List<PaymentMixRow>;
    final List<Map<String, dynamic>> staff =
        results[4] as List<Map<String, dynamic>>;
    final List<AuditLogEntry> audit = results[5] as List<AuditLogEntry>;
    final List<Shift> shifts = results[6] as List<Shift>;
    final List<Map<String, dynamic>> drawerEvents =
        results[7] as List<Map<String, dynamic>>;
    final List<int> shiftIds =
        shifts.map((Shift shift) => shift.id).whereType<int>().toList();
    final List<Map<String, dynamic>> shiftReports = shiftIds.isEmpty
        ? <Map<String, dynamic>>[]
        : await _database.getShiftReports(
            limit: shiftIds.length,
            shiftIds: shiftIds,
          );
    final int noSaleCount =
        drawerEvents.where((row) => row['event_type'] == 'no_sale').length;

    final xl.Excel workbook = xl.Excel.createExcel();
    _writeSheet(workbook, 'Report Info', <List<Object?>>[
      <Object?>['Shop', shopName],
      <Object?>['Period start', _date(window.since)],
      <Object?>['Period end', _date(window.lastIncludedDay)],
      <Object?>[
        'Staff scope',
        staffId == null ? 'All staff' : 'Staff ID $staffId'
      ],
      <Object?>['Amount unit', 'Minor currency units'],
      <Object?>['Data source', 'Local ledger'],
      <Object?>[
        'Audit coverage',
        'Up to ${DatabaseHelper.auditRetainRows} retained rows',
      ],
    ]);

    if (sections.contains(BusinessReportSection.summary)) {
      _writeSheet(workbook, 'Summary', <List<Object?>>[
        <Object?>['Measure', 'Value', 'Unit'],
        <Object?>['Gross sales', totals.grossSalesMinor, 'minor units'],
        <Object?>['Refunds issued', totals.refundsMinor, 'minor units'],
        <Object?>['Net receipts', totals.totalMinor, 'minor units'],
        <Object?>['Taxable sales (net)', totals.taxableMinor, 'minor units'],
        <Object?>['VAT collected (net)', totals.vatMinor, 'minor units'],
        <Object?>['Cost of goods sold', totals.cogsMinor, 'minor units'],
        <Object?>['Gross profit', totals.profitMinor, 'minor units'],
        <Object?>['Operating expenses', totals.expensesMinor, 'minor units'],
        <Object?>['Net profit', totals.netProfit.minorUnits, 'minor units'],
        <Object?>['Confirmed sale receipts', totals.transactions, 'count'],
        <Object?>['Return documents', totals.refundTransactions, 'count'],
        <Object?>['Average gross receipt', totals.averageMinor, 'minor units'],
        <Object?>['Net margin', totals.netMarginPct, 'percent'],
        <Object?>['Shifts in period', shifts.length, 'count'],
        <Object?>['No-sale drawer opens', noSaleCount, 'count'],
      ]);
    }
    if (sections.contains(BusinessReportSection.daily)) {
      _writeSheet(workbook, 'Daily', <List<Object?>>[
        <Object?>[
          'Date',
          'Net receipts (minor)',
          'Gross profit (minor)',
          'Sales'
        ],
        for (final DateBucket row in daily)
          <Object?>[
            row.day,
            row.salesMinor,
            row.profitMinor,
            row.transactions,
          ],
      ]);
    }
    if (sections.contains(BusinessReportSection.products)) {
      _writeSheet(workbook, 'Products', <List<Object?>>[
        <Object?>[
          'Product',
          'Units sold',
          'Net sales (minor)',
          'Profit (minor)',
        ],
        for (final ProductSalesRow row in products)
          <Object?>[
            row.productName,
            row.units,
            row.revenueMinor,
            row.profitMinor,
          ],
      ]);
    }
    if (sections.contains(BusinessReportSection.payments)) {
      _writeSheet(workbook, 'Payments', <List<Object?>>[
        <Object?>[
          'Method',
          'Confirmed amount before refunds (minor)',
          'Transactions',
        ],
        for (final PaymentMixRow row in payments)
          <Object?>[row.label(), row.salesMinor, row.transactions],
      ]);
    }
    if (sections.contains(BusinessReportSection.staff)) {
      _writeSheet(workbook, 'Staff', <List<Object?>>[
        <Object?>['Cashier', 'Sales', 'Gross sales (minor)', 'Profit (minor)'],
        for (final Map<String, dynamic> row in staff)
          <Object?>[
            row['staff_name'] as String? ?? 'Unknown',
            (row['transactions'] as num?)?.toInt() ?? 0,
            (row['gross_minor'] as num?)?.toInt() ?? 0,
            (row['profit_minor'] as num?)?.toInt() ?? 0,
          ],
      ]);
    }
    if (sections.contains(BusinessReportSection.shifts)) {
      _writeSheet(workbook, 'Shifts', <List<Object?>>[
        <Object?>[
          'Closed',
          'Cashier',
          'Sales',
          'Expected cash (minor)',
          'Counted cash (minor)',
          'Variance (minor)',
        ],
        for (final Map<String, dynamic> report in shiftReports)
          _shiftRow(report, window.since),
      ]);
    }
    if (sections.contains(BusinessReportSection.drawer)) {
      _writeSheet(workbook, 'Drawer', <List<Object?>>[
        <Object?>[
          'Date',
          'Event',
          'Reason',
          'Cashier',
          'Approved by',
          'Status',
          'Success',
        ],
        for (final Map<String, dynamic> row in drawerEvents)
          <Object?>[
            row['created_at'] as String? ?? '',
            row['event_type'] as String? ?? '',
            row['reason'] as String? ?? '',
            row['staff_name'] as String? ?? '',
            row['approved_by'] as String? ?? '',
            row['status'] as String? ?? '',
            ((row['success'] as num?)?.toInt() ?? 0) == 1,
          ],
      ]);
    }
    if (sections.contains(BusinessReportSection.audit)) {
      _writeSheet(workbook, 'Audit', <List<Object?>>[
        <Object?>['Date', 'Actor', 'Action', 'Entity', 'Entity ID', 'Detail'],
        for (final AuditLogEntry row in audit)
          <Object?>[
            row.createdAt,
            row.actorName,
            row.action.wire,
            row.entity.wire,
            row.entityId ?? '',
            row.detail ?? '',
          ],
      ]);
    }
    workbook.delete('Sheet1');

    final Directory documents = await getApplicationDocumentsDirectory();
    final Directory reports = Directory('${documents.path}/reports');
    await reports.create(recursive: true);
    final String stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(RegExp(r'[-:]'), '')
        .replaceFirst('.', '-');
    final File file = File('${reports.path}/business-report-$stamp.xlsx');
    final List<int> bytes = await compute(_encodeWorkbook, workbook);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static void _writeSheet(
    xl.Excel workbook,
    String name,
    List<List<Object?>> rows,
  ) {
    final xl.Sheet sheet = workbook[name];
    for (final List<Object?> row in rows) {
      sheet.appendRow(row.map(_cell).toList());
    }
  }

  static xl.CellValue _cell(Object? value) {
    if (value is bool) return xl.BoolCellValue(value);
    if (value is int) return xl.IntCellValue(value);
    if (value is double) return xl.DoubleCellValue(value);
    return xl.TextCellValue(value?.toString() ?? '');
  }

  static List<int> _encodeWorkbook(xl.Excel workbook) => workbook.encode()!;

  static List<Object?> _shiftRow(
    Map<String, dynamic> report,
    DateTime fallbackDate,
  ) {
    final Map<String, dynamic> snapshot =
        (jsonDecode(report['snapshot_json'] as String) as Map<dynamic, dynamic>)
            .cast<String, dynamic>();
    int amount(String key) => (snapshot[key] as num?)?.toInt() ?? 0;
    return <Object?>[
      snapshot['ended_at'] as String? ??
          report['created_at'] as String? ??
          _date(fallbackDate),
      report['staff_name'] as String? ?? 'Unknown',
      amount('sale_count'),
      amount('expected_cash_minor'),
      amount('counted_cash_minor'),
      amount('variance_minor'),
    ];
  }

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
