import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../db/database_helper.dart';
import '../utils/report_date_window.dart';
import 'analytics.dart';

/// Exports the local VAT return for a period as a CSV file.
///
/// This is a MANUAL export for the owner to file with KRA. It is not a filing
/// and carries no legal weight on its own. Values are in minor units.
class TaxExportService {
  static Future<String> exportVatReturnCsv({
    required ReportDateWindow window,
  }) async {
    final DatabaseHelper db = DatabaseHelper.instance;
    final results = await Future.wait<Object>(<Future<Object>>[
      db.salesTotalsFor(since: window.since, until: window.until),
      db.salesByPaymentMethod(since: window.since, until: window.until),
    ]);
    final String csv = buildVatReturnCsv(
      window: window,
      totals: results[0] as DailyTotals,
      paymentMix: results[1] as List<PaymentMixRow>,
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      '${dir.path}/vat-return-${_date(window.since)}-'
      '${_date(window.lastIncludedDay)}.csv',
    );
    await file.writeAsString(csv);
    return file.path;
  }

  static String buildVatReturnCsv({
    required ReportDateWindow window,
    required DailyTotals totals,
    required List<PaymentMixRow> paymentMix,
  }) {
    final buffer = StringBuffer()
      ..writeln('VAT Return Export (LOCAL FIGURES - NOT A FILING)')
      ..writeln(
        'Period,${_date(window.since)} to ${_date(window.lastIncludedDay)}',
      )
      ..writeln('Confirmed sales and returns issued in the selected period.')
      ..writeln('Payment-method rows show gross sales before returns.')
      ..writeln()
      ..writeln('Field,Value (minor units)')
      ..writeln('Gross sales,${totals.grossSalesMinor}')
      ..writeln('Refunds,${totals.refundsMinor}')
      ..writeln('Net receipts,${totals.totalMinor}')
      ..writeln('Taxable sales (net),${totals.taxableMinor}')
      ..writeln('VAT collected (net),${totals.vatMinor}')
      ..writeln('Confirmed sale count,${totals.transactions}')
      ..writeln('Period return count,${totals.refundTransactions}')
      ..writeln()
      ..writeln('Payment method,Gross sales (minor units),Sale count');
    for (final PaymentMixRow row in paymentMix) {
      buffer.writeln(
        '${_csv(row.method)},${row.salesMinor},${row.transactions}',
      );
    }
    return buffer.toString();
  }

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  static String _csv(String value) {
    if (!value.contains(RegExp('[,\\r\\n"]'))) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}
