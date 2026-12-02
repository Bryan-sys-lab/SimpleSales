import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/models.dart';
import '../services/analytics.dart';
import '../services/printer/printer_service.dart';
import '../services/printer/receipt_printer.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/controls.dart';
import '../ui/components/status.dart';
import '../ui/components/surface.dart';
import '../utils/money.dart';

const int kShiftReportLimit = 30;

@immutable
class ShiftReportSnapshot {
  const ShiftReportSnapshot({
    required this.shiftId,
    required this.reportNumber,
    required this.endedAt,
    required this.saleCount,
    required this.gross,
    required this.profit,
    required this.expectedCash,
    required this.countedCash,
    required this.variance,
    required this.vat,
    required this.taxable,
    required this.etimsIssued,
    required this.etimsPending,
    required this.etimsRejected,
    required this.kraActivated,
    required this.paymentMix,
  });

  final int shiftId;
  final int reportNumber;
  final String endedAt;
  final int saleCount;
  final Money gross;
  final Money profit;
  final Money expectedCash;
  final Money countedCash;
  final Money variance;
  final Money vat;
  final Money taxable;
  final int etimsIssued;
  final int etimsPending;
  final int etimsRejected;
  final bool kraActivated;
  final Map<String, int> paymentMix;

  factory ShiftReportSnapshot.fromRow(Map<String, dynamic> row) {
    final raw =
        jsonDecode(row['snapshot_json'] as String) as Map<String, dynamic>;
    int number(String key) => (raw[key] as num?)?.toInt() ?? 0;
    final mix = <String, int>{};
    final rawMix = raw['payment_mix'];
    if (rawMix is Map) {
      for (final entry in rawMix.entries) {
        final value = entry.value;
        mix['${entry.key}'] = value is Map
            ? (value['total_minor'] as num?)?.toInt() ?? 0
            : (value as num?)?.toInt() ?? 0;
      }
    }
    return ShiftReportSnapshot(
      shiftId: number('shift_id'),
      reportNumber: number('report_number'),
      endedAt: raw['ended_at'] as String? ?? row['created_at'] as String? ?? '',
      saleCount: number('sale_count'),
      gross: Money.fromMinor(number('gross_minor')),
      profit: Money.fromMinor(number('profit_minor')),
      expectedCash: Money.fromMinor(number('expected_cash_minor')),
      countedCash: Money.fromMinor(number('counted_cash_minor')),
      variance: Money.fromMinor(number('variance_minor')),
      vat: Money.fromMinor(number('vat_minor')),
      taxable: Money.fromMinor(number('taxable_minor')),
      etimsIssued: number('etims_issued'),
      etimsPending: number('etims_pending'),
      etimsRejected: number('etims_rejected'),
      kraActivated: raw['kra_activated'] == true,
      paymentMix: mix,
    );
  }
}

@immutable
class ShiftReportRow {
  const ShiftReportRow({
    required this.shift,
    required this.grossSales,
    required this.expectedTill,
    required this.variance,
    required this.reconciliationCount,
    required this.latestSale,
    this.reconciliations = const <Reconciliation>[],
    this.zReportNumber,
    this.snapshot,
  });

  final Shift shift;

  final Money grossSales;

  final Money expectedTill;

  final Money? variance;

  final int reconciliationCount;

  final Sale? latestSale;
  final List<Reconciliation> reconciliations;
  final int? zReportNumber;
  final ShiftReportSnapshot? snapshot;

  bool get isOpen => shift.status == 'open';

  int? get id => shift.id;

  String cashierLabel(AppLocalizations l10n) => shift.staffName.trim().isEmpty
      ? l10n.shiftHistoryUnknownCashier
      : shift.staffName;

  String get windowLabel {
    final DateTime? start = _parse(shift.startTime);
    if (start == null) return shift.startTime;
    final DateTime? end = _parse(shift.endTime);
    if (end == null) return DateFormat('d MMM, h:mm a').format(start);
    return '${DateFormat('d MMM, h:mm a').format(start)} – '
        '${DateFormat('h:mm a').format(end)}';
  }

  DateTime? get openedOn => _parse(shift.startTime);

