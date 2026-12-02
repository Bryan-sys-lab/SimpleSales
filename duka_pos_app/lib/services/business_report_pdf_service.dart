import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart';

import '../db/database_helper.dart';
import '../models/audit_log.dart';
import '../models/models.dart';
import '../services/analytics.dart';
import '../services/business_report_section.dart';
import '../utils/money.dart';
import '../utils/report_date_window.dart';

/// Builds a business report entirely from the local ledger.
///
/// This is deliberately a file writer, not a cloud report client: an authorized
/// user can export while offline, and the PDF is a point-in-time local artifact
/// containing figures and audit events for the requested staff scope.
class BusinessReportPdfService {
  BusinessReportPdfService({DatabaseHelper? database})
      : _database = database ?? DatabaseHelper.instance;

  final DatabaseHelper _database;

  Future<File> export({
    required ReportDateWindow window,
    int? staffId,
    String shopName = 'SimpleSales',
    Set<BusinessReportSection> sections = BusinessReportSection.all,
  }) async {
    if (sections.isEmpty) {
      throw ArgumentError.value(sections, 'sections', 'Must not be empty');
    }
    final DateTime since = window.since;
    final DateTime end = window.until;
    final DateTime displayedEnd = window.lastIncludedDay;
    final pw.Font bodyFont = pw.Font.ttf(
      await rootBundle.load('assets/fonts/PlusJakartaSans-Variable.ttf'),
    );
    final pw.Font italicFont = pw.Font.ttf(
      await rootBundle.load('assets/fonts/PlusJakartaSans-Italic-Variable.ttf'),
    );
    final pw.ThemeData theme = pw.ThemeData.withFont(
      base: bodyFont,
      bold: bodyFont,
      italic: italicFont,
      boldItalic: italicFont,
    );
    final List<DateBucket> trend = mergeDateBuckets(
      await _database.salesByDay(since: since, until: end, staffId: staffId),
      31,
    );
    final results = await Future.wait<Object>([
      _database.salesTotalsFor(since: since, until: end, staffId: staffId),
      _database.topProducts(
          since: since, until: end, staffId: staffId, limit: 12),
      _database.salesTenderMix(since: since, until: end, staffId: staffId),
      _database.salesByStaff(since: since, until: end, staffId: staffId),
      _database.auditLog(AuditLogQuery(
        actorId: staffId,
        since: since.toIso8601String(),
        until: end.toIso8601String(),
        // Use the same bounded retention window as the database.
        limit: DatabaseHelper.auditRetainRows,
      )),
      _database.getShifts(staffId: staffId, from: since, until: end),
      _database.getDrawerEvents(staffId: staffId, since: since, until: end),
    ]);
    final totals = results[0] as DailyTotals;
    final products = results[1] as List<ProductSalesRow>;
    final payments = results[2] as List<PaymentMixRow>;
    final staffSales = results[3] as List<Map<String, dynamic>>;
    final audit = results[4] as List<AuditLogEntry>;
    final shifts = results[5] as List<Shift>;
    final drawerEvents = results[6] as List<Map<String, dynamic>>;
    final shiftIds = shifts.map((shift) => shift.id).whereType<int>().toList();
    final shiftReports = await _database.getShiftReports(
      limit: shiftIds.length,
      shiftIds: shiftIds,
    );
    final noSaleCount =
        drawerEvents.where((row) => row['event_type'] == 'no_sale').length;
    final shiftReportRows = <List<String>>[
      for (final report in shiftReports) _shiftReportRow(report, since),
    ];

    final document = pw.Document(title: '$shopName business report');
    final dateFormat = DateFormat('d MMM yyyy');
    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          margin: pw.EdgeInsets.all(32),
          theme: theme,
        ),
        header: (_) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(shopName,
                style:
                    pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
            pw.Text('Business report'),
          ],
        ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}'),
        ),
        build: (_) => <pw.Widget>[
          pw.SizedBox(height: 12),
          pw.Text(
              '${dateFormat.format(since)} - ${dateFormat.format(displayedEnd)}'),
          pw.SizedBox(height: 4),
          pw.Text(
            'Generated ${DateFormat('d MMM yyyy, HH:mm').format(DateTime.now())} | '
            'Local ledger export',
            style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
          ),
          if (sections.contains(BusinessReportSection.summary)) ...<pw.Widget>[
            pw.SizedBox(height: 18),
            pw.Text('Financial summary', style: _heading),
            _table(
              <String>['Measure', 'Amount', 'Basis'],
              <List<String>>[
                <String>[
                  'Gross sales',
                  formatMoney(totals.grossSales),
                  'Before refunds',
                ],
                <String>[
                  'Refunds issued',
                  formatMoney(totals.refunds),
                  '${totals.refundTransactions} return documents',
                ],
                <String>[
                  'Net receipts',
                  formatMoney(totals.total),
                  'Gross sales less refunds; includes VAT',
                ],
                <String>[
                  'Taxable sales',
                  formatMoney(Money.fromMinor(totals.taxableMinor)),
                  'Net of VAT and refunds',
                ],
                <String>[
                  'VAT collected',
                  formatMoney(Money.fromMinor(totals.vatMinor)),
                  'Net of returned VAT',
                ],
                <String>[
                  'Cost of goods sold',
                  formatMoney(Money.fromMinor(totals.cogsMinor)),
                  'From recorded sale-line costs',
                ],
                <String>[
                  'Gross profit',
                  formatMoney(totals.profit),
                  'After product costs and returns',
                ],
                <String>[
                  'Operating expenses',
                  formatMoney(Money.fromMinor(totals.expensesMinor)),
                  'Posted expenses only',
                ],
                <String>[
                  'Net profit',
                  formatMoney(totals.netProfit),
                  'Gross profit less posted expenses',
                ],
                <String>[
                  'Sale receipts',
                  '${totals.transactions}',
                  'Refunds are counted separately',
                ],
                <String>[
                  'Shifts in period',
                  '${shifts.length}',
                  'Opened or closed during the selected period',
                ],
                <String>[
                  'No-sale drawer opens',
                  '$noSaleCount',
                  'Recorded during the selected period',
                ],
                <String>[
                  'Average gross receipt',
                  formatMoney(totals.averageBasket),
                  'Average of original sale receipts',
                ],
                <String>[
                  'Net margin',
                  '${totals.netMarginPct.toStringAsFixed(1)}%',
                  'Net profit divided by net receipts',
                ],
              ],
              columnWeights: <double>[1.7, 1.2, 3.1],
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              'The financial summary is net of returns issued during this period. '
              'Tender totals show confirmed payments before refunds. Product and '
              'cashier breakdowns are grouped by original sale receipt date.',
              style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
          if (sections.contains(BusinessReportSection.daily)) ...<pw.Widget>[
            pw.SizedBox(height: 20),
            pw.Text('Daily net receipts', style: _heading),
            pw.SizedBox(height: 8),
            _barChart(trend),
            pw.SizedBox(height: 6),
            _table(
              <String>[
                'Date range',
                'Net receipts',
                'Gross profit',
                'Receipts'
              ],
              <List<String>>[
                for (final bucket in trend)
                  <String>[
                    bucket.label,
                    formatMoney(bucket.sales),
                    formatMoney(bucket.profit),
                    '${bucket.transactions}',
                  ],
              ],
              columnWeights: <double>[2.1, 1.5, 1.5, 1],
            ),
          ],
          if (sections.contains(BusinessReportSection.products)) ...<pw.Widget>[
            pw.SizedBox(height: 20),
            pw.Text('Products from sale receipts in this period',
                style: _heading),
            if (products.isEmpty)
              pw.Text('No product sales recorded in this period.')
            else
              _table(
                <String>['Product', 'Units', 'Sales', 'Profit'],
                <List<String>>[
                  for (final row in products)
                    <String>[
                      row.productName,
                      row.units.toStringAsFixed(
                          row.units == row.units.round() ? 0 : 1),
                      formatMoney(row.revenue),
                      formatMoney(row.profit),
                    ],
                ],
                columnWeights: <double>[3, 1, 1.5, 1.5],
              ),
          ],
          if (sections.contains(BusinessReportSection.staff)) ...<pw.Widget>[
            pw.SizedBox(height: 18),
            pw.Text('Sales by cashier (before returns)', style: _heading),
            if (staffSales.isEmpty)
              pw.Text('No sales receipts recorded in this period.')
            else
              _table(
                <String>['Cashier', 'Receipts', 'Gross sales', 'Profit'],
                <List<String>>[
                  for (final row in staffSales)
                    <String>[
                      row['staff_name'] as String? ?? 'Unknown',
                      '${(row['transactions'] as num?)?.toInt() ?? 0}',
                      formatMoney(Money.fromMinor(
                          (row['gross_minor'] as num?)?.toInt() ?? 0)),
                      formatMoney(Money.fromMinor(
                          (row['profit_minor'] as num?)?.toInt() ?? 0)),
                    ],
                ],
                columnWeights: <double>[2.5, 1, 1.5, 1.5],
              ),
          ],
          if (sections.contains(BusinessReportSection.payments)) ...<pw.Widget>[
            pw.SizedBox(height: 18),
            pw.Text('Confirmed payments (before refunds)', style: _heading),
            if (payments.isEmpty)
              pw.Text('No confirmed payment records in this period.')
            else
              _table(
                <String>['Method', 'Receipts', 'Amount received'],
                <List<String>>[
                  for (final row in payments)
                    <String>[
                      row.label(),
                      '${row.transactions}',
                      formatMoney(row.sales),
                    ],
                ],
                columnWeights: <double>[2, 1.2, 1.8],
              ),
          ],
          if (sections.contains(BusinessReportSection.shifts)) ...<pw.Widget>[
            pw.SizedBox(height: 18),
            pw.Text('Shift close reconciliation (Z reports)', style: _heading),
            pw.Text(
              'Immutable snapshots for shifts closed during this period.',
              style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            if (shiftReportRows.isEmpty)
              pw.Text('No closed shift reports in this period.')
            else
              _table(
                <String>[
                  'Closed',
                  'Cashier',
                  'Receipts',
                  'Expected cash',
                  'Counted cash',
                  'Variance',
                ],
                shiftReportRows,
                columnWeights: <double>[1.2, 1.3, 0.7, 1.3, 1.3, 1.2],
              ),
          ],
          if (sections.contains(BusinessReportSection.drawer)) ...<pw.Widget>[
            pw.SizedBox(height: 18),
            pw.Text('Drawer activity', style: _heading),
            if (drawerEvents.isEmpty)
              pw.Text('No drawer events in this period.')
            else
              _table(
                <String>['When', 'Event', 'Reason', 'Cashier', 'Status'],
                <List<String>>[
                  for (final row in drawerEvents)
                    <String>[
                      DateFormat('d MMM HH:mm').format(
                        DateTime.tryParse(row['created_at'] as String? ?? '') ??
                            since,
                      ),
                      row['event_type'] as String? ?? '',
                      row['reason'] as String? ?? '',
                      row['staff_name'] as String? ?? '',
                      row['status'] as String? ?? '',
                    ],
                ],
                columnWeights: <double>[1.2, 1.2, 2.5, 1.5, 1.2],
              ),
          ],
          if (sections.contains(BusinessReportSection.audit)) ...<pw.Widget>[
            pw.SizedBox(height: 18),
            pw.Text('Local audit trail', style: _heading),
            pw.Text(
              'Local audit events for '
              '${staffId == null ? 'the shop' : 'this staff member'} in the '
              'selected period, up to '
              '${DatabaseHelper.auditRetainRows} rows.',
              style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            if (audit.isEmpty)
              pw.Text('No local audit events in this period.')
            else
              _table(
                <String>['When', 'Actor', 'Action', 'Detail'],
                <List<String>>[
                  for (final row in audit)
                    <String>[
                      DateFormat('d MMM HH:mm')
                          .format(DateTime.tryParse(row.createdAt) ?? since),
                      row.actorName,
                      row.action.wire,
                      row.detail ?? '',
                    ],
                ],
                columnWeights: <double>[1.1, 1.4, 1.5, 4],
              ),
          ],
        ],
      ),
    );

    final directory = await getApplicationDocumentsDirectory();
    final exportDirectory = Directory('${directory.path}/reports');
    await exportDirectory.create(recursive: true);
    final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
    final file = File('${exportDirectory.path}/business-report-$stamp.pdf');
    await file.writeAsBytes(await document.save(), flush: true);
    return file;
  }

  static final pw.TextStyle _heading =
      pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold);

  static List<String> _shiftReportRow(
    Map<String, dynamic> report,
    DateTime fallbackDate,
  ) {
    final snapshot =
        (jsonDecode(report['snapshot_json'] as String) as Map<dynamic, dynamic>)
            .cast<String, dynamic>();
    int amount(String key) => (snapshot[key] as num?)?.toInt() ?? 0;
    final endedAt = snapshot['ended_at'] as String? ??
        report['created_at'] as String? ??
        '';
    final closed = DateTime.tryParse(endedAt) ?? fallbackDate;
    return <String>[
      DateFormat('d MMM yy').format(closed),
      report['staff_name'] as String? ?? 'Unknown',
      '${amount('sale_count')}',
      formatMoney(Money.fromMinor(amount('expected_cash_minor'))),
      formatMoney(Money.fromMinor(amount('counted_cash_minor'))),
      formatMoney(Money.fromMinor(amount('variance_minor'))),
    ];
  }

  static pw.Widget _barChart(List<DateBucket> days) {
    final positiveMax = days.fold<double>(
      0,
      (value, day) =>
          day.salesMinor > value ? day.salesMinor.toDouble() : value,
    );
    final negativeMax = days.fold<double>(
      0,
      (value, day) => day.salesMinor < 0 && -day.salesMinor > value
          ? -day.salesMinor.toDouble()
          : value,
    );
    if (days.isEmpty || (positiveMax == 0 && negativeMax == 0)) {
      return pw.Text('No net receipts or refunds in this period.');
    }
    const double plotHeight = 82;
    const double baselineHeight = 1;
    final bool hasNegative = negativeMax > 0;
    final double barSpace = plotHeight - baselineHeight;
    final double positiveSpace = hasNegative ? barSpace / 2 : barSpace;
    final double negativeSpace = hasNegative ? barSpace / 2 : 0;
    final double lowest = days.fold<double>(
      0,
      (value, day) =>
          day.salesMinor < value ? day.salesMinor.toDouble() : value,
    );
    final double peakAmount = positiveMax > 0 ? positiveMax : 0;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text('Net receipts by date range',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
            pw.Text(
              '${positiveMax > 0 ? 'Peak: ${formatMoney(Money.fromMinor(peakAmount.round()))}' : 'No positive receipts'}'
              '${lowest < 0 ? ' | Lowest: ${formatMoney(Money.fromMinor(lowest.round()))}' : ''}',
              style: pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
          ],
        ),
        pw.SizedBox(height: 5),
        pw.SizedBox(
          height: 112,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: <pw.Widget>[
              for (final day in days)
                _barColumn(
                  day,
                  positiveMax: positiveMax,
                  negativeMax: negativeMax,
                  positiveSpace: positiveSpace,
                  negativeSpace: negativeSpace,
                  plotHeight: plotHeight,
                  baselineHeight: baselineHeight,
                ),
            ],
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Row(
          children: <pw.Widget>[
            pw.Container(width: 7, height: 7, color: PdfColors.blueGrey700),
            pw.SizedBox(width: 4),
            pw.Text('Net receipts', style: pw.TextStyle(fontSize: 7)),
            if (hasNegative) ...<pw.Widget>[
              pw.SizedBox(width: 12),
              pw.Container(width: 7, height: 7, color: PdfColors.red700),
              pw.SizedBox(width: 4),
              pw.Text('Refunds exceeded sales',
                  style: pw.TextStyle(fontSize: 7)),
            ],
          ],
        ),
      ],
    );
  }

  static pw.Widget _barColumn(
    DateBucket day, {
    required double positiveMax,
    required double negativeMax,
    required double positiveSpace,
    required double negativeSpace,
    required double plotHeight,
    required double baselineHeight,
  }) {
    final double positiveBar =
        day.salesMinor > 0 ? positiveSpace * day.salesMinor / positiveMax : 0;
    final double negativeBar =
        day.salesMinor < 0 ? negativeSpace * -day.salesMinor / negativeMax : 0;
    return pw.Expanded(
      child: pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 2),
        child: pw.Column(
          children: <pw.Widget>[
            pw.SizedBox(
              height: plotHeight,
              child: pw.Column(
                children: <pw.Widget>[
                  pw.Container(height: positiveSpace - positiveBar),
                  pw.Container(
                    height: positiveBar,
                    color: PdfColors.blueGrey700,
                  ),
                  pw.Container(
                      height: baselineHeight, color: PdfColors.grey500),
                  pw.Container(
                    height: negativeBar,
                    color: PdfColors.red700,
                  ),
                  pw.Container(height: negativeSpace - negativeBar),
                ],
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              day.label,
              style: pw.TextStyle(fontSize: 6),
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _table(
    List<String> headers,
    List<List<String>> rows, {
    List<double>? columnWeights,
  }) =>
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        columnWidths: columnWeights == null
            ? null
            : <int, pw.TableColumnWidth>{
                for (var index = 0; index < columnWeights.length; index++)
                  index: pw.FlexColumnWidth(columnWeights[index]),
              },
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
        cellPadding: const pw.EdgeInsets.all(5),
        border: pw.TableBorder.all(color: PdfColors.grey300, width: .5),
      );
}
