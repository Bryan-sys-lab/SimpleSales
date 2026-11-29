import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../db/database_helper.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/models.dart';
import '../routing/home_shell.dart';
import '../routing/routes.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../profile/shop_profile.dart';
import '../services/live_channel_service.dart';
import '../services/live_refresh_mixin.dart';
import '../services/session_refresh_mixin.dart';
import '../services/etims/etims_service.dart';
import '../theme/app_haptics.dart';
import '../theme/app_spacing.dart';
import '../ui/components/controls.dart';
import '../ui/components/states.dart';
import '../ui/layout/page.dart';
import '../utils/money.dart';
import 'dashboard_shared.dart';
import 'drinks_dashboard_screen.dart';
import 'duka_dashboard_screen.dart';
import 'open_dashboard_screen.dart';
import 'fashion_dashboard_screen.dart';
import '../widgets/backup_reminder_banner.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

/// Routes the dashboard loader to the correct per-profile screen.
///
/// Every profile owns its dashboard body. Open is handled earlier in
/// [_DashboardScreenState.build] because it loads its own data; drinks, duka
/// and fashion take the shared [DashboardReady] shape.
class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.shopProfile,
    required this.onRefresh,
    required this.onBackupNow,
    required this.onOpenShift,
    required this.onOpenSell,
    required this.onOpenInventory,
    required this.onOpenEtimsSettings,
    required this.onOpenProduct,
    required this.onRetryEtims,
    required this.onRetryRejectedEtims,
    this.dismissed = const <String>{},
    this.onDismiss,
  });

  final DashboardReady data;
  final ShopProfile shopProfile;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onBackupNow;
  final Future<void> Function() onOpenShift;
  final VoidCallback onOpenSell;
  final VoidCallback onOpenInventory;
  final VoidCallback onOpenEtimsSettings;
  final ValueChanged<Product> onOpenProduct;
  final Future<void> Function() onRetryEtims;
  final Future<void> Function() onRetryRejectedEtims;
  final Set<String> dismissed;
  final void Function(String)? onDismiss;

  @override
  Widget build(BuildContext context) {
    switch (shopProfile) {
      case ShopProfile.drinks:
        return DrinksDashboardScreen(
          data: data,
          onRefresh: onRefresh,
          onBackupNow: onBackupNow,
          onOpenShift: onOpenShift,
          onOpenSell: onOpenSell,
          onOpenInventory: onOpenInventory,
          onOpenEtimsSettings: onOpenEtimsSettings,
          onOpenProduct: onOpenProduct,
          onRetryEtims: onRetryEtims,
          onRetryRejectedEtims: onRetryRejectedEtims,
          dismissed: dismissed,
          onDismiss: onDismiss == null ? null : (String id) => onDismiss!(id),
        );
      case ShopProfile.duka:
        return DukaDashboardScreen(
          data: data,
          onRefresh: onRefresh,
          onBackupNow: onBackupNow,
          onOpenShift: onOpenShift,
          onOpenSell: onOpenSell,
          onOpenInventory: onOpenInventory,
          onOpenEtimsSettings: onOpenEtimsSettings,
          onOpenProduct: onOpenProduct,
          onRetryEtims: onRetryEtims,
          onRetryRejectedEtims: onRetryRejectedEtims,
          dismissed: dismissed,
          onDismiss: onDismiss == null ? null : (String id) => onDismiss!(id),
        );
      case ShopProfile.fashion:
        return FashionDashboardScreen(
          data: data,
          onRefresh: onRefresh,
          onBackupNow: onBackupNow,
          onOpenShift: onOpenShift,
          onOpenSell: onOpenSell,
          onOpenInventory: onOpenInventory,
          onOpenEtimsSettings: onOpenEtimsSettings,
          onOpenProduct: onOpenProduct,
          onRetryEtims: onRetryEtims,
          onRetryRejectedEtims: onRetryRejectedEtims,
          dismissed: dismissed,
          onDismiss: onDismiss == null ? null : (String id) => onDismiss!(id),
        );
      case ShopProfile.open:
        return OpenDashboardScreen(
          data: data,
          onRefresh: onRefresh,
          onBackupNow: onBackupNow,
          onOpenShift: onOpenShift,
          onOpenSell: onOpenSell,
          onOpenInventory: onOpenInventory,
          onOpenEtimsSettings: onOpenEtimsSettings,
          onOpenProduct: onOpenProduct,
          onRetryEtims: onRetryEtims,
          onRetryRejectedEtims: onRetryRejectedEtims,
          dismissed: dismissed,
          onDismiss: onDismiss == null ? null : (String id) => onDismiss!(id),
        );
    }
  }
}