  static DateTime? _parse(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }
}

Future<List<ShiftReportRow>> loadShiftReports(
  List<Shift> shifts,
  List<Sale> sales,
) async {
  final DatabaseHelper db = DatabaseHelper.instance;
  final List<Shift> window = shifts.take(kShiftReportLimit).toList();
  final shiftIds = window.map((shift) => shift.id).whereType<int>().toList();
  final reports = await db.getShiftReports(
    limit: kShiftReportLimit,
    shiftIds: shiftIds,
  );
  final zNumberByShift = <int, int>{
    for (final report in reports)
      if (report['shift_id'] is num && report['report_number'] is num)
        (report['shift_id'] as num).toInt():
            (report['report_number'] as num).toInt(),
  };
  final snapshotByShift = <int, ShiftReportSnapshot>{
    for (final report in reports)
      if (report['shift_id'] is num)
        (report['shift_id'] as num).toInt():
            ShiftReportSnapshot.fromRow(report),
  };

  final List<ShiftReportRow> rows = await Future.wait(
    window.map((Shift shift) async {
      final DateTime? start = ShiftReportRow._parse(shift.startTime);
      final DateTime? end = ShiftReportRow._parse(shift.endTime);
      final int? shiftId = shift.id;

      final List<Object> results = await Future.wait(<Future<Object>>[
        // Gross takings. `until` is exclusive, and an open shift has none, so
        // the window simply runs to now — which is exactly what an open shift
        // means.
        db.salesTotalsFor(since: start, until: end, staffId: shift.staffId),
        db.expectedTillBalance(shift),
        if (shiftId == null)
          Future<Object>.value(const <Reconciliation>[])
        else
          db.getReconciliationsForShift(shiftId),
      ]);

      final DailyTotals gross = results[0] as DailyTotals;
      final List<Reconciliation> reconciliations =
          results[2] as List<Reconciliation>;

      return ShiftReportRow(
        shift: shift,
        grossSales: gross.total,
        expectedTill: results[1] as Money,
        variance:
            reconciliations.isEmpty ? null : reconciliations.first.variance,
        reconciliationCount: reconciliations.length,
        latestSale: _latestSaleIn(sales, shift),
        reconciliations: List<Reconciliation>.unmodifiable(reconciliations),
        zReportNumber: shiftId == null ? null : zNumberByShift[shiftId],
        snapshot: shiftId == null ? null : snapshotByShift[shiftId],
      );
    }),
  );

  return rows;
}

Sale? _latestSaleIn(List<Sale> sales, Shift shift) {
  final DateTime? start = ShiftReportRow._parse(shift.startTime);
  final DateTime? end = ShiftReportRow._parse(shift.endTime);
  if (start == null) return null;
  for (final Sale sale in sales) {
    final DateTime? at = ShiftReportRow._parse(sale.createdAt);
    if (at == null || at.isBefore(start)) continue;
    if (end != null && !at.isBefore(end)) continue;
    if (sale.staffName != shift.staffName) continue;
    return sale;
  }
  return null;
}

class ShiftReportsCard extends StatelessWidget {
  const ShiftReportsCard({
    required this.rows,
    required this.totalShifts,
    required this.onPrint,
    required this.onPrintReport,
    required this.onViewReport,
    required this.onViewReconciliation,
    required this.onExport,
    super.key,
  });

  final List<ShiftReportRow> rows;

  final int totalShifts;

