import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../app_brand.dart';
import '../db/database_helper.dart';
import '../services/analytics.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/models.dart';
import '../routing/routes.dart';
import '../services/app_state.dart';
import '../services/roles.dart';
import '../services/excel_service.dart';
import '../services/business_report_pdf_service.dart';
import '../services/business_report_section.dart';
import '../services/business_report_workbook_service.dart';
import '../services/printer/printer_config.dart';
import '../services/printer/receipt_printer.dart';
import '../services/receipt_actions_service.dart';
import '../services/printer/shift_report_builder.dart';
import '../services/shift_report_pdf_service.dart';
import '../services/session_refresh_mixin.dart';
import '../theme/app_colors.dart';
import '../theme/app_haptics.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/status.dart';
import '../ui/components/controls.dart';
import '../ui/components/states.dart';
import '../ui/components/surface.dart';
import '../ui/layout/page.dart';
import '../ui/layout/scrollable_header_tab_page.dart';
import '../utils/money.dart';
import '../utils/report_date_window.dart';
import '../utils/report_overview_trend.dart';
import '../utils/report_product_sort.dart';
import '../widgets/chart.dart';
import '../widgets/reports_overview_hero.dart';
import 'reports_shifts.dart';

const int kRecentSalesLimit = 50;

enum ReportsRange {
  month(30),
  quarter(90),
  year(365),
  custom(null);

  const ReportsRange(this.days);
  final int? days;
}

@immutable
class StaffTakings {
  const StaffTakings({
    required this.staffName,
    required this.transactions,
    required this.total,
    required this.profit,
  });

  final String staffName;
  final int transactions;

  final Money total;
  final Money profit;

  Money get averageReceipt => transactions <= 0
      ? Money.zero
      : Money.fromMinor((total.minorUnits / transactions).round());
}

@immutable
class ReportsData {
  const ReportsData({
    required this.sales,
    required this.shifts,
    required this.totalShifts,
    required this.staff,
    required this.noSaleOpens,
    this.totals,
    this.previousTotals,
    this.dailyTrend = const <DateBucket>[],
    this.unavailableSections = const <String>[],
  });

  static const ReportsData empty = ReportsData(
    sales: <Sale>[],
    shifts: <ShiftReportRow>[],
    totalShifts: 0,
    staff: <StaffTakings>[],
    noSaleOpens: 0,
    totals: null,
    previousTotals: null,
    dailyTrend: <DateBucket>[],
    unavailableSections: <String>[],
  );

  final List<Sale> sales;
  final List<ShiftReportRow> shifts;
  final int totalShifts;
  final List<StaffTakings> staff;
  final int noSaleOpens;
  final DailyTotals? totals;
  final DailyTotals? previousTotals;
  final List<DateBucket> dailyTrend;
  final List<String> unavailableSections;

  bool get isUnrecorded =>
      sales.isEmpty &&
      shifts.isEmpty &&
      noSaleOpens == 0 &&
      totals == null &&
      unavailableSections.isEmpty;
}

sealed class ReportsView {
  const ReportsView();
}

final class ReportsLoading extends ReportsView {
  const ReportsLoading(this.previous);
  final ReportsData previous;
}

final class ReportsFailure extends ReportsView {
  const ReportsFailure(this.message);
  final String message;
}