class _DashboardScreenState extends State<DashboardScreen>
    with LiveRefresh<DashboardScreen>, SessionRefresh<DashboardScreen> {
  DashboardState? _state;
  Set<String> _dismissedAttention = <String>{};

  int _loadSerial = 0;

  @override
  Set<LiveReason> get liveReasons => const <LiveReason>{
        LiveReason.sales,
        LiveReason.stock,
        LiveReason.products,
      };

  @override
  bool get liveIsVisible => TickerMode.valuesOf(context).enabled;

  @override
  Future<void> reloadFromLive() => _load();

  @override
  void clearForSession() {
    _state = null;
  }

  @override
  Future<void> reloadFromSession() => _load();

  @override
  void initState() {
    super.initState();
    _loadDismissed();
    _load();
  }

  Future<void> _load() async {
    final int serial = ++_loadSerial;
    final AppState appState = context.read<AppState>();
    // The localisations are read ONCE, up front, and carried through the
    // awaits below: a `BuildContext` does not survive an await, and reading it
    // afterwards is how a screen ends up building a string in a language that
    // is no longer the one on the device.
    final AppLocalizations l10n = AppLocalizations.of(context);
    // Which session this load answers. A load reads the session in pieces
    // across several awaits — the role up front, the name and the id later —
    // so a sign-out or sign-in landing mid-load would otherwise be answered
    // with one session's scope and another session's greeting.
    final int session = appState.sessionGeneration;
    final String workspace = appState.workspaceKey;
    final ShopProfile profile = appState.shopProfile;
    final int? staff = appState.currentStaffId;
    final String role = appState.currentRole;
    setState(() {
      _state ??= const DashboardLoading();
    });

    try {
      final DatabaseHelper db = DatabaseHelper.instance;
      // Stock access and sales visibility are separate permissions. A cashier
      // may be granted stock-receiving without being granted the whole shop's
      // financial view.
      final bool ownOnly = !appState.seesAllSales;
      // A cashier's own figures only. An id that cannot be resolved scopes to
      // NOBODY: the name lookup returns nothing for a name that matches no
      // roster row or two of them, and null means "no filter" to every scoped
      // query — which would show this cashier the whole shop's takings as
      // their own. Over-reporting someone's day is the worse of the two
      // errors, so the unresolved case reads as nothing sold. See `ownStaffId`
      // for the resolution order and the closed failure.
      final int? staffId = ownOnly
          ? ownStaffId(
              // The session's own id first: `signInAsStaff` carries the local
              // staff row's id, and that is the id `sales.staff_id` holds. The
              // name lookup is only the fallback for a restored session with
              // no id, and it fails CLOSED either way — see `ownStaffId`.
              sessionStaffId: appState.currentStaffId,
              staff: await db.getStaff(activeOnly: false),
              staffName: appState.currentStaffName,
            )
          : null;

      final DateTime now = DateTime.now();
      final DateTime dayStart = DateTime(now.year, now.month, now.day);
      final DateTime tomorrow = dayStart.add(const Duration(days: 1));

      final List<Product> products = await db.getProducts();
      final List<Map<String, dynamic>> costPools = await db.getCostPools();
      final List<Product> tanks =
          products.where((p) => p.category == 'Tanks' && p.active).toList();
      final int totalProducts = products.where((p) => p.active).length;
      final int outOfStockCount =
          products.where((p) => p.active && p.isOutOfStock).length;
      final Money stockValue = Money.fromMinor(
        inventoryStockValueMinor(
          products: products,
          costPools: costPools,
        ),
      );
      // Variant-level low stock for fashion: a variant is low when its own
      // available count is at or below its reorder level.
      final List<ProductVariant> lowVariants =
          appState.shopProfile == ShopProfile.fashion
              ? (await db.getAllVariants())
                  .where((ProductVariant v) => v.active && v.isLow)
                  .toList()
              : const <ProductVariant>[];
      final DailyTotals totalsToday =
          await db.salesTotalsFor(since: dayStart, staffId: staffId);
      final DailyTotals totalsAll = await db.salesTotalsFor(staffId: staffId);
      final creditSummary = ownOnly
          ? (totalOwedMinor: 0, customerCount: 0)
          : await db.creditSummary();

      if (!_current(serial, session, appState,
          workspace: workspace, profile: profile, staff: staff, role: role)) {
        return;
      }
      if (products.isEmpty && !totalsAll.hasSales) {
        final Shift? shift = appState.currentStaffId == null
            ? null
            : await db.getOpenShift(appState.currentStaffId!);
        // Re-checked: the greeting below reads the session again, and the read
        // that follows it is enough time for an idle sign-out to land.
        if (!_current(serial, session, appState,
            workspace: workspace, profile: profile, staff: staff, role: role)) {
          return;
        }
        final String scopeLabel = _scopeLabel(l10n, ownOnly: ownOnly);
        setState(() {
          _state = DashboardReady(
            totals: totalsToday,
            hasEverSold: totalsAll.hasSales,
            hours: const <TimeBucket>[],
            topProducts: const <ProductSalesRow>[],
            lowStock: const <Product>[],
            lowStockCount: 0,
            attention: const AttentionSummary(
              pendingEtims: 0,
              rejectedEtims: 0,
              openImportProblems: 0,
              unverifiedPayments: 0,
            ),
            scopeLabel: scopeLabel,
            openShift: shift,
            expectedTill: Money.zero,
            creditOwedMinor: creditSummary.totalOwedMinor,
            creditCustomerCount: creditSummary.customerCount,
            tanks: tanks,
            tankSales: const <int, ProductSalesRow>{},
            totalProducts: totalProducts,
            outOfStockCount: outOfStockCount,
            stockValue: stockValue,
            lowStockVariants: lowVariants,
            drinksAnalytics: DrinksAnalyticsSnapshot.empty,
            paymentMix: const <PaymentMixRow>[],
          );
        });
        if (shift == null) return;
        final Money expected = await db.expectedTillBalance(shift);
        if (!_current(serial, session, appState,
            workspace: workspace, profile: profile, staff: staff, role: role)) {
          return;
        }
        final DashboardReady? ready = _state as DashboardReady?;
        if (ready == null || ready.openShift?.id != shift.id) return;
        setState(() => _state = DashboardReady(
              totals: ready.totals,
              hasEverSold: ready.hasEverSold,
              hours: ready.hours,
              topProducts: ready.topProducts,
              lowStock: ready.lowStock,
              lowStockCount: ready.lowStockCount,
              attention: ready.attention,
              scopeLabel: ready.scopeLabel,
              openShift: ready.openShift,
              expectedTill: expected,
              creditOwedMinor: ready.creditOwedMinor,
              creditCustomerCount: ready.creditCustomerCount,
              totalProducts: ready.totalProducts,
              outOfStockCount: ready.outOfStockCount,
              stockValue: ready.stockValue,
            ));
        return;
      }

      final List<Object?> results = await Future.wait<Object?>([
        db.salesByHour(day: dayStart, staffId: staffId),
        db.topProducts(
            since: dayStart, until: tomorrow, staffId: staffId, limit: 5),
        db.countLowStockProducts(),
        db.attentionSummary(),
        appState.currentStaffId == null
            ? Future<Shift?>.value(null)
            : db.getOpenShift(appState.currentStaffId!),
        db.topProducts(since: DateTime(2000), staffId: staffId, limit: 1000),
        db.salesTenderMix(since: dayStart, until: tomorrow, staffId: staffId),
        appState.shopProfile == ShopProfile.drinks
            ? db.drinksAnalytics(
                since: dayStart, until: tomorrow, staffId: staffId)
            : Future.value(DrinksAnalyticsSnapshot.empty),
        db.getCostPools(),
      ]);

      final List<Product> low =
          products.where((Product product) => product.isLow).toList()
            ..sort((Product a, Product b) {
              final int byEmpty =
                  (a.isOutOfStock ? 0 : 1).compareTo(b.isOutOfStock ? 0 : 1);
              return byEmpty != 0 ? byEmpty : a.stockQty.compareTo(b.stockQty);
            });

      final Shift? shift = results[4] as Shift?;
      final List<ProductSalesRow> allTimeSales =
          results[5] as List<ProductSalesRow>;
      final Map<int, ProductSalesRow> tankSales = <int, ProductSalesRow>{
        for (final row in allTimeSales) row.productId: row,
      };
      final List<PaymentMixRow> paymentMix = results[6] as List<PaymentMixRow>;
      final DrinksAnalyticsSnapshot drinksAnalytics =
          results[7] as DrinksAnalyticsSnapshot;
      final pools = results[8] as List<Map<String, dynamic>>;
      final int poolInvested = pools.fold<int>(
        0,
        (sum, pool) => sum + ((pool['invested_minor'] as num?)?.toInt() ?? 0),
      );
      final int poolRecovered = pools.fold<int>(
        0,
        (sum, pool) => sum + ((pool['recovered_minor'] as num?)?.toInt() ?? 0),
      );
      final int poolProfit = pools.fold<int>(
        0,
        (sum, pool) => sum + ((pool['profit_minor'] as num?)?.toInt() ?? 0),
      );
      final int poolWrittenOff = pools.fold<int>(
        0,
        (sum, pool) =>
            sum + ((pool['written_off_minor'] as num?)?.toInt() ?? 0),
      );

      // Every session read from here on — the scope label and the greeting —
      // is behind the guard, so a sign-out that landed during the batch above
      // cannot flavour the figures it finally leaves on screen.
      if (!_current(serial, session, appState,
          workspace: workspace, profile: profile, staff: staff, role: role)) {
        return;
      }
      final String scopeLabel =
          ownOnly ? (appState.currentStaffName ?? 'you') : 'the shop';

      setState(() {
        _state = DashboardReady(
          totals: totalsToday,
          hasEverSold: totalsAll.hasSales,
          hours: results[0] as List<TimeBucket>,
          topProducts: results[1] as List<ProductSalesRow>,
          lowStockCount: results[2] as int,
          attention: results[3] as AttentionSummary,
          lowStock: low,
          scopeLabel: scopeLabel,
          openShift: shift,
          expectedTill: Money.zero,
          creditOwedMinor: creditSummary.totalOwedMinor,
          creditCustomerCount: creditSummary.customerCount,
          tanks: tanks,
          tankSales: tankSales,
          totalProducts: totalProducts,
          outOfStockCount: outOfStockCount,
          stockValue: stockValue,
          lowStockVariants: lowVariants,
          drinksAnalytics: drinksAnalytics,
          paymentMix: paymentMix,
          openCostPoolCount: pools
              .where((pool) => (pool['status'] as String? ?? 'open') == 'open')
              .length,
          openCostInvestedMinor: poolInvested,
          openCostRecoveredMinor: poolRecovered,
          openCostProfitMinor: poolProfit,
          openCostWrittenOffMinor: poolWrittenOff,
        );
      });

      if (shift == null) return;
      final Money expected = await db.expectedTillBalance(shift);
      if (!_current(serial, session, appState,
          workspace: workspace, profile: profile, staff: staff, role: role)) {
        return;
      }
      final DashboardReady? ready = _state as DashboardReady?;
      if (ready == null || ready.openShift?.id != shift.id) return;
      setState(() => _state = DashboardReady(
            totals: ready.totals,
            hasEverSold: ready.hasEverSold,
            hours: ready.hours,
            topProducts: ready.topProducts,
            lowStock: ready.lowStock,
            lowStockCount: ready.lowStockCount,
            attention: ready.attention,
            scopeLabel: ready.scopeLabel,
            openShift: ready.openShift,
            expectedTill: expected,
            creditOwedMinor: ready.creditOwedMinor,
            creditCustomerCount: ready.creditCustomerCount,
            tanks: ready.tanks,
            tankSales: ready.tankSales,
            totalProducts: ready.totalProducts,
            outOfStockCount: ready.outOfStockCount,
            stockValue: ready.stockValue,
            lowStockVariants: ready.lowStockVariants,
            openCostPoolCount: ready.openCostPoolCount,
            openCostInvestedMinor: ready.openCostInvestedMinor,
            openCostRecoveredMinor: ready.openCostRecoveredMinor,
            openCostProfitMinor: ready.openCostProfitMinor,
            openCostWrittenOffMinor: ready.openCostWrittenOffMinor,
          ));
    } catch (_) {
      if (!_current(serial, session, appState,
          workspace: workspace, profile: profile, staff: staff, role: role)) {
        return;
      }
      setState(() {
        _state = const DashboardFailed();
      });
    }
  }

  /// Whether the load numbered [serial], started for session [session], is
  /// still the one this screen is waiting for.
  ///
  /// Two ways a load can be overtaken, and both drop its result: a newer load
  /// started (which will deliver), or the session changed underneath it — in
  /// which case what it read is a mix of two sessions' scope and greeting and

  bool _current(
    int serial,
    int session,
    AppState appState, {
    required String workspace,
    required ShopProfile profile,
    required int? staff,
    required String role,
  }) =>
      mounted &&
      serial == _loadSerial &&
      appState.sessionGeneration == session &&
      appState.workspaceKey == workspace &&
      appState.shopProfile == profile &&
      appState.currentStaffId == staff &&
      appState.currentRole == role;

  /// Whose takings the screen is showing.
  ///
  /// A cashier sees their OWN; an owner or a manager sees the whole shop. The
  /// words are a phrase that finishes "Sales today · …", and they are
  /// localised — they used to be the English literals "the shop" and the
  /// staff's own name, in an app that localises everything else.
  static String _scopeLabel(
    AppLocalizations l10n, {
    required bool ownOnly,
  }) =>
      ownOnly ? l10n.dashboardScopeOwn : l10n.dashboardScopeShop;

  Future<void> _openShift() async {
    await context.push(Routes.shift);
    // The shift may have been opened or closed on that screen, and the card's
    // number is a figure from the ledger rather than a UI value.
    if (mounted) await _load();
  }

  void _openSell() {
    context.read<HomeShellTabs>().goTo(AppDestination.sell);
  }

  void _openInventory() {
    // A cashier has no Inventory destination; `HomeShellTabs.goTo` is a no-op
    // for one this role does not have, so there is nothing to guard here.
    context.read<HomeShellTabs>().goTo(AppDestination.inventory);
  }

  /// Puts the shop's TIN and eTIMS device id in front of the owner.

  void _openEtimsSettings() {
    context.push(Routes.taxSettings);
  }

  void _openProduct(Product product) {
    final int? id = product.id;
    if (id == null) return;
    context.push(Routes.product(AppLocalizations.of(context).dashboardId(id)));
  }

  /// Backs up now, and says what happened.
  ///
  /// The owner pressed this because they were worried, and a backup that
  /// quietly failed leaves them MORE worried, not less. So both outcomes are a
  /// screen: what was made, or why there was not one.
  Future<void> _backupNow() async {
    await performBackup(context);
  }

  Future<void> _retryEtims() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final EtimsFlushResult result = await EtimsService().flushPending();
      if (!mounted) return;
      HapticTheme.of(context).fire(HapticEvent.commit);
      showAppSnackBar(context, message: EtimsService.describeResult(result));
      await _load();
    } catch (_) {
      if (!mounted) return;
      HapticTheme.of(context).fire(HapticEvent.reject);
      messenger.showSnackBar(const SnackBar(
        content: Text(
            'Could not reach KRA. The receipts stay queued and will go up on the next connection.'),
      ));
    }
  }

  /// Puts the receipts KRA refused back in the queue and tries again.
  ///
  /// The owner has just fixed the cause — a wrong TIN, a buyer PIN — and the
  /// invoices still have to be filed. This is the action that makes a refusal
  /// a thing to resolve rather than a thing to stare at.
  Future<void> _retryRejectedEtims() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    try {
      final EtimsFlushResult result = await EtimsService().retryRejected();
      if (!mounted) return;
      HapticTheme.of(context).fire(HapticEvent.commit);
      showAppSnackBar(context, message: EtimsService.describeResult(result));
      await _load();
    } catch (_) {
      if (!mounted) return;
      HapticTheme.of(context).fire(HapticEvent.reject);
      messenger.showSnackBar(SnackBar(
        content: Text(l10n.attentionKraRetryFailed),
      ));
    }
  }

  Future<void> _loadDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('dismissed_attention') ?? <String>[];
    if (mounted) setState(() => _dismissedAttention = list.toSet());
  }

  Future<void> _dismissAttention(String id) async {
    setState(() => _dismissedAttention = {..._dismissedAttention, id});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        'dismissed_attention', _dismissedAttention.toList());
  }

  @override
  Widget build(BuildContext context) {
    return switch (_state) {
      null || DashboardLoading() => const _DashboardSkeleton(),
      DashboardFailed() => ErrorStateView(
          message: AppLocalizations.of(context).dashboardCouldNotLoad,
          detail: AppLocalizations.of(context).dashboardStillWorksDetail,
          onRetry: _load,
        ),
      DashboardReady() => _DashboardContent(
          data: _state! as DashboardReady,
          shopProfile: context.read<AppState>().shopProfile,
          onRefresh: _load,
          onBackupNow: _backupNow,
          onOpenShift: _openShift,
          onOpenSell: _openSell,
          onOpenInventory: _openInventory,
          onOpenEtimsSettings: _openEtimsSettings,
          onOpenProduct: _openProduct,
          onRetryEtims: _retryEtims,
          onRetryRejectedEtims: _retryRejectedEtims,
          dismissed: _dismissedAttention,
          onDismiss: _dismissAttention,
        ),
    };
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);

    return AdaptivePage(
      maxContentWidth: _kDashboardMaxWidth,
      padding: EdgeInsets.all(spacing.xl),
      child: const SkeletonList(itemCount: 5, linesPerItem: 2),
    );
  }
}

const double _kDashboardMaxWidth = 1200;