  final void Function(int shiftId, Sale sale) onPrint;
  final void Function(ShiftReportRow row) onPrintReport;
  final void Function(ShiftReportRow row) onViewReport;
  final void Function(ShiftReportRow row) onViewReconciliation;
  final void Function(Shift shift) onExport;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final int hidden = totalShifts - rows.length;

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(
            label: 'Shift and Z reports',
            trailing: CountBadge(
              count: totalShifts,
              noun: totalShifts == 1 ? 'shift' : 'shifts',
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                spacing.md,
                spacing.sm,
                spacing.md,
                spacing.md,
              ),
              child: Text(
                'No shifts have been opened on this till yet.',
                style: AppTypography.of(context).bodyMedium?.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
              ),
            )
          else
            for (int i = 0; i < rows.length; i++)
              _ShiftReportLine(
                row: rows[i],
                showDivider: i != rows.length - 1,
                onPrint: onPrint,
                onPrintReport: onPrintReport,
                onViewReport: onViewReport,
                onViewReconciliation: onViewReconciliation,
                onExport: onExport,
              ),
          if (hidden > 0)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: spacing.md,
                end: spacing.md,
                top: spacing.sm,
                bottom: spacing.md,
              ),
              child: Text(
                'and $hidden earlier '
                '${hidden == 1 ? 'shift' : 'shifts'} not shown',
                style: AppTypography.of(context).bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _ShiftReportLine extends StatelessWidget {
  const _ShiftReportLine({
    required this.row,
    required this.showDivider,
    required this.onPrint,
    required this.onPrintReport,
    required this.onViewReport,
    required this.onViewReconciliation,
    required this.onExport,
  });

  final ShiftReportRow row;
  final bool showDivider;
  final void Function(int shiftId, Sale sale) onPrint;
  final void Function(ShiftReportRow row) onPrintReport;
  final void Function(ShiftReportRow row) onViewReport;
  final void Function(ShiftReportRow row) onViewReconciliation;
  final void Function(Shift shift) onExport;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final int? shiftId = row.id;
    final Sale? sale = row.latestSale;

    final Widget line = Padding(
      padding: EdgeInsetsDirectional.only(
        start: spacing.md,
        end: spacing.md,
        top: spacing.md,
        bottom: spacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // A round badge on the leading edge. A shift that is still open
              // carries a state, so its badge is the pending tone and its own
              // glyph; a closed shift is a plain marker.
              IconBadge(
                icon: row.isOpen
                    ? StatusTone.pending.icon
                    : Icons.receipt_long_outlined,
                tone: row.isOpen ? StatusTone.pending : StatusTone.neutral,
                size: 32,
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      row.windowLabel,
                      style: AppTypography.of(context).titleSmall,
                    ),
                    Text(
                      row.cashierLabel(AppLocalizations.of(context)),
                      style: AppTypography.of(context).bodySmall,
                    ),
                    if (row.zReportNumber != null)
                      Text(
                        'Z report #${row.zReportNumber}',
                        style: AppTypography.of(context).bodySmall?.copyWith(
                              color: colors.onSurfaceMuted,
                            ),
                      ),
                  ],
                ),
              ),
              SizedBox(width: spacing.sm),
              MoneyText(amount: formatMoney(row.grossSales), size: 15),
            ],
          ),
          SizedBox(height: spacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _ExpectedCaption(
                  row: row,
                  onViewReconciliation: () => onViewReconciliation(row),
                ),
              ),
              _ShiftActions(
                row: row,
                onPrint: shiftId != null && sale != null
                    ? () => onPrint(shiftId, sale)
                    : null,
                onPrintReport:
                    row.snapshot == null ? null : () => onPrintReport(row),
                onViewReport:
                    row.snapshot == null ? null : () => onViewReport(row),
                onExport: () => onExport(row.shift),
              ),
            ],
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      label: '${row.windowLabel}, ${row.cashierLabel}, '
          '${formatMoney(row.grossSales)} taken, '
          '${formatMoney(row.expectedTill)} expected in the till, '
          '${_varianceSpoken(row, AppLocalizations.of(context))}',
      excludeSemantics: true,
      child: ExcludeSemantics(
        child: showDivider
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  line,
                  Divider(height: 1, color: colors.outline),
                ],
              )
            : line,
      ),
    );
  }

  static String _varianceSpoken(ShiftReportRow row, AppLocalizations l10n) {
    final Money? variance = row.variance;
    if (variance == null) {
      return row.isOpen
          ? l10n.reportsShiftOpen
          : l10n.reportsShiftNotReconciled;
    }
    if (variance.isZero) return l10n.reportsShiftBalanced;
    return variance.isNegative ? l10n.reportsShiftShort : l10n.reportsShiftOver;
  }
}

class _ExpectedCaption extends StatelessWidget {
  const _ExpectedCaption({
    required this.row,
    required this.onViewReconciliation,
  });