final class ReportsReady extends ReportsView {
  const ReportsReady(this.data);
  final ReportsData data;
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin, SessionRefresh<ReportsScreen> {
  final ExcelService _excel = ExcelService();
  final TextEditingController _search = TextEditingController();
  late final TabController _tabs = TabController(
    length: _ReportTab.values.length,
    vsync: this,
  );

  ReportsView _view = const ReportsLoading(ReportsData.empty);
  ReportsData _shown = ReportsData.empty;
  List<Map<String, dynamic>> _cupSales = const <Map<String, dynamic>>[];
  List<ProductSalesRow> _topMovers = const <ProductSalesRow>[];
  List<PaymentMixRow> _paymentMix = const <PaymentMixRow>[];
  List<ReportCashier> _cashiers = const <ReportCashier>[];
  Set<int>? _productSaleIds;
  Set<int>? _paymentSaleIds;
  ReportTrendMetric _trendMetric = ReportTrendMetric.netReceipts;
  ReportProductSort _productSort = ReportProductSort.revenue;
  int? _selectedTrendIndex;
  ReportTrendBucket? _salesFilterBucket;
  int? _selectedCashierId;
  int? _selectedProductId;
  String? _selectedProductLabel;
  String? _selectedPaymentMethod;
  String _query = '';
  ReportsRange _range = ReportsRange.month;
  DateTime _rangeAnchor = DateTime.now();
  DateTimeRange? _customRange;

  ReportDateWindow get _reportWindow {
    final custom = _customRange;
    if (custom != null) {
      return ReportDateWindow.inclusive(
        start: custom.start,
        end: custom.end,
      );
    }
    return ReportDateWindow.trailingDays(
      anchor: _rangeAnchor,
      days: _range.days ?? 30,
    );
  }

  DateTime get _reportSince => _reportWindow.since;
  DateTime get _reportUntil => _reportWindow.until;
  DateTime get _reportLastDay => _reportWindow.lastIncludedDay;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  void clearForSession() {
    _view = const ReportsLoading(ReportsData.empty);
    _shown = ReportsData.empty;
    _cupSales = const <Map<String, dynamic>>[];
    _topMovers = const <ProductSalesRow>[];
    _paymentMix = const <PaymentMixRow>[];
    _cashiers = const <ReportCashier>[];
    _productSaleIds = null;
    _paymentSaleIds = null;
    _trendMetric = ReportTrendMetric.netReceipts;
    _productSort = ReportProductSort.revenue;
    _selectedTrendIndex = null;
    _salesFilterBucket = null;
    _selectedCashierId = null;
    _selectedProductId = null;
    _selectedProductLabel = null;
    _selectedPaymentMethod = null;
    _query = '';
    _search.clear();
  }

  @override
  Future<void> reloadFromSession() => _load();

  Future<void> _load() async {
    final AppState state = context.read<AppState>();
    if (_customRange == null) {
      final now = DateTime.now();
      _rangeAnchor = DateTime(now.year, now.month, now.day);
    }
    final DateTime since = _reportSince;
    final DateTime until = _reportUntil;
    final ReportDateWindow previousWindow = _reportWindow.immediatelyPrevious;
    final int? staffId = state.analyticsStaffId ?? _selectedCashierId;
    final DatabaseHelper db = DatabaseHelper.instance;
    final unavailableSections = <String>[];
    final int? productId = _selectedProductId;
    final String? paymentMethod = _selectedPaymentMethod;

    Future<T> load<T>(
      String section,
      Future<T> Function() query,
      T fallback,
    ) async {
      try {
        return await query();
      } catch (_) {
        unavailableSections.add(section);
        return fallback;
      }
    }

    final List<ReportCashier> cashiers = state.analyticsStaffId == null
        ? await load<List<ReportCashier>>(
            'cashier filters',
            db.getReportCashiers,
            const <ReportCashier>[],
          )
        : const <ReportCashier>[];
    final List<Sale> sales = await load<List<Sale>>(
      'sales',
      () => db.getSales(
        since: since,
        until: until,
        staffId: staffId,
        withItems: false,
      ),
      const <Sale>[],
    );
    final List<Shift> shifts = await load<List<Shift>>(
      'shifts',
      () => db.getShifts(
        staffId: staffId,
        from: since,
        until: until,
      ),
      const <Shift>[],
    );
    final List<Map<String, dynamic>> drawerEvents =
        await load<List<Map<String, dynamic>>>(
      'drawer events',
      () => db.getDrawerEvents(
        staffId: staffId,
        since: since,
        until: until,
      ),
      const <Map<String, dynamic>>[],
    );
    final List<Map<String, dynamic>> cupSales = await load(
      'cup sales',
      () => db.cupSales(
        since: since,
        until: until,
        staffId: staffId,
      ),
      const <Map<String, dynamic>>[],
    );
    final List<ProductSalesRow> topMovers = await load<List<ProductSalesRow>>(
      'top products',
      () => db.topProducts(
        since: since,
        until: until,
        staffId: staffId,
        limit: null,
      ),
      const <ProductSalesRow>[],
    );
    final List<PaymentMixRow> paymentMix = await load<List<PaymentMixRow>>(
      'payment methods',
      () => db.salesTenderMix(
        since: since,
        until: until,
        staffId: staffId,
      ),
      const <PaymentMixRow>[],
    );
    final Set<int>? productSaleIds = productId == null
        ? null
        : await load<Set<int>>(
            'product sales filter',
            () => db.saleIdsForProduct(
              productId: productId,
              since: since,
              until: until,
              staffId: staffId,
            ),
            const <int>{},
          );
    final Set<int>? paymentSaleIds = paymentMethod == null
        ? null
        : await load<Set<int>>(
            'payment method sales filter',
            () => db.saleIdsForPaymentMethod(
              method: paymentMethod,
              since: since,
              until: until,
              staffId: staffId,
            ),
            const <int>{},
          );
    final DailyTotals? totals = await load<DailyTotals?>(
      'financial summary',
      () => db.salesTotalsFor(
        since: since,
        until: until,
        staffId: staffId,
      ),
      null,
    );
    final DailyTotals? previousTotals = await load<DailyTotals?>(
      'previous-period comparison',
      () => db.salesTotalsFor(
        since: previousWindow.since,
        until: previousWindow.until,
        staffId: staffId,
      ),
      null,
    );
    final List<DateBucket> dailyTrend = await load<List<DateBucket>>(
      'daily trend',
      () => db.salesByDay(
        since: since,
        until: until,
        staffId: staffId,
      ),
      const <DateBucket>[],
    );

    final List<ShiftReportRow> shiftRows = await load<List<ShiftReportRow>>(
      'shift reports',
      () => loadShiftReports(shifts, sales),
      const <ShiftReportRow>[],
    );
    if (!mounted) return;
    setState(() {
      _cashiers = cashiers;
      _cupSales = cupSales;
      _topMovers = topMovers;
      _paymentMix = paymentMix;
      _productSaleIds = productSaleIds;
      _paymentSaleIds = paymentSaleIds;
      _selectedTrendIndex = null;
      _shown = _filter(
        ReportsData(
          sales: sales,
          shifts: shiftRows,
          totalShifts: shifts.length,
          staff: _takingsByStaff(sales),
          noSaleOpens: drawerEvents
              .where((row) => row['event_type'] == 'no_sale')
              .length,
          totals: totals,
          previousTotals: previousTotals,
          dailyTrend: dailyTrend,
          unavailableSections: List<String>.unmodifiable(unavailableSections),
        ),
      );
      _view = ReportsReady(_shown);
    });
  }

  static List<StaffTakings> _takingsByStaff(List<Sale> sales) {
    final Map<String, Map<String, Object>> byStaff =
        <String, Map<String, Object>>{};
    for (final Sale s in sales) {
      final Map<String, Object> m = byStaff.putIfAbsent(
        s.staffName,
        () =>
            <String, Object>{'n': 0, 'total': Money.zero, 'profit': Money.zero},
      );
      m['n'] = (m['n']! as int) + 1;
      m['total'] = (m['total']! as Money) + s.total;
      m['profit'] = (m['profit']! as Money) + s.profit;
    }
    final List<StaffTakings> rows = <StaffTakings>[
      for (final MapEntry<String, Map<String, Object>> e in byStaff.entries)
        StaffTakings(
          staffName: e.key,
          transactions: e.value['n']! as int,
          total: e.value['total']! as Money,
          profit: e.value['profit']! as Money,
        ),
    ]..sort((StaffTakings a, StaffTakings b) => b.total.compareTo(a.total));
    return rows;
  }

  static ReportsData _filter(ReportsData data) {
    return data;
  }

  void _setQuery(String value) {
    if (value == _query) return;
    setState(() => _query = value);
  }

  void _setTrendMetric(ReportTrendMetric metric) {
    if (metric == _trendMetric) return;
    setState(() {
      _trendMetric = metric;
      _selectedTrendIndex = null;
    });
  }

  Future<void> _setCashier(int? staffId) async {
    if (_selectedCashierId == staffId) return;
    setState(() {
      _selectedCashierId = staffId;
      _salesFilterBucket = null;
      _view = ReportsLoading(_shown);
    });
    await _load();
  }

  Future<void> _setProduct(int? productId) async {
    if (_selectedProductId == productId) return;
    String? productName;
    for (final ProductSalesRow row in _topMovers) {
      if (row.productId == productId) {
        productName = row.productName;
        break;
      }
    }
    setState(() {
      _selectedProductId = productId;
      _selectedProductLabel = productName;
      _productSaleIds = null;
      _view = ReportsLoading(_shown);
    });
    await _load();
  }

  Future<void> _setPaymentMethod(String? method) async {
    if (_selectedPaymentMethod == method) return;
    setState(() {
      _selectedPaymentMethod = method;
      _paymentSaleIds = null;
      _view = ReportsLoading(_shown);
    });
    await _load();
  }

  void _setProductSort(ReportProductSort sort) {
    if (_productSort == sort) return;
    setState(() => _productSort = sort);
  }

  Future<void> _resetFilters() async {
    final DateTime now = DateTime.now();
    setState(() {
      _range = ReportsRange.month;
      _rangeAnchor = DateTime(now.year, now.month, now.day);
      _customRange = null;
      _selectedCashierId = null;
      _selectedProductId = null;
      _selectedProductLabel = null;
      _selectedPaymentMethod = null;
      _productSaleIds = null;
      _paymentSaleIds = null;
      _salesFilterBucket = null;
      _query = '';
      _search.clear();
      _view = ReportsLoading(_shown);
    });
    await _load();
  }

  void _viewSalesForTrendBucket(ReportTrendBucket bucket) {
    setState(() => _salesFilterBucket = bucket);
    _tabs.animateTo(_ReportTab.sales.index);
  }

  int? get _effectiveStaffId =>
      context.read<AppState>().analyticsStaffId ?? _selectedCashierId;

  bool _matches(String staffName) =>
      _query.trim().isEmpty ||
      staffName.toLowerCase().contains(_query.trim().toLowerCase());

  List<Sale> get _matchingSales =>
      (_view is ReportsReady ? (_view as ReportsReady).data.sales : <Sale>[])
          .where((Sale sale) {
        if (!_matches(sale.staffName)) return false;
        if (_selectedPaymentMethod != null &&
            (sale.id == null ||
                !(_paymentSaleIds?.contains(sale.id) ?? false))) {
          return false;
        }
        if (_selectedProductId != null &&
            (sale.id == null ||
                !(_productSaleIds?.contains(sale.id) ?? false))) {
          return false;
        }
        final ReportTrendBucket? bucket = _salesFilterBucket;
        if (bucket == null) return true;
        final DateTime? at = DateTime.tryParse(sale.createdAt)?.toLocal();
        return at != null && bucket.containsTimestamp(at);
      }).toList();

  List<Sale> get _visibleSales =>
      _matchingSales.take(kRecentSalesLimit).toList();

  List<ShiftReportRow> get _visibleShifts => (_view is ReportsReady
          ? (_view as ReportsReady).data.shifts
          : <ShiftReportRow>[])
      .where((ShiftReportRow r) =>
          _matches(r.cashierLabel(AppLocalizations.of(context))))
      .toList();

  List<StaffTakings> get _visibleStaff => (_view is ReportsReady
          ? (_view as ReportsReady).data.staff
          : <StaffTakings>[])
      .where((StaffTakings s) => _matches(s.staffName))
      .toList();

  List<ProductSalesRow> get _sortedProducts {
    return sortReportProducts(_topMovers, _productSort);
  }

  int get _productRevenueTotal =>
      _topMovers.fold<int>(0, (int sum, row) => sum + row.revenueMinor);

  String _productShareLabel(ProductSalesRow row, int totalRevenueMinor) {
    final double? share = reportProductRevenueShare(row, totalRevenueMinor);
    return share == null ? '—' : '${share.toStringAsFixed(1)}%';
  }

  int get _confirmedPaymentTotal =>
      _paymentMix.fold<int>(0, (int sum, row) => sum + row.salesMinor);

  String? get _selectedCashierName {
    for (final ReportCashier cashier in _cashiers) {
      if (cashier.staffId == _selectedCashierId) return cashier.name;
    }
    return null;
  }

  String? get _selectedProductName {
    for (final ProductSalesRow row in _topMovers) {
      if (row.productId == _selectedProductId) return row.productName;
    }
    return _selectedProductLabel;
  }

  List<String> get _paymentMethods {
    final methods = <String>{
      for (final PaymentMixRow row in _paymentMix) row.method,
      if (_selectedPaymentMethod != null) _selectedPaymentMethod!,
      if (_view case ReportsReady(data: final ReportsData data))
        for (final Sale sale in data.sales) sale.paymentMethod,
    }.toList()
      ..sort((a, b) => a.compareTo(b));
    return methods;
  }

  bool get _hasActiveFilters =>
      _customRange != null ||
      _range != ReportsRange.month ||
      _selectedCashierId != null ||
      _selectedProductId != null ||
      _selectedPaymentMethod != null ||
      _salesFilterBucket != null ||
      _query.trim().isNotEmpty;

  Future<void> _showShiftSummary() async {
    await context.push(Routes.shift);
    if (!mounted) return;
    await _load();
  }

  Future<void> _exportSales() async {
    final file = await _excel.exportEncryptedSales(
      since: _reportSince,
      until: _reportUntil,
      staffId: _effectiveStaffId,
    );
    await _excel.shareFile(file);
  }

  Future<void> _exportPdf() async {
    final AppState state = context.read<AppState>();
    final Set<BusinessReportSection>? sections = await _chooseReportSections();
    if (sections == null || !mounted) return;
    final file = await BusinessReportPdfService().export(
      window: _reportWindow,
      staffId: _effectiveStaffId,
      shopName: state.owner?.shopName ?? SimplePosBrand.appName,
      sections: sections,
    );
    await _excel.shareFile(file);
  }

  Future<void> _exportWorkbook() async {
    final AppState state = context.read<AppState>();
    final Set<BusinessReportSection>? sections = await _chooseReportSections();
    if (sections == null || !mounted) return;
    final file = await BusinessReportWorkbookService().export(
      window: _reportWindow,
      sections: sections,
      staffId: _effectiveStaffId,
      shopName: state.owner?.shopName ?? SimplePosBrand.appName,
    );
    await _excel.shareFile(file);
  }

  Future<Set<BusinessReportSection>?> _chooseReportSections() {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Set<BusinessReportSection> selected =
        BusinessReportSection.all.toSet();
    return showDialog<Set<BusinessReportSection>>(
      context: context,
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext dialogContext, StateSetter setDialogState) =>
            AlertDialog(
          title: Text(l10n.reportsChooseSections),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(l10n.reportsSectionsHint),
                  ),
                  for (final section in BusinessReportSection.values)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(_sectionLabel(l10n, section)),
                      value: selected.contains(section),
                      onChanged: (bool? value) => setDialogState(() {
                        if (value == true) {
                          selected.add(section);
                        } else {
                          selected.remove(section);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(
                        dialogContext,
                        Set<BusinessReportSection>.of(selected),
                      ),
              child: Text(l10n.reportsExportSelected),
            ),
          ],
        ),
      ),
    );
  }

  static String _sectionLabel(
    AppLocalizations l10n,
    BusinessReportSection section,
  ) =>
      switch (section) {
        BusinessReportSection.summary => l10n.reportsSectionSummary,
        BusinessReportSection.daily => l10n.reportsSectionDaily,
        BusinessReportSection.products => l10n.reportsSectionProducts,
        BusinessReportSection.staff => l10n.reportsSectionStaff,
        BusinessReportSection.payments => l10n.reportsSectionPayments,
        BusinessReportSection.shifts => l10n.reportsSectionShifts,
        BusinessReportSection.drawer => l10n.reportsSectionDrawer,
        BusinessReportSection.audit => l10n.reportsSectionAudit,
      };

  Future<void> _setRange(ReportsRange range) async {
    if (range == ReportsRange.custom) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final initial = _customRange ??
          DateTimeRange(
            start: today.subtract(const Duration(days: 29)),
            end: today,
          );
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: today,
        initialDateRange: initial,
      );
      if (!mounted || picked == null) return;
      setState(() {
        _range = ReportsRange.custom;
        _customRange = DateTimeRange(
          start: DateTime(
            picked.start.year,
            picked.start.month,
            picked.start.day,
          ),
          end: DateTime(picked.end.year, picked.end.month, picked.end.day),
        );
        _salesFilterBucket = null;
        _selectedProductId = null;
        _selectedProductLabel = null;
        _productSaleIds = null;
      });
      await _load();
      return;
    }
    if (range == _range && _customRange == null) return;
    setState(() {
      _range = range;
      _customRange = null;
      _salesFilterBucket = null;
      _selectedProductId = null;
      _selectedProductLabel = null;
      _productSaleIds = null;
      final now = DateTime.now();
      _rangeAnchor = DateTime(now.year, now.month, now.day);
    });
    await _load();
  }

  Future<void> _exportShift(Shift shift) async {
    final int? shiftId = shift.id;
    if (shiftId == null) return;
    final String shopName =
        context.read<AppState>().owner?.shopName ?? SimplePosBrand.appName;
    final row = await DatabaseHelper.instance.getShiftReport(shiftId);
    if (row == null) {
      // Open shifts have no immutable Z snapshot yet; do not silently export
      // the rest of the shop as if it belonged to this shift.
      return;
    }
    final file = await ShiftReportPdfService().export(
      report: ShiftReportSnapshot.fromRow(row),
      shopName: shopName,
    );
    await _excel.shareFile(file);
  }

  Future<void> _reprint(Sale sale) async {
    final int? id = sale.id;
    if (id == null) return;
    final PrinterConfig config = await PrinterConfig.load();
    if (!mounted) return;
    if (!config.isConfigured) {
      showAppSnackBar(
        context,
        message: AppLocalizations.of(context).reportsPrinterOffPairFirst,
      );
      return;
    }
    showAppSnackBar(
      context,
      message: AppLocalizations.of(context).reportsSendingToPrinter,
    );
    final PrintResult result =
        await ReceiptActionsService.instance.printReceipt(context, id);
    if (!mounted) return;
    if (result.printed) {
      showAppSnackBar(
        context,
        message: AppLocalizations.of(context).reportsReceiptReprinted,
      );
      return;
    }
    if (result.outcome == PrintOutcome.disabled) {
      showAppSnackBar(
        context,
        message: AppLocalizations.of(context).reportsPrinterOff,
      );
      return;
    }
    showAppSnackBar(
      context,
      message: AppLocalizations.of(context)
          .reportsPrintFailedWith(printerAdviceFor(result)),
    );
  }

  void _reprintShift(int shiftId, Sale sale) {
    HapticTheme.of(context).fire(HapticEvent.commit);
    _reprint(sale);
  }

  Future<void> _reprintZReport(ShiftReportRow row) async {
    final snapshot = row.snapshot;
    if (snapshot == null) return;
    final config = await PrinterConfig.load();
    if (!mounted) return;
    final result = await ReceiptPrinter().printDocument(
      lines: buildShiftReportLines(snapshot),
      config: config,
    );
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: result.printed
          ? 'Z report #${snapshot.reportNumber} reprinted'
          : result.outcome == PrintOutcome.disabled
              ? AppLocalizations.of(context).reportsPrinterOff
              : 'Z report could not be printed: ${printerAdviceFor(result)}',
    );
  }

  Future<void> _viewZReport(ShiftReportRow row) async {
    final ShiftReportSnapshot? report = row.snapshot;
    if (report == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
            '${AppLocalizations.of(context).reportsZReport} #${report.reportNumber}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _reportMetric('Sales', '${report.saleCount}'),
              _reportMetric('Taxable sales', formatMoney(report.taxable)),
              _reportMetric('VAT captured', formatMoney(report.vat)),
              _reportMetric('eTIMS issued', '${report.etimsIssued}'),
              _reportMetric('eTIMS pending', '${report.etimsPending}'),
              _reportMetric('eTIMS rejected', '${report.etimsRejected}'),
              const Divider(),
              Text(
                report.kraActivated
                    ? 'KRA comparison is available for this report.'
                    : 'KRA comparison unavailable: KRA eTIMS is not activated. '
                        'These are local VAT figures, not a filing.',
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.of(context).reportsDone),
          ),
        ],
      ),
    );
  }

  Future<void> _viewReconciliation(ShiftReportRow row) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l10n.reportsReconciliationDetails),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${row.cashierLabel(l10n)} · ${row.windowLabel}',
                  style: AppTypography.of(context).bodySmall,
                ),
                SizedBox(height: AppSpacing.of(context).md),
                if (row.reconciliations.isEmpty)
                  Text(l10n.reportsNoReconciliationDetails)
                else ...<Widget>[
                  if (row.reconciliations.length > 1)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: AppSpacing.of(context).sm,
                      ),
                      child: Text(
                        l10n.reportsReconciliationHistoryTitle,
                        style: AppTypography.of(context).titleSmall,
                      ),
                    ),
                  for (int index = 0;
                      index < row.reconciliations.length;
                      index++) ...<Widget>[
                    if (index > 0) const Divider(),
                    Builder(
                      builder: (BuildContext context) {
                        final Reconciliation reconciliation =
                            row.reconciliations[index];
                        final DateTime? recordedAt =
                            DateTime.tryParse(reconciliation.recordedAt);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              l10n.reportsReconciliationRecordedAt(
                                recordedAt == null
                                    ? reconciliation.recordedAt
                                    : DateFormat('d MMM yyyy, h:mm a')
                                        .format(recordedAt),
                              ),
                              style: AppTypography.of(context).bodySmall,
                            ),
                            SizedBox(height: AppSpacing.of(context).xs),
                            _reportMetric(
                              l10n.reportsExpectedCash,
                              formatMoney(reconciliation.expectedCash),
                            ),
                            _reportMetric(
                              l10n.reportsCountedCash,
                              formatMoney(reconciliation.countedCash),
                            ),
                            _reportMetric(
                              l10n.reportsVariance,
                              formatSignedVariance(reconciliation.variance),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.reportsDone),
          ),
        ],
      ),
    );
  }

  Widget _reportMetric(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[Text(label), Text(value)],
        ),
      );

  Future<void> _exportFromShift(Shift shift) async {
    HapticTheme.of(context).fire(HapticEvent.commit);
    await _exportShift(shift);
  }

  @override
  Widget build(BuildContext context) => _body(context);

  Widget _body(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);

    return switch (_view) {
      ReportsLoading() => AdaptivePage(
          padding: EdgeInsets.zero,
          child: const SkeletonList(itemCount: 6),
        ),
      ReportsFailure(message: final String message) => AdaptivePage(
          child: ErrorStateView(
            message: message,
            retryLabel: 'Try again',
            onRetry: () => _load(),
          ),
        ),
      ReportsReady(data: final ReportsData data) =>
        _readyBody(context, data, colors, spacing),
    };
  }

  Widget _readyBody(
    BuildContext context,
    ReportsData data,
    AppColors colors,
    AppSpacing spacing,
  ) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final MaterialLocalizations dateL10n = MaterialLocalizations.of(context);
    final List<ShiftReportRow> shifts = _visibleShifts;
    final List<Sale> sales = _visibleSales;
    final List<StaffTakings> staff = _visibleStaff;
    final List<ProductSalesRow> sortedProducts = _sortedProducts;
    final int productRevenueTotal = _productRevenueTotal;
    String rangeLabel(ReportsRange range) => switch (range) {
          ReportsRange.month => l10n.reportsRangeDays(30),
          ReportsRange.quarter => l10n.reportsRangeDays(90),
          ReportsRange.year => l10n.reportsRangeYear,
          ReportsRange.custom => l10n.reportsRangeCustom,
        };

    if (data.isUnrecorded) {
      return AdaptivePage(
        child: EmptyStateView(
          kind: EmptyKind.collection,
          title: l10n.reportsNoSalesTitle,
          message: l10n.reportsCashierReportWaiting,
          actionLabel: l10n.reportsOpenTillReport,
          onAction: _showShiftSummary,
        ),
      );
    }

    final List<ReportTrendBucket> trendBuckets = reportOverviewBuckets(
      data.dailyTrend,
      formatRange: (DateTime start, DateTime end) {
        final DateFormat format = DateFormat('d MMM');
        final String first = format.format(start);
        return start == end ? first : '$first – ${format.format(end)}';
      },
    );
    final String trendTitle = switch (_trendMetric) {
      ReportTrendMetric.netReceipts => l10n.reportsTrendNetReceipts,
      ReportTrendMetric.grossProfit => l10n.reportsTrendGrossProfit,
      ReportTrendMetric.transactions => l10n.reportsTrendTransactions,
    };
    final List<PosLinePoint> trendPoints = reportOverviewPoints(
      buckets: trendBuckets,
      metric: _trendMetric,
      formatMoneyValue: (int minor) => formatMoney(Money.fromMinor(minor)),
    );
    int totalTrendValue = 0;
    ReportTrendBucket? peakTrendBucket;
    for (final ReportTrendBucket bucket in trendBuckets) {
      final int value = bucket.valueFor(_trendMetric);
      totalTrendValue += value;
      if (peakTrendBucket == null ||
          value > peakTrendBucket.valueFor(_trendMetric)) {
        peakTrendBucket = bucket;
      }
    }
    final bool isTransactionTrend =
        _trendMetric == ReportTrendMetric.transactions;
    final String Function(int) formatTrendSummaryValue = isTransactionTrend
        ? (int value) =>
            NumberFormat.decimalPattern(l10n.localeName).format(value)
        : (int value) => formatMoney(Money.fromMinor(value));
    final String trendSummary = peakTrendBucket == null
        ? l10n.reportsTrendSummaryEmpty
        : l10n.reportsTrendSummary(
            trendTitle,
            peakTrendBucket.label,
            formatTrendSummaryValue(
              peakTrendBucket.valueFor(_trendMetric),
            ),
            formatTrendSummaryValue(totalTrendValue),
          );
    final int? selectedTrendIndex = _selectedTrendIndex;
    final ReportTrendBucket? selectedTrendBucket = selectedTrendIndex != null &&
            selectedTrendIndex >= 0 &&
            selectedTrendIndex < trendBuckets.length
        ? trendBuckets[selectedTrendIndex]
        : null;
    return AdaptivePage(
      maxContentWidth: double.infinity,
      padding: EdgeInsets.zero,
      child: ScrollableHeaderTabPage(
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: spacing.md,
                end: spacing.md,
                top: spacing.sm,
                bottom: spacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        l10n.navAnalyticsShort,
                        style: AppTypography.of(context).titleLarge?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                  _ReportsActions(
                    onExport: _exportSales,
                    onExportPdf: _exportPdf,
                    onExportWorkbook: _exportWorkbook,
                    canExport: context
                        .read<AppState>()
                        .hasPermission(PermissionKey.exportData),
                  ),
                ],
              ),
            ),
            if (data.unavailableSections.isNotEmpty)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: spacing.md,
                  end: spacing.md,
                  top: spacing.sm,
                ),
                child: SurfaceCard(
                  child: Text(
                    l10n.reportsIncompleteWarning,
                    style: AppTypography.of(context)
                        .bodySmall
                        ?.copyWith(color: colors.onSurfaceMuted),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsetsDirectional.symmetric(
                horizontal: spacing.md,
              ).copyWith(
                top: spacing.xs,
                bottom: spacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SegmentedChoice<ReportsRange>(
                    value: _customRange == null ? _range : ReportsRange.custom,
                    semanticLabel: l10n.reportsPeriod,
                    options: <SegmentedOption<ReportsRange>>[
                      for (final ReportsRange range in ReportsRange.values)
                        SegmentedOption<ReportsRange>(
                          value: range,
                          label: rangeLabel(range),
                        ),
                    ],
                    onChanged: _setRange,
                  ),
                  SizedBox(height: spacing.xs),
                  Text(
                    l10n.reportsSelectedPeriod(
                      dateL10n.formatMediumDate(_reportSince),
                      dateL10n.formatMediumDate(_reportLastDay),
                    ),
                    style: AppTypography.of(context)
                        .bodySmall
                        ?.copyWith(color: colors.onSurfaceMuted),
                  ),
                  if (context.read<AppState>().analyticsStaffId == null &&
                      _cashiers.isNotEmpty) ...<Widget>[
                    SizedBox(height: spacing.sm),
                    DropdownButtonFormField<int?>(
                      key: ValueKey<int?>(_selectedCashierId),
                      initialValue: _selectedCashierId,
                      decoration: InputDecoration(
                        labelText: l10n.reportsCashierFilterLabel,
                      ),
                      items: <DropdownMenuItem<int?>>[
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(l10n.reportsAllCashiers),
                        ),
                        for (final ReportCashier cashier in _cashiers)
                          DropdownMenuItem<int?>(
                            value: cashier.staffId,
                            child: Text(cashier.name),
                          ),
                        if (_selectedCashierId != null &&
                            !_cashiers.any(
                              (ReportCashier cashier) =>
                                  cashier.staffId == _selectedCashierId,
                            ))
                          DropdownMenuItem<int?>(
                            value: _selectedCashierId,
                            child: Text(
                              _selectedCashierName ??
                                  '${l10n.reportsCashierFilterLabel} '
                                      '#$_selectedCashierId',
                            ),
                          ),
                      ],
                      onChanged: _setCashier,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        tabBar: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: <Widget>[
            Tab(
              icon: const Icon(Icons.insights_outlined),
              text: l10n.reportsTabOverview,
            ),
            Tab(
              icon: const Icon(Icons.receipt_long_outlined),
              text: l10n.reportsTabSales,
            ),
            Tab(
              icon: const Icon(Icons.inventory_2_outlined),
              text: l10n.reportsTabProducts,
            ),
            Tab(
              icon: const Icon(Icons.payments_outlined),
              text: l10n.reportsTabPayments,
            ),
            Tab(
              icon: const Icon(Icons.people_alt_outlined),
              text: l10n.reportsTabTeamAndTill,
            ),
          ],
        ),
        tabBarView: TabBarView(
          controller: _tabs,
          children: <Widget>[
            _reportTab(
              spacing,
              'overview',
              <Widget>[
                if (data.totals != null)
                  ReportsOverviewHero(
                    totals: data.totals!,
                    previousTotals: data.previousTotals,
                    currentPeriod: l10n.reportsSelectedPeriod(
                      dateL10n.formatMediumDate(_reportSince),
                      dateL10n.formatMediumDate(_reportLastDay),
                    ),
                    previousStart: dateL10n.formatMediumDate(
                      _reportWindow.immediatelyPrevious.since,
                    ),
                    previousEnd: dateL10n.formatMediumDate(
                      _reportWindow.immediatelyPrevious.lastIncludedDay,
                    ),
                  ),
                SizedBox(height: spacing.md),
                SurfaceCard(
                  padding: EdgeInsets.all(spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        l10n.reportsTrendSectionTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: spacing.xs),
                      Text(
                        l10n.reportsTrendHint,
                        style: AppTypography.of(context)
                            .bodySmall
                            ?.copyWith(color: colors.onSurfaceMuted),
                      ),
                      SizedBox(height: spacing.md),
                      SegmentedChoice<ReportTrendMetric>(
                        value: _trendMetric,
                        semanticLabel: l10n.reportsTrendSectionTitle,
                        options: <SegmentedOption<ReportTrendMetric>>[
                          SegmentedOption<ReportTrendMetric>(
                            value: ReportTrendMetric.netReceipts,
                            label: l10n.reportsTrendNetReceipts,
                          ),
                          SegmentedOption<ReportTrendMetric>(
                            value: ReportTrendMetric.grossProfit,
                            label: l10n.reportsTrendGrossProfit,
                          ),
                          SegmentedOption<ReportTrendMetric>(
                            value: ReportTrendMetric.transactions,
                            label: l10n.reportsTrendTransactions,
                          ),
                        ],
                        onChanged: _setTrendMetric,
                      ),
                      SizedBox(height: spacing.md),
                      PosLineChart(
                        key: ValueKey<ReportTrendMetric>(_trendMetric),
                        title: trendTitle,
                        points: trendPoints,
                        showTitle: false,
                        allowNegative:
                            _trendMetric != ReportTrendMetric.transactions,
                        onPointSelected: (int? index) =>
                            setState(() => _selectedTrendIndex = index),
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: spacing.sm),
                        child: Text(
                          trendSummary,
                          style: AppTypography.of(context)
                              .bodySmall
                              ?.copyWith(color: colors.onSurfaceMuted),
                        ),
                      ),
                      if (selectedTrendBucket != null) ...<Widget>[
                        SizedBox(height: spacing.xs),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FilledButton.tonalIcon(
                            onPressed: () => _viewSalesForTrendBucket(
                              selectedTrendBucket,
                            ),
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: Text(
                              l10n.reportsViewSalesForPeriod(
                                selectedTrendBucket.label,
                              ),
                            ),
                          ),
                        ),
                      ],
                      ExpansionTile(
                        title: Text(l10n.reportsTrendValues),
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: EdgeInsets.zero,
                        children: <Widget>[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columns: <DataColumn>[
                                DataColumn(label: Text(l10n.reportsDate)),
                                DataColumn(
                                  numeric: true,
                                  label: Text(trendTitle),
                                ),
                              ],
                              rows: <DataRow>[
                                for (int index = 0;
                                    index < trendBuckets.length;
                                    index++)
                                  DataRow(
                                    cells: <DataCell>[
                                      DataCell(
                                        Text(trendBuckets[index].label),
                                        onTap: () => _viewSalesForTrendBucket(
                                          trendBuckets[index],
                                        ),
                                      ),
                                      DataCell(
                                        Text(trendPoints[index].displayValue),
                                        onTap: () => _viewSalesForTrendBucket(
                                          trendBuckets[index],
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _reportTab(
              spacing,
              'sales',
              <Widget>[
                _activeFilterSummary(l10n, dateL10n, spacing),
                if (_hasActiveFilters) SizedBox(height: spacing.md),
                if (_salesFilterBucket != null)
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.reportsSalesPeriodFilter(
                            _salesFilterBucket!.label,
                          ),
                          style: AppTypography.of(context).bodyMedium,
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: () => setState(
                              () => _salesFilterBucket = null,
                            ),
                            icon: const Icon(Icons.close),
                            label: Text(l10n.reportsClearDateFilter),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_salesFilterBucket != null) SizedBox(height: spacing.md),
                SearchField(
                  controller: _search,
                  onChanged: _setQuery,
                  hintText: l10n.reportsCashierFilterHint,
                ),
                SizedBox(height: spacing.md),
                _salesFilterControls(l10n, spacing),
                SizedBox(height: spacing.md),
                _RecentSalesCard(
                  sales: sales,
                  onReprint: _reprint,
                  emptyMessage: l10n.reportsNoSalesForFilters,
                ),
                if (_matchingSales.length > sales.length)
                  Padding(
                    padding: EdgeInsetsDirectional.only(top: spacing.md),
                    child: Text(
                      l10n.reportsShowingSales(
                        sales.length,
                        _matchingSales.length,
                      ),
                      style: AppTypography.of(context)
                          .bodySmall
                          ?.copyWith(color: colors.onSurfaceMuted),
                    ),
                  ),
              ],
            ),
            _reportTab(
              spacing,
              'products',
              <Widget>[
                if (_topMovers.isNotEmpty)
                  SurfaceCard(
                    padding: EdgeInsets.all(spacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.reportsTopMovers,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        SizedBox(height: spacing.sm),
                        DropdownButtonFormField<ReportProductSort>(
                          key: ValueKey<ReportProductSort>(_productSort),
                          initialValue: _productSort,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: l10n.reportsProductSortLabel,
                          ),
                          items: <DropdownMenuItem<ReportProductSort>>[
                            DropdownMenuItem<ReportProductSort>(
                              value: ReportProductSort.revenue,
                              child: Text(l10n.reportsSortByRevenue),
                            ),
                            DropdownMenuItem<ReportProductSort>(
                              value: ReportProductSort.units,
                              child: Text(l10n.reportsSortByUnits),
                            ),
                            DropdownMenuItem<ReportProductSort>(
                              value: ReportProductSort.profit,
                              child: Text(l10n.reportsSortByProfit),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) _setProductSort(value);
                          },
                        ),
                        SizedBox(height: spacing.xs),
                        Text(
                          l10n.reportsProductContributionBasis,
                          style: AppTypography.of(context)
                              .bodySmall
                              ?.copyWith(color: colors.onSurfaceMuted),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: <DataColumn>[
                              DataColumn(
                                  label: Text(l10n.reportsProductColumn)),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsUnitsSold),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsProductRevenue),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsProductProfit),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsProductContribution),
                              ),
                            ],
                            rows: <DataRow>[
                              for (final ProductSalesRow row in sortedProducts)
                                DataRow(
                                  cells: <DataCell>[
                                    DataCell(Text(row.productName)),
                                    DataCell(
                                      Text(
                                        NumberFormat.decimalPattern(
                                          l10n.localeName,
                                        ).format(row.units),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatMoney(
                                          Money.fromMinor(row.revenueMinor),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatMoney(
                                          Money.fromMinor(row.profitMinor),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        _productShareLabel(
                                          row,
                                          productRevenueTotal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_cupSales.isNotEmpty && _topMovers.isNotEmpty)
                  SizedBox(height: spacing.md),
                if (_cupSales.isNotEmpty)
                  SurfaceCard(
                    padding: EdgeInsets.all(spacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l10n.reportsCupSales,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final row in _cupSales)
                          Padding(
                            padding: EdgeInsets.only(top: spacing.xs),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    '${row['label']} · ${row['product_name']}',
                                  ),
                                ),
                                Text(
                                  '${(row['units'] as num).toStringAsFixed(0)} · '
                                  '${formatMoney(Money.fromMinor((row['revenue_minor'] as num).toInt()))}',
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (_cupSales.isEmpty && _topMovers.isEmpty)
                  SurfaceCard(
                    child: Text(l10n.reportsNoProductBreakdown),
                  ),
              ],
            ),
            _reportTab(
              spacing,
              'payments',
              <Widget>[
                SurfaceCard(
                  padding: EdgeInsets.all(spacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        l10n.reportsPaymentBreakdownTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: spacing.xs),
                      Text(
                        l10n.reportsPaymentsBasis,
                        style: AppTypography.of(context)
                            .bodySmall
                            ?.copyWith(color: colors.onSurfaceMuted),
                      ),
                      SizedBox(height: spacing.md),
                      if (_paymentMix.isEmpty)
                        Text(l10n.reportsNoPayments)
                      else ...<Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(l10n.reportsPaymentAmount),
                            ),
                            MoneyText(
                              amount: formatMoney(
                                Money.fromMinor(_confirmedPaymentTotal),
                              ),
                              size: 20,
                            ),
                          ],
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columns: <DataColumn>[
                              DataColumn(
                                  label: Text(l10n.reportsPaymentFilterLabel)),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsPaymentTransactions),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsPaymentAmount),
                              ),
                              DataColumn(
                                numeric: true,
                                label: Text(l10n.reportsPaymentShare),
                              ),
                            ],
                            rows: <DataRow>[
                              for (final PaymentMixRow row in _paymentMix)
                                DataRow(
                                  cells: <DataCell>[
                                    DataCell(Text(row.label(l10n: l10n))),
                                    DataCell(Text('${row.transactions}')),
                                    DataCell(
                                      Text(formatMoney(row.sales)),
                                    ),
                                    DataCell(
                                      Text(
                                        '${row.sharePct(_confirmedPaymentTotal).toStringAsFixed(1)}%',
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            _reportTab(
              spacing,
              'team-and-till',
              <Widget>[
                SearchField(
                  controller: _search,
                  onChanged: _setQuery,
                  hintText: l10n.reportsCashierFilterHint,
                ),
                SizedBox(height: spacing.md),
                _StaffTakingsCard(rows: staff),
                SizedBox(height: spacing.md),
                FilledButton.icon(
                  onPressed: _showShiftSummary,
                  icon: const Icon(Icons.point_of_sale_outlined),
                  label: Text(l10n.reportsShiftAndTillSection),
                ),
                SizedBox(height: spacing.md),
                ShiftReportsCard(
                  rows: shifts,
                  totalShifts: data.totalShifts,
                  onPrint: _reprintShift,
                  onPrintReport: _reprintZReport,
                  onViewReport: _viewZReport,
                  onViewReconciliation: _viewReconciliation,
                  onExport: (Shift shift) => _exportFromShift(shift),
                ),
                SizedBox(height: spacing.md),
                _NoSaleDrawerCard(count: data.noSaleOpens),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _salesFilterControls(AppLocalizations l10n, AppSpacing spacing) =>
      LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth < 560
              ? constraints.maxWidth
              : (constraints.maxWidth - spacing.sm) / 2;
          final List<String> methods = _paymentMethods;
          return Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: <Widget>[
              SizedBox(
                width: width,
                child: DropdownButtonFormField<String?>(
                  key: ValueKey<String?>(_selectedPaymentMethod),
                  initialValue: _selectedPaymentMethod,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.reportsPaymentFilterLabel,
                  ),
                  items: <DropdownMenuItem<String?>>[
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.reportsAllPaymentMethods),
                    ),
                    for (final String method in methods)
                      DropdownMenuItem<String?>(
                        value: method,
                        child: Text(
                          PaymentMixRow(
                            method: method,
                            salesMinor: 0,
                            transactions: 0,
                          ).label(l10n: l10n),
                        ),
                      ),
                  ],
                  onChanged: _setPaymentMethod,
                ),
              ),
              SizedBox(
                width: width,
                child: DropdownButtonFormField<int?>(
                  key: ValueKey<int?>(_selectedProductId),
                  initialValue: _selectedProductId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.reportsProductFilterLabel,
                  ),
                  items: <DropdownMenuItem<int?>>[
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(l10n.reportsAllProducts),
                    ),
                    for (final ProductSalesRow row in _topMovers)
                      DropdownMenuItem<int?>(
                        value: row.productId,
                        child: Text(row.productName),
                      ),
                    if (_selectedProductId != null &&
                        !_topMovers.any(
                          (ProductSalesRow row) =>
                              row.productId == _selectedProductId,
                        ))
                      DropdownMenuItem<int?>(
                        value: _selectedProductId,
                        child: Text(
                          _selectedProductName ??
                              '${l10n.reportsProductFilterLabel} '
                                  '#$_selectedProductId',
                        ),
                      ),
                  ],
                  onChanged: _setProduct,
                ),
              ),
            ],
          );
        },
      );

  Widget _activeFilterSummary(
    AppLocalizations l10n,
    MaterialLocalizations dateL10n,
    AppSpacing spacing,
  ) {
    if (!_hasActiveFilters) return const SizedBox.shrink();
    final List<Widget> chips = <Widget>[];
    if (_customRange != null || _range != ReportsRange.month) {
      chips.add(
        Chip(
          label: Text(
            l10n.reportsSelectedPeriod(
              dateL10n.formatMediumDate(_reportSince),
              dateL10n.formatMediumDate(_reportLastDay),
            ),
          ),
        ),
      );
    }
    if (_selectedCashierId != null) {
      chips.add(
        Chip(
          label: Text(
            '${l10n.reportsCashierFilterLabel}: '
            '${_selectedCashierName ?? _selectedCashierId}',
          ),
        ),
      );
    }
    if (_salesFilterBucket != null) {
      chips.add(Chip(label: Text(_salesFilterBucket!.label)));
    }
    if (_selectedPaymentMethod != null) {
      chips.add(
        Chip(
          label: Text(
            '${l10n.reportsPaymentFilterLabel}: '
            '${PaymentMixRow(
              method: _selectedPaymentMethod!,
              salesMinor: 0,
              transactions: 0,
            ).label(l10n: l10n)}',
          ),
        ),
      );
    }
    if (_selectedProductId != null) {
      chips.add(
        Chip(
          label: Text(
            '${l10n.reportsProductFilterLabel}: '
            '${_selectedProductName ?? _selectedProductId}',
          ),
        ),
      );
    }
    if (_query.trim().isNotEmpty) {
      chips.add(
        Chip(
          label: Text(
            '${l10n.reportsCashierFilterLabel}: ${_query.trim()}',
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.reportsActiveFilters),
        SizedBox(height: spacing.xs),
        Wrap(
          spacing: spacing.xs,
          runSpacing: spacing.xs,
          children: chips,
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: _resetFilters,
            icon: const Icon(Icons.filter_alt_off_outlined),
            label: Text(l10n.reportsResetFilters),
          ),
        ),
      ],
    );
  }

  Widget _reportTab(
    AppSpacing spacing,
    String key,
    List<Widget> sections,
  ) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: PageStorageKey<String>('reports-$key'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsetsDirectional.only(
          start: spacing.md,
          end: spacing.md,
          top: spacing.md,
          bottom: spacing.xxl,
        ),
        children: sections,
      ),
    );
  }
}

enum _ReportTab { overview, sales, products, payments, teamAndTill }

class _NoSaleDrawerCard extends StatelessWidget {
  const _NoSaleDrawerCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Row(
        children: <Widget>[
          const Icon(Icons.point_of_sale_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'No-sale drawer opens',
              style: AppTypography.of(context).titleSmall,
            ),
          ),
          CountBadge(count: count, noun: count == 1 ? 'open' : 'opens'),
        ],
      ),
    );
  }
}

class _ReportsActions extends StatelessWidget {
  const _ReportsActions({
    required this.onExport,
    required this.onExportPdf,
    required this.onExportWorkbook,
    required this.canExport,
  });

  final Future<void> Function() onExport;
  final Future<void> Function() onExportPdf;
  final Future<void> Function() onExportWorkbook;
  final bool canExport;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return PopupMenuButton<_ReportExport>(
      tooltip: l10n.reportsExport,
      enabled: canExport,
      icon: const Icon(Icons.ios_share),
      onSelected: (_ReportExport export) {
        switch (export) {
          case _ReportExport.encryptedSales:
            onExport();
            break;
          case _ReportExport.pdf:
            onExportPdf();
            break;
          case _ReportExport.workbook:
            onExportWorkbook();
            break;
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<_ReportExport>>[
        PopupMenuItem<_ReportExport>(
          value: _ReportExport.encryptedSales,
          child: Text(l10n.reportsEncryptedSalesExport),
        ),
        PopupMenuItem<_ReportExport>(
          value: _ReportExport.pdf,
          child: Text(l10n.reportsPdfReport),
        ),
        PopupMenuItem<_ReportExport>(
          value: _ReportExport.workbook,
          child: Text(l10n.reportsReadableWorkbook),
        ),
      ],
    );
  }
}

enum _ReportExport { encryptedSales, pdf, workbook }

class _StaffTakingsCard extends StatelessWidget {
  const _StaffTakingsCard({required this.rows});

  final List<StaffTakings> rows;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(
            label: AppLocalizations.of(context).reportsSectionStaff,
          ),
          if (rows.isEmpty)
            _CardNote('No takings for that cashier.')
          else
            for (int i = 0; i < rows.length; i++)
              _StaffTakingsRow(
                row: rows[i],
                showDivider: i != rows.length - 1,
              ),
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: spacing.md,
              end: spacing.md,
              top: spacing.sm,
              bottom: spacing.md,
            ),
            child: Text(
              AppLocalizations.of(context).reportsStaffComparisonBasis,
              style: AppTypography.of(context).bodySmall?.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffTakingsRow extends StatelessWidget {
  const _StaffTakingsRow({required this.row, required this.showDivider});

  final StaffTakings row;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);

    final Widget line = Padding(
      padding: EdgeInsetsDirectional.only(
        start: spacing.md,
        end: spacing.md,
        top: spacing.md,
        bottom: spacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // A round tonal badge on the leading edge, the way every other row in
          // the app is marked: a marker, not a status — the row's own name
          // carries the meaning, so the badge carries none.
          const IconBadge(icon: Icons.person_outline),
          SizedBox(width: spacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(row.staffName),
                SizedBox(height: spacing.xs),
                Text(
                  AppLocalizations.of(context)
                      .reportsTransactionCaption(row.transactions),
                  style: _smallFigure(context),
                ),
                SizedBox(height: spacing.xs),
                Text(
                  '${AppLocalizations.of(context).reportsTeamAverageReceipt}: '
                  '${formatMoney(row.averageReceipt)}',
                  style: _smallFigure(context),
                ),
              ],
            ),
          ),
          SizedBox(width: spacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '${AppLocalizations.of(context).reportsTeamSales}: '
                '${formatMoney(row.total)}',
                textAlign: TextAlign.end,
                style: AppTypography.of(context).labelMedium,
              ),
              SizedBox(height: spacing.xs),
              Text(
                '${AppLocalizations.of(context).reportsTeamProfit}: '
                '${formatMoney(row.profit)}',
                textAlign: TextAlign.end,
                style: AppTypography.of(context).labelMedium,
              ),
            ],
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      label: AppLocalizations.of(context).reportsStaffComparisonSpoken(
        formatMoney(row.averageReceipt),
        row.transactions,
        row.staffName,
        formatMoney(row.profit),
        formatMoney(row.total),
      ),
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
}

class _RecentSalesCard extends StatelessWidget {
  const _RecentSalesCard({
    required this.sales,
    required this.onReprint,
    required this.emptyMessage,
  });

  final List<Sale> sales;
  final Future<void> Function(Sale sale) onReprint;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SectionHeader(
            label: 'Recent sales',
            trailing: CountBadge(
              count: sales.length,
              noun: sales.length == 1 ? 'sale' : 'sales',
            ),
          ),
          if (sales.isEmpty)
            _CardNote(emptyMessage)
          else
            for (int i = 0; i < sales.length; i++)
              _RecentSaleRow(
                sale: sales[i],
                showDivider: i != sales.length - 1,
                onReprint: onReprint,
              ),
        ],
      ),
    );
  }
}

class _RecentSaleRow extends StatelessWidget {
  const _RecentSaleRow({
    required this.sale,
    required this.showDivider,
    required this.onReprint,
  });

  final Sale sale;
  final bool showDivider;
  final Future<void> Function(Sale sale) onReprint;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final DateTime? at = DateTime.tryParse(sale.createdAt);

    final String detail = <String>[
      if (at != null) DateFormat('MMM d, h:mm a').format(at),
      sale.paymentMethod,
      if (!sale.changeGiven.isNegative && !sale.changeGiven.isZero)
        AppLocalizations.of(context)
            .reportsChange(formatMoney(sale.changeGiven)),
    ].join(' · ');

    final Widget line = Padding(
      padding: EdgeInsetsDirectional.only(
        start: spacing.md,
        end: spacing.sm,
        top: spacing.sm,
        bottom: spacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(sale.staffName),
                SizedBox(height: spacing.xs),
                Text(detail, style: _smallFigure(context)),
              ],
            ),
          ),
          SizedBox(width: spacing.sm),
          Padding(
            padding: EdgeInsetsDirectional.only(top: spacing.sm),
            child: MoneyText(amount: formatMoney(sale.total), size: 15),
          ),
          Semantics(
            button: true,
            label: sale.id == null
                ? 'No receipt to reprint for this sale'
                : 'Reprint receipt for ${sale.staffName}',
            child: IconButton(
              tooltip: 'Reprint receipt',
              onPressed: sale.id == null ? null : () => onReprint(sale),
              icon: const Icon(Icons.print_outlined),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      // gen-l10n sorts the parameters ALPHABETICALLY — amount, detail,
      // staffName — so the money leads even though the name reads first.
      label: AppLocalizations.of(context)
          .reportsStaffName(formatMoney(sale.total), detail, sale.staffName),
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
}

class _CardNote extends StatelessWidget {
  const _CardNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        spacing.md,
        spacing.sm,
        spacing.md,
        spacing.md,
      ),
      child: Text(
        message,
        style: AppTypography.of(context).bodyMedium?.copyWith(
              color: AppColors.of(context).onSurfaceMuted,
            ),
      ),
    );
  }
}

TextStyle _smallFigure(BuildContext context) =>
    (AppTypography.of(context).bodySmall ?? const TextStyle()).copyWith(
      fontFeatures: AppTypography.tabular,
      color: AppColors.of(context).onSurfaceVariant,
    );
