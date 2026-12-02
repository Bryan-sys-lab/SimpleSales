import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/analytics.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/controls.dart';
import '../ui/components/status.dart';
import '../ui/components/surface.dart';
import '../utils/money.dart';

class ReportsOverviewHero extends StatelessWidget {
  const ReportsOverviewHero({
    super.key,
    required this.totals,
    required this.previousTotals,
    required this.currentPeriod,
    required this.previousStart,
    required this.previousEnd,
  });

  final DailyTotals totals;
  final DailyTotals? previousTotals;
  final String currentPeriod;
  final String previousStart;
  final String previousEnd;

  String _change(AppLocalizations l10n, DailyTotals previous) {
    final int difference = totals.totalMinor - previous.totalMinor;
    if (previous.totalMinor > 0) {
      final double percent = difference / previous.totalMinor * 100;
      final String sign = percent > 0
          ? '+'
          : percent < 0
              ? '−'
              : '';
      return l10n.reportsPeriodChange(
        '$sign${percent.abs().toStringAsFixed(1)}%',
      );
    }
    final String signedAmount = difference == 0
        ? formatMoney(Money.zero)
        : '${difference > 0 ? '+' : '−'}'
            '${formatMoney(Money.fromMinor(difference.abs()))}';
    return l10n.reportsPeriodChange(signedAmount);
  }

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final type = AppTypography.of(context);
    final DailyTotals? previous = previousTotals;
    final List<_ReportHeroMetric> metrics = <_ReportHeroMetric>[
      _ReportHeroMetric(
        label: l10n.reportsGrossProfit,
        value: formatMoney(totals.profit),
        caption: l10n.reportsGrossProfitBasis,
      ),
      _ReportHeroMetric(
        label: l10n.reportsNetProfit,
        value: formatMoney(totals.netProfit),
        caption: l10n.reportsPostedExpenses(
          formatMoney(Money.fromMinor(totals.expensesMinor)),
        ),
      ),
      _ReportHeroMetric(
        label: l10n.reportsSaleReceipts,
        value: '${totals.transactions}',
      ),
      _ReportHeroMetric(
        label: l10n.reportsAverageReceipt,
        value: formatMoney(totals.averageBasket),
        caption: l10n.reportsAverageReceiptBasis,
      ),
      _ReportHeroMetric(
        label: l10n.reportsRefunds,
        value: formatMoney(totals.refunds),
        caption: l10n.reportsRefundsBasis,
      ),
      _ReportHeroMetric(
        label: l10n.reportsNetMargin,
        value: totals.totalMinor > 0
            ? '${totals.netMarginPct.toStringAsFixed(1)}%'
            : '—',
        caption: l10n.reportsNetMarginBasis,
      ),
    ];

    return SurfaceCard(
      accentEdge: true,
      padding: EdgeInsets.all(spacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding: EdgeInsets.all(spacing.sm),
                decoration: BoxDecoration(
                  color: colors.surfaceSunken,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.account_balance_wallet_outlined,
                  color: colors.accent,
                ),
              ),
              SizedBox(width: spacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.reportsOverviewHeroTitle,
                      style: type.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      currentPeriod,
                      style: type.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          MoneyText(amount: formatMoney(totals.total), size: 32),
          SizedBox(height: spacing.xs),
          Text(
            l10n.reportsNetReceiptsBasis,
            style: type.bodySmall?.copyWith(color: colors.onSurfaceMuted),
          ),
          SizedBox(height: spacing.md),
          if (previous != null) ...<Widget>[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusChip(
                tone: StatusTone.neutral,
                text: _change(l10n, previous),
              ),
            ),
            SizedBox(height: spacing.xs),
            Text(
              l10n.reportsPreviousPeriodValue(
                previousStart,
                previousEnd,
                formatMoney(previous.total),
              ),
              style: type.bodySmall?.copyWith(color: colors.onSurfaceMuted),
            ),
          ] else
            Text(
              l10n.reportsComparisonUnavailable,
              style: type.bodySmall?.copyWith(color: colors.onSurfaceMuted),
            ),
          SizedBox(height: spacing.md),
          Divider(color: colors.outline),
          SizedBox(height: spacing.sm),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final int columns = constraints.maxWidth >= 680 ? 3 : 2;
              final double itemWidth =
                  (constraints.maxWidth - spacing.sm * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing.sm,
                runSpacing: spacing.md,
                children: <Widget>[
                  for (final _ReportHeroMetric metric in metrics)
                    SizedBox(
                      width: itemWidth,
                      child: _ReportHeroMetricView(metric: metric),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

@immutable
class _ReportHeroMetric {
  const _ReportHeroMetric({
    required this.label,
    required this.value,
    this.caption,
  });

  final String label;
  final String value;
  final String? caption;
}

class _ReportHeroMetricView extends StatelessWidget {
  const _ReportHeroMetricView({required this.metric});

  final _ReportHeroMetric metric;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppColors.of(context);
    final AppSpacing spacing = AppSpacing.of(context);
    final type = AppTypography.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceSunken,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              metric.label,
              style: type.labelMedium?.copyWith(color: colors.onSurfaceMuted),
            ),
            SizedBox(height: spacing.xs),
            Text(
              metric.value,
              style: AppTypography.money(context, size: 18)
                  .copyWith(color: colors.onSurface),
              softWrap: true,
            ),
            if (metric.caption != null) ...<Widget>[
              SizedBox(height: spacing.xs),
              Text(
                metric.caption!,
                style: type.labelSmall?.copyWith(
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