  final ShiftReportRow row;
  final VoidCallback onViewReconciliation;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final Money? variance = row.variance;
    final AppLocalizations l10n = AppLocalizations.of(context);

    final StatusTone tone;
    final String word;
    if (row.isOpen) {
      tone = StatusTone.pending;
      word = l10n.reportsShiftOpen;
    } else if (variance == null) {
      tone = StatusTone.neutral;
      word = l10n.reportsShiftNotReconciled;
    } else if (variance.isZero) {
      tone = StatusTone.success;
      word = l10n.reportsShiftBalanced;
    } else if (variance.isNegative) {
      tone = StatusTone.danger;
      word = l10n.reportsShiftShort;
    } else {
      tone = StatusTone.warning;
      word = l10n.reportsShiftOver;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Text(
                AppLocalizations.of(context)
                    .reportsExpectedTill(formatMoney(row.expectedTill)),
                style: AppTypography.of(context).bodySmall,
              ),
            ),
          ],
        ),
        SizedBox(height: spacing.xs),
        Row(
          children: <Widget>[
            StatusChip(tone: tone, text: word, dense: true),
            if (variance != null && !variance.isZero) ...<Widget>[
              SizedBox(width: spacing.sm),
              MoneyText(
                amount: formatSignedVariance(variance),
                size: 15,
                color: AppColors.of(context).onSurfaceVariant,
              ),
            ],
          ],
        ),
        if (row.reconciliations.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onViewReconciliation,
              icon: const Icon(Icons.receipt_long_outlined),
              label: Text(
                AppLocalizations.of(context).reportsViewReconciliation,
              ),
            ),
          ),
      ],
    );
  }
}

String formatSignedVariance(Money variance) {
  if (variance.isZero) return formatMoney(Money.zero);
  return '${variance.isNegative ? '−' : '+'}${formatMoney(variance.abs)}';
}

class _ShiftActions extends StatelessWidget {
  const _ShiftActions({
    required this.row,
    required this.onPrint,
    required this.onPrintReport,
    required this.onViewReport,
    required this.onExport,
  });

  final ShiftReportRow row;
  final VoidCallback? onPrint;
  final VoidCallback? onPrintReport;
  final VoidCallback? onViewReport;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final bool printable = onPrint != null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          button: true,
          label: printable
              ? 'Reprint the last receipt in this shift'
              : 'No receipt to reprint in this shift',
          child: IconButton(
            tooltip: printable
                ? 'Reprint the last receipt in this shift'
                : 'No receipt to reprint in this shift',
            onPressed: onPrint,
            icon: const Icon(Icons.print_outlined),
          ),
        ),
        Semantics(
          button: true,
          label: onPrintReport == null
              ? 'No Z report to reprint'
              : 'Reprint Z report',
          child: IconButton(
            tooltip: onPrintReport == null
                ? 'No Z report to reprint'
                : 'Reprint Z report',
            onPressed: onPrintReport,
            icon: const Icon(Icons.summarize_outlined),
          ),
        ),
        Semantics(
          button: true,
          label: onViewReport == null
              ? 'No Z report details'
              : 'View Z report details',
          child: IconButton(
            tooltip: onViewReport == null
                ? 'No Z report details'
                : 'View Z report details',
            onPressed: onViewReport,
            icon: const Icon(Icons.visibility_outlined),
          ),
        ),
        SizedBox(width: spacing.xs),
        Semantics(
          button: true,
          label: 'Export sales from this shift',
          child: IconButton(
            tooltip: 'Export sales from this shift',
            onPressed: onExport,
            icon: const Icon(Icons.ios_share),
          ),
        ),
      ],
    );
  }
}

String printerAdviceFor(PrintResult result) => switch (result.failure) {
      PrinterFailure.notPaired =>
        'Pair the printer from this phone\'s Bluetooth settings.',
      PrinterFailure.permissionDenied ||
      PrinterFailure.permissionPermanentlyDenied =>
        'Allow Bluetooth for the app in the phone\'s app settings.',
      _ => 'Check the printer is switched on and in range, then try again.',
    };
