import 'package:duka_pos/services/analytics.dart';
import 'package:duka_pos/services/tax_export_service.dart';
import 'package:duka_pos/utils/report_date_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('VAT CSV shows period refunds and net taxable totals', () {
    final String csv = TaxExportService.buildVatReturnCsv(
      window: ReportDateWindow.inclusive(
        start: DateTime(2025, 2, 1),
        end: DateTime(2025, 2, 28),
      ),
      totals: const DailyTotals(
        totalMinor: 750,
        grossTotalMinor: 1000,
        refundsMinor: 250,
        refundTransactions: 1,
        transactions: 2,
        averageMinor: 500,
        profitMinor: 300,
        vatMinor: 100,
        taxableMinor: 650,
      ),
      paymentMix: const <PaymentMixRow>[
        PaymentMixRow(
          method: 'cash, manual',
          salesMinor: 600,
          transactions: 1,
        ),
      ],
    );

    expect(csv, contains('Period,2025-02-01 to 2025-02-28'));
    expect(csv, contains('Gross sales,1000'));
    expect(csv, contains('Refunds,250'));
    expect(csv, contains('Net receipts,750'));
    expect(csv, contains('Taxable sales (net),650'));
    expect(csv, contains('VAT collected (net),100'));
    expect(csv, contains('"cash, manual",600,1'));
  });
}
