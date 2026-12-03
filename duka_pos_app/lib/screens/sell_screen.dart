import 'package:material_ui/material_ui.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../routing/routes.dart';
import '../models/audit_log.dart';
import '../models/credit.dart';
import '../screens/customer_credit_sheets.dart';
import '../ui/dialogs/manager_approval_sheet.dart';
import '../services/app_state.dart';
import '../services/analytics.dart';
import '../services/roles.dart';
import '../services/printer/cash_drawer_service.dart';
import '../utils/crypto_utils.dart';
import '../utils/error_utils.dart';
import '../services/audit_actor.dart';
import '../services/backend_service.dart';
import '../services/telemetry_service.dart' show telemetry;
import '../services/receipt_actions_service.dart';
import '../services/session_refresh_mixin.dart';
import '../services/live_channel_service.dart';
import '../services/live_refresh_mixin.dart';
import '../services/barcode/scan_input_service.dart';
import '../services/etims/etims_service.dart';
import '../services/printer/printer_config.dart';
import '../services/printer/receipt_printer.dart';
import '../services/printer/receipt_builder.dart';
import '../widgets/sign_out_sheet.dart';
import '../widgets/product_tile.dart';
import '../widgets/sell_page.dart';
import '../widgets/serving_choice_sheet.dart';
import '../routing/home_shell.dart';
import '../widgets/variant_catalogue.dart';
import '../l10n/generated/app_localizations.dart';
import '../ui/components/controls.dart';
import '../ui/components/success_view.dart';
import '../theme/app_spacing.dart';
import '../theme/app_colors.dart';
import '../theme/typography.dart';
import '../ui/components/surface.dart';
import '../ui/layout/page.dart';
import '../models/models.dart';
import '../utils/units.dart';
import '../db/database_helper.dart';
import '../utils/money.dart';
import '../models/product_pack.dart';
import '../profile/profile_navigation.dart';
import '../profile/shop_profile.dart';
import '../models/incoming_payment.dart';
import 'quick_sale_dialog.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({super.key});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen>
    with SessionRefresh<SellScreen>, LiveRefresh<SellScreen> {
  static const _pollTimeout = Duration(seconds: 20);
  final List<CartItem> _cart = [];
  bool _cartOpen = false;

  final Map<int, double> _reservedByProduct = <int, double>{};
  final Map<int, double> _reservedByVariant = <int, double>{};

  late final AppState _appState;
  late final HomeShellTabs _shellTabs;
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _wedge = WedgeScannerBuffer();

  final _wedgeFocus = FocusNode(skipTraversal: true);
  List<Product> _products = [];
  Map<int, int> _costPoolRemainingMinor = <int, int>{};

  VariantCatalogue _variants = VariantCatalogue.empty;

  List<ShotCup> _shots = const [];

  /// Products sold in recent sales, newest first.
  List<Product> _recentlySold = const [];

  /// Top-selling products today, as tile data.
  List<ProductTileData> _frequentlySold = const [];

  String _searchQuery = '';
  String? _selectedCategory;
  bool _loading = true;
  bool _processingPayment = false;
  EtimsIssuedReceipt? _pendingEtimsReceipt;
  bool _portionSheetOpen = false;
  bool _scanInFlight = false;
  String? _statusMessage;
  int? _discountApprovedBy;
  int? _orderDiscountReasonId;
  int? _heldCustomerId;

  bool _searchHasFocus = false;

  void _announceStatus(String message) {
    if (!mounted) return;
    setState(() => _statusMessage = message);
    unawaited(SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      TextDirection.ltr,
    ));
  }

  @override
  void initState() {
    super.initState();
    // The shell keeps this screen alive across tab switches, so it reloads when
    // the catalogue is written to rather than only when it is first shown.
    _shellTabs = context.read<HomeShellTabs>();
    _shellTabs.addListener(_onShellChanged);
    _appState = context.read<AppState>();
    _appState.addListener(_reloadCatalogue);
    _searchFocus.addListener(() {
      // The wedge buffer is disarmed while the search field holds focus, so a
      // human typing a product name can never be read as a scan. Tracked as
      // state rather than read from `FocusManager` at key time because the
      // listener fires *after* the key event that cleared it.
      final focused = _searchFocus.hasFocus;
      if (focused == _searchHasFocus) return;
      setState(() {
        _searchHasFocus = focused;
        if (focused) _wedge.reset();
      });
    });
    _loadProducts();
  }

  int _seenCatalogueGeneration = 0;

  void _onShellChanged() {
    final generation = _shellTabs.catalogueGenerationSeen;
    if (generation == _seenCatalogueGeneration) return;
    _seenCatalogueGeneration = generation;
    _loadProducts();
  }

  @override
  void clearForSession() {
    _cart.clear();
    _reservedByProduct.clear();
    _reservedByVariant.clear();
    _statusMessage = null;
    _searchController.clear();
    _recentlySold = const <Product>[];
    _frequentlySold = const <ProductTileData>[];
  }

  @override
  Future<void> reloadFromSession() => _loadProducts();

  @override
  Set<LiveReason> get liveReasons => const <LiveReason>{};

  @override
  Future<void> reloadFromLive() => _loadProducts();

  @override
  void dispose() {
    _appState.removeListener(_reloadCatalogue);
    _shellTabs.removeListener(_onShellChanged);
    _searchController.dispose();
    _searchFocus.dispose();
    _wedgeFocus.dispose();
    super.dispose();
  }

  /// Why the catalogue could not be read, or null.
  ///
  /// A till cannot sell without a catalogue, so this takes the pane over
  /// rather than being a toast: the error says what happened, and the retry
  /// button is the one thing that can fix it.
  String? _catalogueError;

  void _reloadCatalogue() {
    if (!mounted) return;
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    final db = DatabaseHelper.instance;
    final List<Object> results;
    try {
      final DateTime dayStart = DateTime(
        DateTime.now().year,
        DateTime.now().month,
        DateTime.now().day,
      );
      results = await Future.wait<Object>([
        db.getProducts(),
        VariantCatalogue.load(
          includeVariants:
              context.read<AppState>().shopProfile.navigation.showVariants,
        ),
        db.getShotCups(),
        db.topProducts(since: dayStart, limit: 10),
        db.getSales(since: dayStart, limit: 20, withItems: true),
        db.getCostPools(),
      ]);
    } on Object {
      // The read failed. Without this the loader's future ended in an
      // unhandled error and `_loading` stayed true FOREVER, so the pane
      // showed a spinner that never stopped — a till telling the cashier to
      // wait for something that was never going to arrive.
      if (!mounted) return;
      setState(() {
        _catalogueError = 'Could not load the catalogue. Please retry.';
        _loading = false;
      });
      return;
    }
    final products = results[0] as List<Product>;
    final catalogue = results[1] as VariantCatalogue;
    final cups = results[2] as List<ShotCup>;
    final topRows = results[3] as List<ProductSalesRow>;
    final recentSales = results[4] as List<Sale>;
    final poolRows = results[5] as List<Map<String, dynamic>>;
    final poolBalances = <int, int>{
      for (final pool in poolRows)
        (pool['id'] as num).toInt(): ((pool['invested_minor'] as num).toInt() -
                (pool['recovered_minor'] as num).toInt() -
                ((pool['written_off_minor'] as num?)?.toInt() ?? 0))
            .clamp(0, 0x7fffffffffffffff)
            .toInt(),
    };
    final liveIds = products.where((p) => p.active).map((p) => p.id).toSet();
    final shots = cups.where((c) => liveIds.contains(c.productId)).toList();
    if (mounted) {
      setState(() {
        _products = products.where((p) => p.active).toList();
        _costPoolRemainingMinor = poolBalances;
        _variants = catalogue;
        _shots = shots;
        _loading = false;
        // The catalogue is readable again, so the error has gone.
        _catalogueError = null;
      });
      // Frequently sold: top products by revenue today.
      final byId = <int, Product>{};
      for (final p in products.where((p) => p.active && p.id != null)) {
        byId[p.id!] = p;
      }
      final frequent = <ProductTileData>[];
      for (final row in topRows) {
        final p = byId[row.productId];
        if (p != null && frequent.length < 8) {
          frequent.add(_tileDataFor(p));
        }
      }
      // Recently sold: unique products from recent sales, newest first.
      final seen = <int>{};
      final recent = <Product>[];
      for (final sale in recentSales) {
        for (final item in sale.items) {
          final pid = item.productId;
          if (pid != 0 && !seen.contains(pid)) {
            seen.add(pid);
            final p = byId[pid];
            if (p != null) recent.add(p);
          }
        }
      }
      if (mounted) {
        setState(() {
          _frequentlySold = frequent;
          _recentlySold = recent;
        });
      }
    }
  }

  List<ShotCup> _shotsFor(Product product) =>
      context.read<AppState>().shopProfile.navigation.showMeasuredGoods
          ? _shots
              .where((c) =>
                  c.productId == product.id &&
                  measuredServingMillilitres(
                        c.capacity,
                        c.unit,
                        millilitresPerKilogram: product.millilitresPerKilogram,
                      ) !=
                      null)
              .toList()
          : const <ShotCup>[];

  double _cartUnitsFor(Product product) =>
      _reservedByProduct[product.id] ?? 0.0;

  double _cartUnitsForVariant(ProductVariant variant) =>
      _reservedByVariant[variant.id] ?? 0.0;

  void _rebuildReservations() {
    _reservedByProduct.clear();
    _reservedByVariant.clear();
    for (final line in _cart) {
      final variant = line.variant;
      if (variant != null && variant.id != null) {
        _reservedByVariant[variant.id!] =
            (_reservedByVariant[variant.id] ?? 0.0) + line.qty;
      } else if (line.shotCup != null) {
        final fraction = line.fraction;
        if (line.product.id != null) {
          _reservedByProduct[line.product.id!] =
              (_reservedByProduct[line.product.id] ?? 0.0) +
                  line.qty * fraction;
        }
      } else {
        if (line.product.id != null) {
          _reservedByProduct[line.product.id!] =
              (_reservedByProduct[line.product.id] ?? 0.0) +
                  line.qty * line.product.fractionFor(line.portion);
        }
      }
    }
  }

  Future<void> _reconcileOutstandingPayment(
      Map<String, dynamic> pending) async {
    final reference = pending['reference'] as String? ?? '';
    if (reference.isEmpty) {
      await DatabaseHelper.instance.resolvePendingPayment(reference);
      return;
    }

    final amount = pending['amount'];
    _announceStatus('Checking payment $reference…');
    // A reconcile is a status check, not a fresh purchase, so it gets a short
    // budget and visible progress rather than the 90s the sale flow uses. The
    // operator is told to try again if it is still unconfirmed.
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Row(
          children: [
            const SizedBox(
                width: 24, height: 24, child: CircularProgressIndicator()),
            const SizedBox(width: 16),
            Expanded(
                child: Text(AppLocalizations.of(context)
                    .sellCheckingPayment(reference))),
          ],
        ),
      ),
    );
    final outcome = await BackendService.pollPaymentStatus(reference,
        timeout: _pollTimeout);
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (outcome == PaymentOutcome.failed) {
      // Definitively declined: the basket was never charged, so dropping the
      // row is safe and unblocks the till.
      await DatabaseHelper.instance.resolvePendingPayment(reference);
      if (!mounted) return;
      _announceStatus('Payment $reference was declined. You can retry.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:
            Text(AppLocalizations.of(context).sellReferenceDeclined(reference)),
      ));
      return;
    }

    if (outcome == PaymentOutcome.success) {
      final recorded = await _recordReconciledSale(pending);
      if (!mounted) return;
      if (recorded) {
        setState(() {
          _cart.clear();
          _rebuildReservations();
        });
        _loadProducts();
      }
      return;
    }

    if (outcome == PaymentOutcome.sessionExpired ||
        outcome == PaymentOutcome.accessDenied ||
        outcome == PaymentOutcome.statusUnavailable) {
      final message = switch (outcome) {
        PaymentOutcome.sessionExpired =>
          'Your session expired while checking payment $reference. Sign in again before checking it. Do not charge again.',
        PaymentOutcome.accessDenied =>
          'You are not authorized to check payment $reference. Ask an administrator to reconcile it. Do not charge again.',
        _ =>
          'Payment status for $reference could not be checked. Try again when the service is available. Do not charge again.',
      };
      _announceStatus(message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }

    final message = outcome == PaymentOutcome.reviewRequired
        ? 'Payment $reference requires reconciliation. Do not charge again.'
        : 'Payment $reference is still unconfirmed. Do not charge again.';
    _announceStatus(message);
    final checkAgain = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).sellPaymentUnconfirmedTitle),
        content: Text(
            'Reference $reference${amount is num ? ' for ${formatMoney(Money.fromMajor(amount))}' : ''} ${outcome == PaymentOutcome.reviewRequired ? 'requires reconciliation before it can be recorded as paid.' : 'has not been confirmed by the provider.'} '
            'Do not charge the customer again. Check again later or contact support.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context).sellCheckAgainLater),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).sellCheckAgainAction),
          ),
        ],
      ),
    );
    if (checkAgain == true && mounted) {
      await _reconcileOutstandingPayment(pending);
    }
  }

  Future<bool> _recordReconciledSale(Map<String, dynamic> pending) async {
    // Read before the first await: the audit row written after the sale is
    // attributed from the session, and a BuildContext must not be held across
    // an await.
    final AppState state = context.read<AppState>();
    final reference = pending['reference'] as String? ?? '';
    // The row is the only record that this payment still needs booking. If it
    // has already gone — a concurrent reconcile, or the stale sweep — booking
    // it here would write the same sale to the ledger a second time.
    if (!await DatabaseHelper.instance.hasPendingPayment(reference)) {
      _announceStatus('Reference $reference was already reconciled.');
      return false;
    }
    try {
      final decoded = jsonDecode(pending['cart_json'] as String? ?? '[]');
      if (decoded is! List) return false;
      final items = <SaleItem>[];
      // The variant each line was sold as, so the sale's own transaction moves
      // that variant's count. It used to be a second, later deduction — a
      // window in which a crash sold a bottle and kept the count.
      for (final line in decoded) {
        if (line is! Map) continue;
        items.add(SaleItem(
          saleId: 0,
          productId: (line['productId'] as num?)?.toInt() ?? 0,
          productName: line['productName'] as String? ?? '',
          qty: (line['qty'] as num?)?.toDouble() ?? 0,
          unitPrice: Money.fromMinor((line['unitPrice'] as num?)?.toInt() ?? 0),
          unitCost: Money.fromMinor((line['unitCost'] as num?)?.toInt() ?? 0),
          discount:
              Money.fromMinor((line['discountMinor'] as num?)?.toInt() ?? 0),
          discountReasonId: (line['discountReasonId'] as num?)?.toInt(),
          priceOverridden: ((line['discountMinor'] as num?)?.toInt() ?? 0) > 0,
          portion: line['portion'] as String? ?? 'full',
          portionMl: (line['portionMl'] as num?)?.toInt() ?? 0,
          variantId: (line['variantId'] as num?)?.toInt(),
          variantName: line['variantName'] as String? ?? '',
        ));
      }
      if (items.isEmpty) return false;
      await DatabaseHelper.instance.recordSale(
        staffName: pending['staff_name'] as String? ?? 'Unknown',
        staffId: (pending['staff_id'] as num?)?.toInt(),
        items: items,
        // The provider confirmed the money, so authoritative stock already
        // moved server-side. Keep the local ledger consistent regardless of
        // any cached drift.
        enforceStock: false,
        paymentMethod: 'mpesa',
        paymentReference: reference,
      );
      BackendService.syncSalesToBackendInBackground();
      telemetry.recordSaleRecorded();
      // A reconciled payment is a sale the till never saw happen — the money
      // arrived from the provider, not from a cart on screen. That is precisely
      // the sale an audit log exists to explain.
      await recordActionAudit(
        state,
        action: AuditAction.saleRecorded,
        entity: AuditEntity.sale,
        entityId: reference,
        detail: '${items.length} line(s), M-Pesa, reconciled',
      );
      await DatabaseHelper.instance.resolvePendingPayment(reference);
      _announceStatus('Reconciled payment $reference and recorded the sale.');
      if (!mounted) return true;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          AppLocalizations.of(context)
              .sellPaymentReceivedSaleRecorded(reference),
        ),
      ));
      return true;
    } catch (_) {
      // The row must survive: the money is confirmed but the local ledger is
      // not, and dropping the row would lose the only copy of the basket.
      _announceStatus(
          'Payment $reference was received but needs manual repair.');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Payment $reference was received but could not be recorded locally. Keep this reference and contact support.'),
        ));
      }
      return false;
    }
  }

  /// The codes waiting to be added to the cart.
  ///
  /// A camera that keeps reading produces codes faster than a database lookup
  /// can answer, so they queue here rather than being dropped: the second
  /// scan of a trolley must not be the one that is lost.
  final List<ScanResult> _scanQueue = <ScanResult>[];

  /// Handles a code that arrived from a wedge scanner or the camera.
  ///
  /// Both sources funnel through here so a product added by scan is
  /// indistinguishable from one added by tapping the tile — same portion
  /// default, same stock re-validation, same merge into an existing line.
  ///
  /// The codes are applied ONE AT A TIME, in the order they were read. A
  /// camera reading continuously hands over the next code while the previous
  /// one is still being looked up, and that code waits its turn instead of
  /// being dropped on the floor.
  Future<void> _handleScan(ScanResult scan) async {
    _scanQueue.add(scan);
    if (_scanInFlight) return;
    _scanInFlight = true;
    try {
      while (_scanQueue.isNotEmpty) {
        await _applyScan(_scanQueue.removeAt(0));
      }
    } finally {
      _scanInFlight = false;
    }
  }

  Future<Product?> _promptAttachBarcode(String barcode) async {
    final products = _products;
    if (products.isEmpty) return null;
    return showDialog<Product>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Attach barcode $barcode to a product'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: products.length,
            itemBuilder: (ctx, i) {
              final p = products[i];
              return ListTile(
                title: Text(p.name),
                onTap: () => Navigator.of(ctx).pop(p),
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(AppLocalizations.of(context).cancel),
          ),
        ],
      ),
    );
  }

  /// Adds ONE scanned code to the cart.
  ///
  /// Resolved through `getScanTarget` rather than by barcode alone, because a
  /// code can belong to the product *or* to one of its variants and the two sell
  /// differently: a variant's code must add that variant, at the variant's price,
  /// out of the variant's stock. Resolving to the product and stopping there is
  /// charging the wrong price for the wrong thing.
  Future<void> _applyScan(ScanResult scan) async {
    final target = await DatabaseHelper.instance.getScanTarget(scan.normalised);
    if (!mounted) return;
    if (target == null) {
      // Unknown code: offer to attach it to an existing product so the next
      // scan resolves without re-typing the code.
      final chosen = await _promptAttachBarcode(scan.normalised);
      if (!mounted) return;
      if (chosen == null) {
        final message = AppLocalizations.of(context).sellScanNoProductBarcode;
        _announceStatus(message);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
        return;
      }
      await DatabaseHelper.instance
          .attachBarcodeToProduct(scan.normalised, chosen.id!);
      if (!mounted) return;
      // Re-resolve now that the code is attached.
      await _applyScan(scan);
      return;
    }
    final product = target.product;
    final variant = target.variant;
    final pack = target.pack;
    if (pack != null) {
      await _addToCartDirect(product, 'full',
          qty: pack.unitsPerPack, pack: pack);
      return;
    }
    if (variant == null && _variants.sellsAsVariants(product)) {
      // The product's own code on a product that is only sellable as one of
      // its variants. Refused out loud: adding the parent here would charge
      // the parent's price for something the owner never priced, and the
      // cashier would only find out at the stock count.
      final message =
          AppLocalizations.of(context).sellScanVariantOnlyMessage(product.name);
      _announceStatus(message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (variant != null && variant.stockQty <= 0) {
      final message = AppLocalizations.of(context)
          .sellScanVariantOutOfStockMessage(variant.label);
      _announceStatus(message);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    // A scan is a whole unit of whatever it resolved to. A sheet of choices
    // would cost one modal per label, which is unusable at a till; a half or
    // a different size is changed on the cart line instead.
    await _addToCartDirect(product, 'full', variant: variant);
  }

  /// Screen-level key handler for hardware wedge scanners.
  ///
  /// A `KeyboardListener` rather than autofocus on a hidden field: autofocus
  /// pops the soft keyboard over the cart, which is a worse problem than the
  /// one being solved. The listener sees every key the till receives while no
  /// field has focus and ignores everything while the search field does.
  void _onKeyEvent(KeyEvent event) {
    if (_searchHasFocus || _portionSheetOpen || _processingPayment) {
      _wedge.reset();
      return;
    }
    final scan = _wedge.onKey(event);
    if (scan == null) return;
    unawaited(_handleScan(scan));
  }

  Future<void> _scanWithCamera() async {
    // `push`, not `go`: the scanner is a screen the user comes back FROM with a
    // result, and `go` would replace the till in the shell's branch history.
    // The camera surface itself is deliberately a ROUTE rather than a pushed
    // `Navigator` page, so deep linking can reach it and the back button from
    // inside the viewfinder leaves the till.
    //
    // The scanner keeps reading until the operator closes it, so the codes
    // arrive WHILE it is open. The session is the channel between the two:
    // the scanner writes each code into it as it is read, and the till adds
    // each code to the cart as it lands. A scanner that stopped to hand back
    // one code and waited to be asked again would make a trolley take a
    // hundred taps.
    final ScanSession session = ScanSession();
    final StreamSubscription<ScanResult> subscription =
        session.codes.listen((ScanResult scan) {
      unawaited(_handleScan(scan));
    });

    try {
      final GoRouter router = GoRouter.of(context);
      // The popped copy is ignored ON PURPOSE: it is the list the scanner
      // hands back on its way out, for a route opened without a till behind
      // it. This till has already had every code live, and adding them again
      // would sell the same item twice.
      await router.push<List<ScanResult>>(Routes.cameraScan, extra: session);
    } catch (e) {
      if (!mounted) return;
      // The message names what to do NEXT, not what broke: a cashier mid-sale
      // with a queue behind them needs the wedge scanner or the product list,
      // not a stack trace. The wedge path is mentioned because it is the
      // fallback that never needs the camera at all.
      final l10n = AppLocalizations.of(context);
      _announceStatus(l10n.sellScanCameraError);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.sellScanCameraError)),
      );
    } finally {
      await subscription.cancel();
      await session.dispose();
    }
  }

  /// What the till grid needs to draw one product.
  ///
  /// Assembled here rather than inside the grid, because the rules — what
  /// counts as in the cart, whether the tile can be tapped, which price is the
  /// cheapest variant's — belong to the screen that owns the cart and the
  /// catalogue, not to a widget that draws a list.
  ProductTileData _tileDataFor(Product product) {
    final List<ProductVariant> variants = _variants.of(product);
    final bool sellsAsVariants = _variants.sellsAsVariants(product);
    final Money? fromPrice = sellsAsVariants && variants.isNotEmpty
        ? _variants.cheapestVariant(product)!.sellPrice
        : null;

    final double inCart = _cart
        .where((CartItem item) => item.product.id == product.id)
        .fold<double>(
          0,
          (double sum, CartItem item) => sum + item.stockUnits,
        );

    return ProductTileData(
      product: product,
      inCart: inCart,
      sellsAsVariants: sellsAsVariants,
      variantCount: variants.length,
      cheapestPrice: fromPrice,
      costPoolRemainingMinor: product.costPoolId == null
          ? null
          : ((_costPoolRemainingMinor[product.costPoolId] ?? 0) -
                  _costInCartForPool(product.costPoolId!))
              .clamp(0, 0x7fffffffffffffff)
              .toInt(),
      canTap: !product.trackStock ||
          product.stockQty > 0 ||
          sellsAsVariants ||
          product.costPoolId != null,
    );
  }

  int _costInCartForPool(int poolId) => _cart
          .where((CartItem item) => item.product.costPoolId == poolId)
          .fold<int>(0, (int allocated, CartItem item) {
        return allocated + item.total.minorUnits;
      });

  int _costForCartLine(int index) {
    final CartItem line = _cart[index];
    final int? poolId = line.product.costPoolId;
    if (poolId == null) return line.unitCost.times(line.qty).minorUnits;

    int remaining = (_costPoolRemainingMinor[poolId] ?? 0)
        .clamp(0, 0x7fffffffffffffff)
        .toInt();
    for (int i = 0; i < index; i++) {
      final CartItem previous = _cart[i];
      if (previous.product.costPoolId != poolId) continue;
      final int proceeds = previous.total.minorUnits;
      remaining -= proceeds < remaining ? proceeds : remaining;
    }

    final int itemCost = line.unitCost.times(line.qty).minorUnits;
    if (itemCost > 0) return itemCost;
    return line.total.minorUnits < remaining
        ? line.total.minorUnits
        : remaining;
  }

  double _availableUnitsFor(Product product) {
    if (product.costPoolId != null) return double.infinity;
    return product.stockQty - _cartUnitsFor(product);
  }

  Future<void> _addToCart(Product product) async {
    // Re-entrancy guard. `_addToCart` is async and opens a modal; a fast `_addToCart` is async and opens a modal; a fast
    // double-tap on a product tile, or a wedge scan landing mid-sheet, would
    // otherwise stack two sheets on top of each other.
    if (_portionSheetOpen) return;
    _portionSheetOpen = true;
    final variants = _variants.of(product);
    final sellsAsVariants = _variants.sellsAsVariants(product);
    final shots = _shotsFor(product);
    final l10n = AppLocalizations.of(context);
    // Nothing to choose means nothing to sell: a product with no price of its
    // own, no half, no quarter, no cup and no variant has never been set up
    // for the till. Opening an empty sheet would look like a broken tap, so
    // the till says which step is missing.
    final bool hasSomethingToSell = sellsAsVariants ||
        shots.isNotEmpty ||
        product.sellsWhole ||
        product.halfPrice != null ||
        product.quarterPrice != null;
    if (!hasSomethingToSell) {
      _portionSheetOpen = false;
      _say(l10n.sellNoPriceSetYet);
      return;
    }
    ServingChoice? choice;
    try {
      choice = await showModalBottomSheet<ServingChoice>(
        context: context,
        useRootNavigator: true,
        // The sheet scrolls now. It used to be a column in a sheet limited to
        // half the screen, and the quarter — the last portion before the
        // shots — was the first thing to go when the sheet was too short. On a
        // phone held sideways it always went.
        isScrollControlled: true,
        builder: (sheetContext) => ServingChoiceSheet(
          product: product,
          variants: variants,
          sellsAsVariants: sellsAsVariants,
          shots: shots,
          remainingStock: _availableUnitsFor(product),
          onChoose: (choice) => Navigator.of(sheetContext).pop(choice),
        ),
      );
    } finally {
      _portionSheetOpen = false;
    }
    if (choice == null || !mounted) return;
    // The sheet had the focus, and the focus goes back to the till — NOT to
    // the search field, which is a text field and would open the keyboard over
    // the catalogue with the cashier's half-typed name in it.
    _returnFocusToTill();
    if (choice is ServingChoiceShot) {
      final ShotCup cup = choice.cup;
      await _addToCartDirect(product, SalePortion.measured, shotCup: cup);
      return;
    }
    if (choice is ServingChoiceVariant) {
      final ProductVariant variant = choice.variant;
      await _addToCartDirect(product, 'full', variant: variant);
      return;
    }
    await _addToCartDirect(
      product,
      switch (choice) {
        ServingChoiceHalf() => 'half',
        ServingChoiceQuarter() => 'quarter',
        _ => 'full',
      },
    );
  }

  /// Gives the focus back to the till's own input.
  ///
  /// The scanner's listener is the till's focus when nothing else is: it is
  /// the thing that hears a barcode. A modal sheet takes the focus while it
  /// is open, and on the way out the framework gives it to the next focusable
  /// it can find — which is the SEARCH FIELD, because a text field wants the
  /// keyboard and the keyboard covers the catalogue.
  ///
  /// So the till says where the focus goes.
  void _returnFocusToTill() {
    if (_searchFocus.hasFocus) {
      _searchFocus.unfocus();
    }
    if (_wedgeFocus.canRequestFocus) {
      _wedgeFocus.requestFocus();
    }
  }

  void _say(String message) {
    _announceStatus(message);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addToCartDirect(Product product, String portion,
      {ProductVariant? variant,
      ShotCup? shotCup,
      ProductPack? pack,
      double qty = 1}) async {
    // Re-check against the loaded product rather than the caller's snapshot:
    // the tap and the resolution are separated by a frame, and stock moves.
    final current = _products.where((p) => p.id == product.id).firstOrNull;
    if (current == null) return;
    if (variant != null) {
      // The variant's own count, not the parent's. The parent's is the sum of
      // its variants for a variant product, so checking it here would let two
      // orders of Dark go through while Regular is the only one in stock.
      final available = variant.stockQty - _cartUnitsForVariant(variant);
      if (current.costPoolId == null && available < qty) {
        _say(available <= 0
            ? AppLocalizations.of(context).sellAllVariantInCart(variant.name)
            : AppLocalizations.of(context).sellNoVariantLeft(variant.name));
        return;
      }
      // Merges on the variant, not on the product: Dark and Regular are two
      // lines, and combining them would charge the first one's price for both.
      final existing = _cart.where((c) => c.variant?.id == variant.id);
      setState(() {
        if (existing.isNotEmpty) {
          existing.first.qty += qty;
        } else {
          _cart.add(CartItem(
              product: current, portion: 'full', qty: qty, variant: variant));
        }
        _rebuildReservations();
      });
      return;
    }
    if (pack != null) {
      final available = _availableUnitsFor(current);
      if (available < qty) {
        _say(current.costPoolId != null
            ? AppLocalizations.of(context).sellCostPoolUnavailable
            : AppLocalizations.of(context).sellNotEnoughLeft(current.name));
        return;
      }
      final existing = _cart.where((c) => c.pack?.id == pack.id);
      setState(() {
        if (existing.isNotEmpty) {
          existing.first.qty += qty;
        } else {
          _cart.add(CartItem(
            product: current,
            portion: 'full',
            qty: qty,
            pack: pack,
          ));
        }
        _rebuildReservations();
      });
      return;
    }
    if (shotCup != null) {
      // A shot comes out of the parent bottle, so it is checked and reserved
      // against the parent — not against a count of its own, which it has none
      // of. The amount reserved is the poured volume as a fraction of the
      // bottle, so twenty-five shots of a 750 ml spirit are one bottle.
      // A cup with NO size takes nothing that can be measured, so nothing is
      // reserved against the bottle: the owner did not say how big the shot
      // is, and the app does not guess. The shot is still sold, at its price.
      final double servingMl = measuredServingMillilitres(
            shotCup.capacity,
            shotCup.unit,
            millilitresPerKilogram: current.millilitresPerKilogram,
          ) ??
          0;
      final needed = servingMl <= 0 || current.bottleMl <= 0
          ? 0.0
          : (servingMl / current.bottleMl).clamp(0.0, 1.0);
      final available = _availableUnitsFor(current);
      if (current.costPoolId == null && available < needed) {
        _say(current.costPoolId != null
            ? AppLocalizations.of(context).sellCostPoolUnavailable
            : AppLocalizations.of(context).sellNotEnoughForShot(current.name));
        return;
      }
      // Merges on the cup, not on the product: a 30 ml shot and a 45 ml shot of
      // the same spirit are two lines at two prices, and combining them would
      // charge the first one's price for both.
      final existing = _cart.where((c) => c.shotCup?.id == shotCup.id);
      setState(() {
        if (existing.isNotEmpty) {
          existing.first.qty++;
        } else {
          _cart.add(CartItem(
            product: current,
            portion: SalePortion.measured,
            qty: 1,
            shotCup: shotCup,
          ));
        }
        _rebuildReservations();
      });
      return;
    }
    final needed = current.fractionFor(portion);
    if (current.costPoolId == null && _availableUnitsFor(current) < needed) {
      _say(current.costPoolId != null
          ? AppLocalizations.of(context).sellCostPoolUnavailable
          : AppLocalizations.of(context).sellNotEnoughLeft(current.name));
      return;
    }
    final existing = _cart.where((c) =>
        c.variant == null &&
        c.shotCup == null &&
        c.product.id == current.id &&
        c.portion == portion);
    setState(() {
      if (existing.isNotEmpty) {
        existing.first.qty += qty;
      } else {
        _cart.add(CartItem(product: current, portion: portion, qty: qty));
      }
      _rebuildReservations();
    });
  }

  void _updateQty(int index, double delta) {
    setState(() {
      _cart[index].qty = (_cart[index].qty + delta).clamp(0, 999).toDouble();
      if (_cart[index].qty == 0) _cart.removeAt(index);
      _rebuildReservations();
    });
  }

  void _removeFromCart(int index) {
    setState(() {
      _cart.removeAt(index);
      _rebuildReservations();
    });
  }

  Future<void> _holdCart() async {
    if (_cart.isEmpty) return;
    final state = context.read<AppState>();
    Customer? heldCustomer;
    final attachCustomer = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).holdSale),
        content:
            Text(AppLocalizations.of(context).attachACustomerToThisHeldSale),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.of(context).noCustomer),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppLocalizations.of(context).chooseCustomer),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (attachCustomer == true) {
      heldCustomer = await _pickCustomerForCredit(context);
      if (!mounted) return;
    }
    final lines = <Map<String, Object?>>[
      for (final line in _cart)
        {
          'product_id': line.product.id!,
          'product_name': line.foldedName,
          'qty': line.qty,
          'portion': line.portion,
          'portion_ml': line.portionMl,
          'variant_id': line.variant?.id,
          'variant_name': line.variant?.name ?? '',
          'shot_cup_id': line.shotCup?.id,
          'shot_label': line.shotCup?.label,
          'shot_capacity_ml': line.portionMl,
          'shot_price': line.shotCup?.price.minorUnits,
          'unit_price': line.unitPrice.minorUnits,
          'unit_cost': line.unitCost.minorUnits,
          'discount_minor': line.discountMinor,
          'discount_reason_id': line.discountReasonId,
          'pack_id': line.pack?.id,
          'pack_qty':
              line.pack == null ? null : line.qty / line.pack!.unitsPerPack,
        },
    ];
    await DatabaseHelper.instance.holdCart(
      uuid: 'hold-${DateTime.now().microsecondsSinceEpoch}',
      staffName: state.currentStaffName ?? 'Unknown',
      staffId: state.currentStaffId,
      customerId: heldCustomer?.id,
      lines: lines,
    );
    if (!mounted) return;
    setState(() {
      _cart.clear();
      _heldCustomerId = null;
      _rebuildReservations();
    });
    _announceStatus('Sale held.');
  }

  Future<void> _showHeldCarts() async {
    final held = await DatabaseHelper.instance.getHeldCarts();
    if (!mounted) return;
    final cartId = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: held.isEmpty
            ? Padding(
                padding: EdgeInsets.all(24),
                child: Text(AppLocalizations.of(context).noHeldSales))
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final row in held)
                    ListTile(
                      leading: const Icon(Icons.pause_circle_outline),
                      title: Text(row['customer_name'] as String? ??
                          row['staff_name'] as String),
                      subtitle: Text(
                          '${row['line_count']} lines · ${row['created_at']}'),
                      onTap: () => Navigator.pop(context, row['id'] as int),
                    ),
                ],
              ),
      ),
    );
    if (!mounted || cartId == null) return;
    if (_cart.isNotEmpty) {
      _announceStatus(
          'Finish or hold the current sale before resuming another.');
      return;
    }
    final rows = await DatabaseHelper.instance.getHeldCartLines(cartId);
    final restored = <CartItem>[];
    bool priceChanged = false;
    // Pre-fetch packs for every product that has a pack line, once.
    final packsByProduct = <int, List<ProductPack>>{};
    final productIdsWithPacks =
        rows.map((r) => (r['product_id'] as num).toInt()).toSet();
    for (final pid in productIdsWithPacks) {
      packsByProduct[pid] = await DatabaseHelper.instance.getProductPacks(pid);
    }
    final productsById = <int, Product>{
      for (final candidate in _products)
        if (candidate.id != null) candidate.id!: candidate,
    };
    for (final row in rows) {
      final productId = (row['product_id'] as num).toInt();
      final product = productsById[productId];
      if (product == null) {
        _announceStatus('A held product is no longer available.');
        return;
      }
      final variantId = (row['variant_id'] as num?)?.toInt();
      final variant = _variants.byId(variantId);
      final shotsById = <int, ShotCup>{
        for (final candidate in _shots)
          if (candidate.id != null) candidate.id!: candidate,
      };
      final shotId = (row['shot_cup_id'] as num?)?.toInt();
      final shot = shotsById[shotId];
      ProductPack? pack;
      final packId = (row['pack_id'] as num?)?.toInt();
      if (packId != null) {
        final packs = packsByProduct[productId] ?? const <ProductPack>[];
        pack = packs.where((candidate) => candidate.id == packId).firstOrNull;
      }
      final line = CartItem(
        product: product,
        portion: row['portion'] as String,
        qty: (row['qty'] as num).toDouble(),
        variant: variant,
        shotCup: shot,
        pack: pack,
      )
        ..discountMinor = (row['discount_minor'] as num?)?.toInt() ?? 0
        ..discountReasonId = (row['discount_reason_id'] as num?)?.toInt();
      if (line.unitPrice.minorUnits != (row['unit_price'] as num).toInt()) {
        priceChanged = true;
      }
      restored.add(line);
    }
    final productUnits = <int, double>{};
    final variantUnits = <int, double>{};
    for (final line in restored) {
      if (line.variant?.id != null) {
        variantUnits[line.variant!.id!] =
            (variantUnits[line.variant!.id!] ?? 0) + line.qty;
      } else if (line.product.id != null) {
        productUnits[line.product.id!] =
            (productUnits[line.product.id!] ?? 0) + line.stockUnits;
      }
    }
    final stockFailure = productUnits.entries.any((entry) {
          final product = _products.firstWhere((p) => p.id == entry.key);
          if (product.costPoolId != null) return false;
          return entry.value > product.stockQty + 1e-9;
        }) ||
        variantUnits.entries.any((entry) {
          final variant = _variants.byId(entry.key);
          return variant == null || entry.value > variant.stockQty + 1e-9;
        });
    if (stockFailure) {
      _announceStatus(
          'Held sale needs more stock than is currently available.');
      return;
    }
    if (priceChanged) {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(AppLocalizations.of(context).pricesChanged),
          content: const Text(
            'One or more held items have a different current price. The current prices will be used.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppLocalizations.of(context).keepHeldSale),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(AppLocalizations.of(context).useCurrentPrices),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }
    setState(() {
      _cart
        ..clear()
        ..addAll(restored);
      _heldCustomerId =
          (held.firstWhere((row) => row['id'] == cartId)['customer_id'] as num?)
              ?.toInt();
      _rebuildReservations();
    });
    await DatabaseHelper.instance.deleteHeldCart(cartId);
    _announceStatus(priceChanged
        ? 'Held sale resumed with current prices.'
        : 'Held sale resumed.');
  }

  Money get _total => sumMoney(_cart.map((item) => item.total));

  static const _offlinePaymentLabels = <String, String>{
    'cash': 'Cash',
    'card': 'Card',
    'bank_transfer': 'Bank transfer',
    'mobile_money_manual': 'Mobile money (manual)',
  };

  Future<IncomingPayment?> _matchingIncomingTillPayment() async {
    final local = await DatabaseHelper.instance
        .getIncomingPayments(status: 'unclaimed', limit: 50);
    final candidates = <IncomingPayment>[...local];
    if (await BackendService.isBackendLinked) {
      try {
        final remote = await BackendService.fetchIncomingMpesa();
        for (final payment in remote) {
          await DatabaseHelper.instance.upsertIncomingPayment(payment);
          if (candidates.every((item) => item.remoteId != payment.remoteId)) {
            candidates.add(payment);
          }
        }
      } catch (_) {
        // Keep the cached list usable when the till has briefly lost signal.
      }
    }
    final matches = candidates
        .where((payment) => payment.amount >= _total)
        .toList()
      ..sort((a, b) {
        final exact =
            (a.amount == _total ? 0 : 1).compareTo(b.amount == _total ? 0 : 1);
        return exact == 0 ? b.receivedAt.compareTo(a.receivedAt) : exact;
      });
    return matches.isEmpty ? null : matches.first;
  }

  /// The name of a payment method, in the app's own words.
  ///
  /// The same names the receipt prints, so the screen and the paper cannot
  /// disagree about how a sale was paid for.
  String _paymentLabel(String method) {
    switch (method) {
      case 'cash':
        return AppLocalizations.of(context).sellCompletePaidCash;
      case 'mpesa':
        return AppLocalizations.of(context).sellCompletePaidMpesa;
      case 'mpesa_till':
        return 'M-Pesa paid to till';
      case 'credit':
        return AppLocalizations.of(context).sellPaymentOnAccount;
      case 'card':
        return AppLocalizations.of(context).sellCompletePaidCard;
      case 'bank_transfer':
        return AppLocalizations.of(context).sellCompletePaidBank;
      case 'mobile_money_manual':
        return AppLocalizations.of(context).sellCompletePaidMobileMoney;
      default:
        return AppLocalizations.of(context).sellCompletePaidOtherGeneric;
    }
  }

  /// THE CUSTOMER PICKER — the sell flow's on-account sheet, public and
  /// shared with the customers screen.
  Future<Customer?> _pickCustomerForCredit(BuildContext context) =>
      showCustomerPickerSheet(context, persistNewCustomer: false);

  SaleItem _saleItemFor(CartItem line) => SaleItem(
        saleId: 0,
        productId: line.product.id!,
        productName: line.foldedName,
        qty: line.qty,
        unitPrice: line.unitPrice,
        unitCost: line.unitCost,
        listUnitPrice: line.unitPrice,
        discount: Money.fromMinor(line.discountMinor),
        discountReasonId: line.discountReasonId,
        priceOverridden: line.discountMinor > 0,
        portion: line.portion,
        // A variant's own serving size, not a fraction of the parent's bottle:
        // "Dark 500 ml" is 500ml however big the parent bottle is. A shot's is
        // its cup's fixed capacity, which is the same idea.
        portionMl: line.portionMl.toInt(),
        // Which variant was sold, so the sale transaction can move that
        // variant's OWN count. The deduction happens inside the sale's
        // transaction, not after it — see [DatabaseHelper.recordSale].
        variantId: line.variant?.id,
        packId: line.pack?.id,
        packQty: line.pack == null ? null : line.qty / line.pack!.unitsPerPack,
        variantName: line.variant?.name ?? '',
      );

  Future<void> _editCartLine(int index) async {
    final db = DatabaseHelper.instance;
    if (!context.read<AppState>().hasPermission(PermissionKey.giveDiscount)) {
      return;
    }
    if (!await db.getDiscountsEnabled() || !mounted) return;
    final line = _cart[index];
    final appState = context.read<AppState>();
    final isManager =
        appState.isOwnerSession || appState.role == ShopRole.manager;
    final capPercent = await db.getDiscountPercent(
      isManager
          ? DatabaseHelper.settingManagerDiscountPercent
          : DatabaseHelper.settingCashierDiscountPercent,
    );
    final reasons = await db.getDiscountReasons();
    if (!mounted) return;
    final amount = TextEditingController(
        text: Money.fromMinor(line.discountMinor).asMajor.toStringAsFixed(2));
    int? reasonId = line.discountReasonId;
    final result = await showDialog<(Money, int?)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Discount ${line.cartTitle}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amount,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Discount (KSh)', hintText: '0.00'),
              ),
              if (reasons.isNotEmpty)
                DropdownButtonFormField<int?>(
                  initialValue: reasonId,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: [
                    DropdownMenuItem<int?>(
                        value: null,
                        child: Text(AppLocalizations.of(context).noReason)),
                    for (final row in reasons)
                      DropdownMenuItem<int?>(
                          value: row['id'] as int,
                          child: Text(row['name'] as String)),
                  ],
                  onChanged: (value) => setDialogState(() => reasonId = value),
                ),
              const SizedBox(height: 8),
              Text('Allowed here: up to $capPercent%'),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(AppLocalizations.of(context).cancel)),
            FilledButton(
              onPressed: () {
                final parsed = parseMoneyInput(amount.text.trim());
                if (parsed == null || parsed < 0) return;
                Navigator.pop(context, (Money.fromMajor(parsed), reasonId));
              },
              child: Text(AppLocalizations.of(context).apply),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    if (!mounted || result == null) return;
    final discount = result.$1;
    final original = line.unitPrice.times(line.qty);
    if (discount > original) return;
    final cap =
        Money.fromMinor((original.minorUnits * capPercent / 100).round());
    final requiresPermissionApproval =
        appState.permissionMode(PermissionKey.giveDiscount) ==
            PermissionMode.approval;
    if ((discount > cap && !isManager) || requiresPermissionApproval) {
      final approver = await showManagerApprovalSheet(
        context,
        purpose: 'Approve this discount on ${line.cartTitle}',
      );
      if (!mounted || approver == null) return;
      _discountApprovedBy = approver.id;
    }
    if (await db.getDiscountReasonRequired() &&
        discount.minorUnits > 0 &&
        result.$2 == null) {
      return;
    }
    if (!await db.getDiscountBelowCostAllowed() &&
        original - discount < line.unitCost.times(line.qty)) {
      return;
    }
    setState(() {
      line.discountMinor = discount.minorUnits;
      line.discountReasonId = result.$2;
    });
  }

  Future<void> _applyOrderDiscount() async {
    if (!context.read<AppState>().hasPermission(PermissionKey.giveDiscount)) {
      return;
    }
    final db = DatabaseHelper.instance;
    if (!await db.getDiscountsEnabled() || _cart.isEmpty || !mounted) return;
    final state = context.read<AppState>();
    final isManager = state.isOwnerSession || state.role == ShopRole.manager;
    final capPercent = await db.getDiscountPercent(
      isManager
          ? DatabaseHelper.settingManagerDiscountPercent
          : DatabaseHelper.settingCashierDiscountPercent,
    );
    final reasons = await db.getDiscountReasons();
    if (!mounted) return;
    final amountController = TextEditingController();
    int? reasonId;
    final result = await showDialog<(Money, int?)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(AppLocalizations.of(context).orderDiscount),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountController,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Discount (KSh)',
                  hintText: '0.00',
                ),
              ),
              if (reasons.isNotEmpty)
                DropdownButtonFormField<int?>(
                  initialValue: reasonId,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: [
                    DropdownMenuItem<int?>(
                        value: null,
                        child: Text(AppLocalizations.of(context).noReason)),
                    for (final row in reasons)
                      DropdownMenuItem<int?>(
                        value: row['id'] as int,
                        child: Text(row['name'] as String),
                      ),
                  ],
                  onChanged: (value) => setDialogState(() => reasonId = value),
                ),
              const SizedBox(height: 8),
              Text('Allowed here: up to $capPercent%'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () {
                final parsed = parseMoneyInput(amountController.text.trim());
                if (parsed == null || parsed < 0) return;
                Navigator.pop(
                    dialogContext, (Money.fromMajor(parsed), reasonId));
              },
              child: Text(AppLocalizations.of(context).apply),
            ),
          ],
        ),
      ),
    );
    amountController.dispose();
    if (!mounted || result == null) return;

    final requested = result.$1;
    final gross = _cart
        .map((line) => line.unitPrice.times(line.qty))
        .toList(growable: false);
    final available = sumMoney(gross).minorUnits -
        _cart.fold<int>(0, (sum, line) => sum + line.discountMinor);
    if (requested.minorUnits > available) return;
    final cap = Money.fromMinor(
        divideMoneyHalfUp(sumMoney(gross).minorUnits * capPercent, 100));
    final requiresPermissionApproval =
        state.permissionMode(PermissionKey.giveDiscount) ==
            PermissionMode.approval;
    if ((requested > cap && !isManager) || requiresPermissionApproval) {
      final approver = await showManagerApprovalSheet(
        context,
        purpose: 'Approve this order discount',
      );
      if (!mounted || approver == null) return;
      _discountApprovedBy = approver.id;
    }
    if (await db.getDiscountReasonRequired() &&
        requested.minorUnits > 0 &&
        result.$2 == null) {
      return;
    }

    // Allocate cents by largest remainder, using the line gross as the weight.
    // No double enters this calculation, and the shares always sum exactly to
    // the requested order discount.
    final weightTotal =
        gross.fold<int>(0, (sum, value) => sum + value.minorUnits);
    if (weightTotal <= 0) return;
    final shares = largestRemainderAllocation(
      requested.minorUnits,
      gross.map((value) => value.minorUnits).toList(),
    );
    if (!await db.getDiscountBelowCostAllowed()) {
      for (var i = 0; i < _cart.length; i++) {
        final line = _cart[i];
        final newDiscount = line.discountMinor + shares[i];
        if (line.unitPrice.times(line.qty).minorUnits - newDiscount <
            line.unitCost.times(line.qty).minorUnits) {
          return;
        }
      }
    }
    setState(() {
      _orderDiscountReasonId = result.$2;
      for (var i = 0; i < _cart.length; i++) {
        _cart[i]
          ..discountMinor += shares[i]
          ..discountReasonId = result.$2;
      }
    });
  }

  bool _validateItemCosts(AppState state) {
    if (!state.shopProfile.requiresItemCostForSale) return true;
    for (final line in _cart) {
      if (line.unitCost.minorUnits <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).sellItemNeedsCost(line.product.name),
            ),
          ),
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _checkoutOffline() async {
    if (_cart.isEmpty || _processingPayment) return;

    // Credit, read BEFORE the dialog opens: a sheet that queries the
    // database while painting itself does I/O mid-build.
    final AppState dialogState = context.read<AppState>();
    if (!_validateItemCosts(dialogState)) return;
    final DatabaseHelper dialogDb = DatabaseHelper.instance;
    final bool creditEnabled = await dialogDb.getCreditEnabled();
    final bool cashiersAllowed = await dialogDb.getCreditCashiersAllowed();
    final bool canSellOnAccount = creditEnabled &&
        dialogState.hasPermission(PermissionKey.sellOnCredit) &&
        (dialogState.isOwnerSession ||
            dialogState.role == ShopRole.manager ||
            cashiersAllowed);
    final bool canApproveTillOverpayment =
        dialogState.isOwnerSession || dialogState.role == ShopRole.manager;
    final IncomingPayment? incomingTillPayment =
        await _matchingIncomingTillPayment();

    final amountController =
        TextEditingController(text: _total.asMajor.toStringAsFixed(2));
    final splitAmountController =
        TextEditingController(text: (_total.asMajor / 2).toStringAsFixed(2));
    final referenceController = TextEditingController();
    var method = 'cash';
    var firstSplitMethod = 'cash';
    var splitMethod = 'card';
    Customer? onAccountCustomer;
    DateTime? onAccountDueDate;
    if (_heldCustomerId != null) {
      onAccountCustomer = await dialogDb.getCustomerById(_heldCustomerId!);
    }
    // Every fact the dialog itself reads was taken before the await above;
    // the one context the dialog always needs is guarded here by mounted.
    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          int? minorAmount(String value) {
            final parsed = parseMoneyInput(value.trim());
            return parsed == null ? null : Money.fromMajor(parsed).minorUnits;
          }

          final firstMinor = minorAmount(amountController.text);
          final secondMinor = minorAmount(splitAmountController.text);
          final paidMinor = (firstMinor ?? 0) + (secondMinor ?? 0);
          final remainingMinor = _total.minorUnits - paidMinor;

          return AlertDialog(
            title: Text(l10n.sellOfflinePaymentTitle),
            content: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                AppLocalizations.of(context)
                    .sellSaleTotalLabel(formatMoney(_total)),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration:
                    InputDecoration(labelText: l10n.sellPaymentMethodLabel),
                items: <DropdownMenuItem<String>>[
                  for (final entry in _offlinePaymentLabels.entries)
                    DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  if (incomingTillPayment != null)
                    DropdownMenuItem<String>(
                      value: 'mpesa_till',
                      child: Text(AppLocalizations.of(context).mPesaPaidToTill),
                    ),
                  DropdownMenuItem<String>(
                      value: 'split',
                      child: Text(AppLocalizations.of(context).splitPayment)),
                  // Customer credit / tab is always visible; disabled with a
                  // reason when unavailable.
                  DropdownMenuItem<String>(
                    value: 'credit',
                    enabled: canSellOnAccount,
                    child: Text(l10n.sellPaymentOnAccount),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => method = value);
                },
              ),
              if (!canSellOnAccount) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  !creditEnabled
                      ? 'Disabled by shop settings'
                      : 'You do not have permission to record credit sales',
                  style: AppTypography.of(context).labelSmall?.copyWith(
                        color: AppColors.of(context).onSurfaceMuted,
                      ),
                ),
              ],
              // On account: WHO takes the goods — the picker beside a clear
              // label, and no amount field at all (nothing is "received").
              if (method == 'credit') ...<Widget>[
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.account_balance_outlined),
                  title: Text(
                    onAccountCustomer?.name ?? l10n.sellCreditNoCustomer,
                  ),
                  subtitle: onAccountCustomer == null
                      ? null
                      : Text(onAccountCustomer?.phoneDisplay ?? ''),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final Customer? picked =
                        await _pickCustomerForCredit(context);
                    if (picked == null) return;
                    setDialogState(() => onAccountCustomer = picked);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: Text(l10n.creditDueDateLabel),
                  subtitle: Text(
                    onAccountDueDate == null
                        ? l10n.creditDueDateNotRecorded
                        : MaterialLocalizations.of(context)
                            .formatMediumDate(onAccountDueDate!),
                  ),
                  trailing: onAccountDueDate == null
                      ? const Icon(Icons.chevron_right)
                      : IconButton(
                          tooltip: l10n.creditDueDateClear,
                          onPressed: () =>
                              setDialogState(() => onAccountDueDate = null),
                          icon: const Icon(Icons.close),
                        ),
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate:
                          onAccountDueDate ?? now.add(const Duration(days: 30)),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setDialogState(() => onAccountDueDate = picked);
                    }
                  },
                ),
              ] else if (method == 'split') ...<Widget>[
                const SizedBox(height: 12),
                Text(AppLocalizations.of(context)
                    .firstTenderRemainingIsPaidByTheSecondTender),
                DropdownButtonFormField<String>(
                  initialValue: firstSplitMethod,
                  decoration: const InputDecoration(labelText: 'First tender'),
                  items: [
                    for (final entry in _offlinePaymentLabels.entries)
                      if (entry.key != 'credit')
                        DropdownMenuItem(
                            value: entry.key, child: Text(entry.value)),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => firstSplitMethod = value);
                    }
                  },
                ),
                TextField(
                  controller: amountController,
                  decoration: const InputDecoration(labelText: 'First amount'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setDialogState(() {}),
                ),
                DropdownButtonFormField<String>(
                  initialValue: splitMethod,
                  decoration: const InputDecoration(labelText: 'Second tender'),
                  items: [
                    for (final entry in _offlinePaymentLabels.entries)
                      if (entry.key != 'credit')
                        DropdownMenuItem(
                            value: entry.key, child: Text(entry.value)),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => splitMethod = value);
                    }
                  },
                ),
                TextField(
                  controller: splitAmountController,
                  decoration: const InputDecoration(labelText: 'Second amount'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'Due ${formatMoney(_total)} · Paid ${formatMoney(Money.fromMinor(paidMinor))} · '
                    'Remaining ${formatMoney(Money.fromMinor(remainingMinor))}',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: referenceController,
                  decoration:
                      InputDecoration(labelText: l10n.sellReferenceLabel),
                ),
              ] else ...<Widget>[
                const SizedBox(height: 12),
                if (method == 'mpesa_till')
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text(AppLocalizations.of(context).incomingPayment),
                    subtitle: Text(
                      '${formatMoney(incomingTillPayment!.amount)} · '
                      '${incomingTillPayment.transactionId}'
                      '${incomingTillPayment.amount > _total ? ' · overpayment' : ''}',
                    ),
                  )
                else
                  TextField(
                    controller: amountController,
                    decoration: InputDecoration(
                      labelText: method == 'cash'
                          ? 'Amount received'
                          : 'Amount confirmed',
                      prefixText: 'KSh ',
                      helperText: method == 'cash'
                          ? 'Extra amount is recorded as change.'
                          : 'Must match the sale total.',
                    ),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                    ],
                    autofocus: true,
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: referenceController,
                  decoration: InputDecoration(
                    labelText: l10n.sellReferenceLabel,
                  ),
                  textInputAction: TextInputAction.done,
                ),
              ],
            ])),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(AppLocalizations.of(context).actionCancel)),
              FilledButton(
                onPressed: () async {
                  if (method == 'credit') {
                    // Who takes it: the customer is the sale's address, and
                    // the charge lands on their ledger inside the sale txn.
                    if (onAccountCustomer == null) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(
                        content: Text(l10n.sellCreditPickCustomer),
                      ));
                      return;
                    }
                    Navigator.pop(dialogContext, <String, dynamic>{
                      'method': 'credit',
                      'customer_id': onAccountCustomer!.id,
                      'customer': onAccountCustomer,
                      'credit_due_date': onAccountDueDate == null
                          ? null
                          : creditDueDateValue(onAccountDueDate!),
                    });
                    return;
                  }
                  if (method == 'split') {
                    final first = parseMoneyInput(amountController.text.trim());
                    final second =
                        parseMoneyInput(splitAmountController.text.trim());
                    final firstMoney =
                        first == null ? null : Money.fromMajor(first);
                    final secondMoney =
                        second == null ? null : Money.fromMajor(second);
                    if (firstMoney == null ||
                        secondMoney == null ||
                        firstMoney + secondMoney != _total ||
                        firstMoney.isNegative ||
                        secondMoney.isNegative) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(
                          content: Text(AppLocalizations.of(context)
                              .tendersMustEqualTheTotal)));
                      return;
                    }
                    Navigator.pop(dialogContext, {
                      'method': 'split',
                      'first_method': firstSplitMethod,
                      'first_amount': '${firstMoney.minorUnits}',
                      'split_method': splitMethod,
                      'split_amount': '${secondMoney.minorUnits}',
                      'reference': referenceController.text.trim(),
                    });
                    return;
                  }
                  final typed = method == 'mpesa_till'
                      ? incomingTillPayment!.amount.asMajor
                      : parseMoneyInput(amountController.text.trim());
                  final amount = typed == null ? null : Money.fromMajor(typed);
                  if (amount == null ||
                      amount < _total ||
                      (method != 'cash' &&
                          method != 'mpesa_till' &&
                          (amount - _total).minorUnits.abs() > 1)) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(
                      content: Text(method == 'cash'
                          ? 'Amount received must be at least ${formatMoney(_total)}.'
                          : 'Amount confirmed must equal ${formatMoney(_total)}.'),
                    ));
                    return;
                  }
                  if (method == 'mpesa_till' &&
                      incomingTillPayment!.amount > _total &&
                      !canApproveTillOverpayment) {
                    final approver = await showManagerApprovalSheet(
                      dialogContext,
                      purpose: 'Approve M-Pesa overpayment and change',
                    );
                    if (approver == null ||
                        !mounted ||
                        !dialogContext.mounted) {
                      return;
                    }
                  }
                  Navigator.pop(dialogContext, {
                    'method': method,
                    'amount': amount.minorUnits.toString(),
                    'customer': onAccountCustomer,
                    'reference': method == 'mpesa_till'
                        ? incomingTillPayment!.remoteId
                        : referenceController.text.trim(),
                  });
                },
                child: Text(l10n.sellRecordSaleAction),
              ),
            ],
          );
        },
      ),
    );
    amountController.dispose();
    splitAmountController.dispose();
    referenceController.dispose();
    if (result == null || !mounted) return;
    if (result['method'] == 'credit') {
      await _checkout(
        'credit',
        amountTendered: _total,
        customerId: result['customer_id'] as int?,
        customerDraft: result['customer'] as Customer?,
        creditDueDate: result['credit_due_date'] as String?,
      );
      return;
    }
    if (result['method'] == 'split') {
      await _checkout(
        'split',
        amountTendered: _total,
        paymentReference:
            result['reference']!.isEmpty ? null : result['reference'],
        tenders: [
          SaleTender(
              method: result['first_method']!,
              amount: Money.fromMinor(int.parse(result['first_amount']!))),
          SaleTender(
              method: result['split_method']!,
              amount: Money.fromMinor(int.parse(result['split_amount']!))),
        ],
      );
      return;
    }
    await _checkout(
      result['method']!,
      amountTendered: Money.fromMinor(int.parse(result['amount']!)),
      paymentReference:
          result['reference']!.isEmpty ? null : result['reference'],
    );
  }

  Future<void> _checkout(
    String paymentMethod, {
    required Money amountTendered,
    String? paymentReference,
    int? customerId,
    Customer? customerDraft,
    String? creditDueDate,
    List<SaleTender>? tenders,
  }) async {
    if (_cart.isEmpty || _processingPayment) return;

    final state = context.read<AppState>();
    if (!_validateItemCosts(state)) return;
    final requireUnitCost = state.shopProfile.requiresItemCostForSale;

    // Resolved once, before the sale is written, so the queue decision and the
    // post-sale flush cannot disagree about whether this sale owes KRA a
    // receipt.
    final etimsEnabled = await EtimsService().isEnabledForSales();

    // Resolve the signed-in person's id so the sale carries a stable
    // `staff_id`. Ledger attribution is keyed on that id, not the display
    // name, so cash sales must record it too or cashier deletion silently
    // leaves the real name on the ledger.
    //
    // An owner who opened a shift has an id (signInAsOwner(staffId:)), and
    // `expectedCashForShift` scopes by that id — so owner cash sales must
    // record it too, or they vanish from the till reconciliation. The name
    // lookup below is only a fallback for rows whose id was never set.
    int? staffId = state.currentStaffId;
    if (staffId == null) {
      final staff = await DatabaseHelper.instance.getStaff();
      final match = staff.where((s) => s.name == state.currentStaffName);
      staffId = match.isEmpty ? null : match.first.id;
    }

    // The credit wall, judged BEFORE anything is written: the limit comes
    // from the ledger's balance, and an over-limit sale in block mode goes
    // through the wall only with a manager's PIN — the approval sheet names
    // who allowed it, and the database re-judges the same rule inside its
    // transaction.
    int? creditApprovedBy;
    if (paymentMethod == 'credit' &&
        (customerId != null || customerDraft != null)) {
      final Customer? customer = customerId == null
          ? customerDraft
          : await DatabaseHelper.instance.getCustomerById(customerId);
      if (customer != null && customer.active) {
        final int defaultLimit =
            await DatabaseHelper.instance.getCreditDefaultLimit();
        final int limit = customer.effectiveLimit(defaultLimit);
        final int wouldOwe = customer.balanceMinor + _total.minorUnits;
        if (wouldOwe > limit) {
          // The mode is read BEFORE anything opens: a context cannot cross
          // an awaited gap, and the message belongs beside the wall, not
          // beside the vote.
          final String mode =
              await DatabaseHelper.instance.getCreditLimitMode();
          // The reads above crossed an await: the sheet may open only while
          // this screen still fronts the user.
          if (!mounted) return;
          final AppLocalizations l10n = AppLocalizations.of(context);
          final String purpose = l10n.sellCreditOverLimit(
              customer.name, formatMoney(Money.fromMinor(wouldOwe)));
          if (mode != 'warn') {
            // No answer is NOT an approval; the sale stops here.
            final Staff? approver =
                await showManagerApprovalSheet(context, purpose: purpose);
            if (!mounted) return;
            if (approver == null) {
              setState(() => _processingPayment = false);
              return;
            }
            creditApprovedBy = approver.id;
          } else {
            final bool allowed = await showCreditLimitWarning(
              context,
              purpose: purpose,
            );
            if (!mounted) return;
            if (!allowed) {
              setState(() => _processingPayment = false);
              return;
            }
          }
        }
      }
    }

    // Prevent double-submit
    setState(() => _processingPayment = true);

    int? committedSaleId;
    try {
      final items = _cart.map(_saleItemFor).toList();
      final openShift = await DatabaseHelper.instance.getAnyOpenShift();
      final Money saleTotal = _total;

      final saleId = await DatabaseHelper.instance.recordSale(
        staffName: state.currentStaffName ?? 'Unknown',
        items: items,
        paymentMethod: paymentMethod,
        paymentReference: paymentReference,
        amountTendered: amountTendered,
        staffId: staffId,
        etimsPending: etimsEnabled,
        customerId: customerId,
        customerDraft: customerDraft,
        creditDueDate: creditDueDate,
        creditApprovedBy: creditApprovedBy,
        discountApprovedBy: _discountApprovedBy,
        orderDiscountReasonId: _orderDiscountReasonId,
        tenders: tenders,
        shiftId: openShift?.id,
        requireUnitCost: requireUnitCost,
      );
      committedSaleId = saleId;
      if (mounted) {
        _announceStatus(AppLocalizations.of(context).sellCompleteTitle);
        setState(() {
          _cart.clear();
          _heldCustomerId = null;
          _rebuildReservations();
        });
        _loadProducts();
      }

      if (paymentMethod == 'mpesa_till' &&
          paymentReference != null &&
          paymentReference.isNotEmpty) {
        try {
          await BackendService.claimIncomingMpesa(
            remoteId: paymentReference,
            saleUuid: 'local-sale-$saleId',
          );
          final cached = await DatabaseHelper.instance
              .getIncomingPayments(status: 'unclaimed', limit: 200);
          final match = cached.where((p) => p.remoteId == paymentReference);
          if (match.isNotEmpty) {
            final payment = match.first;
            await DatabaseHelper.instance.upsertIncomingPayment(IncomingPayment(
              remoteId: payment.remoteId,
              transactionId: payment.transactionId,
              amount: payment.amount,
              payerMasked: payment.payerMasked,
              receivedAt: payment.receivedAt,
              status: 'claimed',
              claimedAt: DateTime.now(),
              claimedBy: state.currentStaffName,
            ));
          }
        } catch (error, stackTrace) {
          // The sale is already committed. Persist the ownership work instead
          // of silently losing it: offline transport failures retry, while a
          // server 409 is a genuine cross-till dispute.
          final disputed =
              error is DioException && error.response?.statusCode == 409;
          try {
            await DatabaseHelper.instance.recordIncomingPaymentClaim(
              remoteId: paymentReference,
              saleId: saleId,
              saleUuid: 'local-sale-$saleId',
              status: disputed ? 'disputed' : 'pending',
              reason: disputed
                  ? 'This payment was claimed by another till.'
                  : 'Claim is waiting for a connection.',
            );
            if (disputed) {
              await DatabaseHelper.instance.markIncomingPaymentClaimDisputed(
                paymentReference,
                'This payment was claimed by another till.',
              );
            }
          } catch (queueError, queueStackTrace) {
            debugPrint(
              'Sale $saleId was recorded, but its incoming-payment claim '
              'could not be queued: $queueError\n$queueStackTrace',
            );
          }
          debugPrint(
            'Incoming-payment claim for sale $saleId needs follow-up: '
            '$error\n$stackTrace',
          );
        }
      }
      // Every sale is attributed. The ledger records THAT money changed hands;
      // the log records WHO rang it, which is the question a variance review
      // asks and the sales table answers only by a display name.
      try {
        await recordActionAudit(
          state,
          action: AuditAction.saleRecorded,
          entity: AuditEntity.sale,
          entityId: 'id-$saleId',
          detail: '${items.length} line(s), $paymentMethod',
        );
      } catch (error, stackTrace) {
        debugPrint(
          'Sale $saleId was recorded, but its audit entry failed: '
          '$error\n$stackTrace',
        );
      }

      try {
        final drawerEnabled = await DatabaseHelper.instance
                .getSetting(DatabaseHelper.settingCashDrawerEnabled) ==
            '1';
        final drawerOnCashSale = await DatabaseHelper.instance
                .getSetting(DatabaseHelper.settingCashDrawerOnCashSale) ==
            '1';
        if (paymentMethod == 'cash' && drawerEnabled && drawerOnCashSale) {
          final db = DatabaseHelper.instance;
          final opened = await CashDrawerService().open(
            pin: int.tryParse(
                    await db.getSetting(DatabaseHelper.settingCashDrawerPin) ??
                        '') ??
                0,
            onMs: int.tryParse(
                    await db.getSetting(DatabaseHelper.settingCashDrawerOnMs) ??
                        '') ??
                50,
            offMs: int.tryParse(await db
                        .getSetting(DatabaseHelper.settingCashDrawerOffMs) ??
                    '') ??
                500,
          );
          await db.recordDrawerEvent(
            uuid: generateUuid(),
            shiftId: openShift?.id,
            eventType: 'sale',
            saleId: saleId,
            staffId: staffId,
            staffName: state.currentStaffName ?? 'Unknown',
            success: opened,
          );
        }
      } catch (error, stackTrace) {
        debugPrint(
          'Sale $saleId was recorded, but cash-drawer follow-up failed: '
          '$error\n$stackTrace',
        );
      }

      // The variant counts moved with the sale itself, inside its transaction.
      // Nothing is deducted here: a second, later deduction was the window in
      // which a crash sold a bottle and kept the count.

      if (mounted) {
        final Money change = amountTendered - saleTotal;
        if (!mounted) return;
        // CASH gets the full screen. Everything else gets a popup.
        //
        // The reason is the CHANGE. A cash sale has change to hand over, and
        // a person counting money out of a drawer needs the amount and the
        // change on screen while they count. A card, a bank transfer and a
        // manual mobile-money entry have no change — the money left in one
        // piece — so there is nothing to hold the cashier on a screen, and
        // a screen there is a screen between the cashier and the next
        // customer.
        if (paymentMethod == 'cash') {
          await _showSaleComplete(
            saleId: saleId,
            method: AppLocalizations.of(context).sellCompletePaidCash,
            total: saleTotal,
            paid: amountTendered,
            change: change,
          );
        } else {
          await _showSaleComplete(
            saleId: saleId,
            method: _paymentLabel(paymentMethod),
            total: saleTotal,
            paid: saleTotal,
            change: Money.zero,
          );
        }
      }
      // The sale is committed. Everything below is best-effort and must not be
      // able to fail the checkout it is reporting on — a till that has taken the
      // money has done its job whether or not paper or a KRA receipt follows.
      unawaited(_afterSale(saleId, etimsEnabled: etimsEnabled));
    } catch (error, stackTrace) {
      if (committedSaleId != null) {
        debugPrint(
          'Sale $committedSaleId was recorded, but its confirmation failed: '
          '$error\n$stackTrace',
        );
      } else {
        debugPrint('Sale could not be recorded: $error\n$stackTrace');
      }
      if (mounted && committedSaleId == null) {
        final message = ErrorUtils.saleFailureMessage(
          AppLocalizations.of(context),
          error,
        );
        _announceStatus(message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } finally {
      if (mounted) setState(() => _processingPayment = false);
    }
  }

  /// The moment the sale is done: the amount, the change, and one button.
  ///
  /// A SHEET rather than a route: it is the end of a transaction, not a
  /// place. The cashier taps "Next sale" and is back on the till with an
  /// empty cart in one tap — a route would put a back button between the
  /// cashier and the next customer.
  ///
  /// Dismissable by tapping outside it and by dragging it down, so a sheet
  /// that somehow cannot be dismissed can never hold the till hostage.
  Future<void> _showSaleComplete({
    required int saleId,
    required String method,
    required Money total,
    required Money paid,
    required Money change,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      // The sheet covers most of the screen: the amount is the answer to the
      // question the cashier came here for, and it is read at arm's length
      // while they count the change out.
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (BuildContext sheetContext) => SafeArea(
        child: SuccessView(
          title: l10n.sellCompleteTitle,
          // The method: the one fact that changes what the cashier says out
          // loud, and the one the reports ask for.
          message: method,
          amountLabel: formatMoney(total),
          // Paid, and what to hand back. Both are said even when the change
          // is nothing — "Change 0" is the answer to "do I owe them?" and
          // silence on that line makes a cashier count the notes again.
          facts: <SuccessFact>[
            SuccessFact(
              label: l10n.sellCompleteFactPaid,
              value: formatMoney(paid),
            ),
            SuccessFact(
              label: l10n.sellCompleteFactChange,
              value: formatMoney(change.isNegative ? Money.zero : change),
            ),
          ],
          onNext: () => Navigator.pop(sheetContext),
          nextLabel: l10n.sellCompleteNext,
          secondaryAction: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: () => _shareSale(saleId),
                icon: const Icon(Icons.share_outlined),
                label: Text(AppLocalizations.of(context).shareReceipt),
              ),
              OutlinedButton.icon(
                onPressed: () => _shareSalePdf(saleId),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(AppLocalizations.of(context).sharePdf),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final config = await PrinterConfig.load();
                  await _printReceipt(saleId, config);
                },
                icon: const Icon(Icons.print_outlined),
                label: Text(AppLocalizations.of(context).printReceipt),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareSale(int saleId) async {
    final sale = await DatabaseHelper.instance.getSaleById(saleId);
    if (sale == null || !mounted) return;
    try {
      await ReceiptActionsService.instance.shareSaleText(context, sale: sale);
    } on Object catch (_) {
      // The committed sale remains safe when the share sheet or network fails.
    }
  }

  Future<void> _shareSalePdf(int saleId) async {
    final sale = await DatabaseHelper.instance.getSaleById(saleId);
    if (sale == null || !mounted) return;
    try {
      await ReceiptActionsService.instance.shareSalePdf(context, sale: sale);
    } on Object catch (_) {
      // The sale is already committed; an export failure must not change it.
    }
  }

  /// Prints the receipt and reconciles the tax invoice for a committed sale.
  ///
  /// The single post-sale path. Both checkout routes and the reprint action in
  /// Reports reach the same receipt through the same builder, from the stored
  /// sale, so a reprint cannot drift from the original — and neither can a print
  /// failure touch the sale, which is already committed by the time this runs.
  Future<void> _afterSale(int saleId, {required bool etimsEnabled}) async {
    BackendService.syncSalesToBackendInBackground();
    telemetry.recordSaleRecorded();
    if (etimsEnabled) {
      // Issue this sale's receipt before printing, so the customer's paper
      // carries KRA's number. A failure leaves the sale queued and prints an
      // "eTIMS pending" line rather than holding the customer at the counter.
      final issued = await EtimsService().flushFor(saleId);
      if (!mounted) return;
      _pendingEtimsReceipt = issued;
    }
    final config = await PrinterConfig.load();
    if (!config.printAfterSale) {
      _pendingEtimsReceipt = null;
      return;
    }
    await _printReceipt(saleId, config,
        etimsPending: etimsEnabled && _pendingEtimsReceipt == null);
    if (!mounted) return;
    _pendingEtimsReceipt = null;
  }

  Future<PrintResult> _printReceipt(int saleId, PrinterConfig config,
      {bool etimsPending = false}) async {
    final state = context.read<AppState>();
    final receiptLanguage = Localizations.localeOf(context).languageCode == 'sw'
        ? ReceiptLanguage.swahili
        : ReceiptLanguage.english;
    final saleRow = await DatabaseHelper.instance.getSaleRowById(saleId);
    final vatRate = saleRow == null
        ? await DatabaseHelper.instance.getVatRatePercent()
        : await DatabaseHelper.instance.vatRateForSale(saleRow);
    final prefs = await SharedPreferences.getInstance();
    final pricesIncludeVat = prefs.getBool('prices_include_vat') ?? true;
    final result = await ReceiptPrinter().printSale(
      saleId: saleId,
      shopName: state.owner?.shopName ?? 'Duka POS',
      staffRole: state.isOwnerSession ? 'Owner' : state.currentRole,
      config: config,
      vatRatePercent: vatRate,
      pricesIncludeVat: pricesIncludeVat,
      etimsReceiptNumber: _pendingEtimsReceipt?.receiptNumber,
      etimsVerificationPayload: _pendingEtimsReceipt?.verificationUrl,
      etimsPending: etimsPending,
      receiptLanguage: receiptLanguage,
    );
    if (!mounted) return result;
    if (result.outcome == PrintOutcome.printed ||
        result.outcome == PrintOutcome.disabled) {
      return result;
    }
    _announceStatus('Sale recorded but the receipt did not print.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(AppLocalizations.of(context).sellReceiptDidNotPrint),
      // No retry action when the operator has to change something first:
      // offering "Retry" against a refused Bluetooth permission just fails
      // again and teaches the owner that the button does not work.
      action: result.needsUserAction
          ? null
          : SnackBarAction(
              label: AppLocalizations.of(context).actionRetry,
              onPressed: () => unawaited(_printReceipt(saleId, config)),
            ),
    ));
    return result;
  }

  Future<void> _recordUnverifiedMpesa({
    required String phoneNumber,
    required bool requireUnitCost,
  }) async {
    final state = context.read<AppState>();
    final items = _cart.map(_saleItemFor).toList();
    final openShift = await DatabaseHelper.instance.getAnyOpenShift();

    try {
      final saleId = await DatabaseHelper.instance.recordSale(
        staffName: state.currentStaffName ?? 'Unknown',
        items: items,
        paymentMethod: 'mpesa',
        paymentReference:
            phoneNumber.trim().isEmpty ? null : 'offline-${phoneNumber.trim()}',
        amountTendered: _total,
        paymentVerified: false,
        staffId: state.currentStaffId,
        shiftId: openShift?.id,
        requireUnitCost: requireUnitCost,
      );
      // An unconfirmed sale is the one most likely to be disputed later, so
      // its attribution matters more, not less.
      await recordActionAudit(
        state,
        action: AuditAction.saleRecorded,
        entity: AuditEntity.sale,
        entityId: 'id-$saleId',
        detail: '${items.length} line(s), M-Pesa, unconfirmed',
      );
      if (!mounted) return;
      _announceStatus('M-Pesa sale recorded. Payment not yet confirmed.');
      setState(() {
        _cart.clear();
        _heldCustomerId = null;
      });
      _loadProducts();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
          'No connection, so no M-Pesa prompt was sent. The sale is recorded and '
          'will show as unconfirmed until you reconcile it.',
        ),
      ));
      unawaited(_afterSale(saleId,
          etimsEnabled: await EtimsService().isEnabledForSales()));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              AppLocalizations.of(context).sellSaleNotRecordedNothingCharged),
        ),
      );
    }
  }

  Future<void> _checkoutMpesa() async {
    if (_cart.isEmpty || _processingPayment) return;
    // Read the session before the first await. Everything below is a network
    // round-trip, and `context` must not be touched once the screen could have
    // been popped.
    final state = context.read<AppState>();
    if (!_validateItemCosts(state)) return;
    final requireUnitCost = state.shopProfile.requiresItemCostForSale;
    final configuredChannelType = (await DatabaseHelper.instance.getSetting(
      DatabaseHelper.settingMpesaChannelType,
    ))
        ?.trim()
        .toLowerCase();
    final canUseDynamicQr = configuredChannelType != 'bank';

    final phoneController = TextEditingController();
    final customerNameController = TextEditingController();
    if (!context.mounted) {
      phoneController.dispose();
      customerNameController.dispose();
      return;
    }
    final dialogContext = context;
    final qrScanWithAppLabel =
        AppLocalizations.of(dialogContext).sellScanWithMpesaApp;

    final result = await showDialog<Map<String, String>>(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(dialogContext).sellMpesaPaymentTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(dialogContext)
                  .sellSaleTotalLabel(formatMoney(_total)),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: phoneController,
              decoration: InputDecoration(
                labelText:
                    AppLocalizations.of(dialogContext).sellPhoneNumberLabel,
                hintText:
                    AppLocalizations.of(dialogContext).sellPhoneNumberHint,
              ),
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: customerNameController,
              decoration: InputDecoration(
                labelText: AppLocalizations.of(dialogContext)
                    .sellCustomerNameOptionalLabel,
              ),
              autofillHints: const [AutofillHints.name],
            ),
          ],
        ),
        actions: [
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: Text(AppLocalizations.of(dialogContext).actionCancel),
                onPressed: () => Navigator.pop(ctx),
              ),
              if (canUseDynamicQr)
                ActionChip(
                  avatar: const Icon(Icons.qr_code_2, size: 18),
                  label:
                      Text(AppLocalizations.of(dialogContext).sellShowQrAction),
                  onPressed: () => Navigator.pop(ctx, {
                    'mode': 'qr',
                    'customer': customerNameController.text.trim(),
                  }),
                ),
              ActionChip(
                avatar: const Icon(Icons.phone_android, size: 18),
                label: Text(AppLocalizations.of(dialogContext).sellPayAction),
                onPressed: () {
                  final phone = phoneController.text.trim();
                  if (phone.length < 10) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                          content: Text(AppLocalizations.of(dialogContext)
                              .sellEnterValidPhone)),
                    );
                    return;
                  }
                  Navigator.pop(ctx, {
                    'mode': 'stk',
                    'phone': phone,
                    'customer': customerNameController.text.trim(),
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
    phoneController.dispose();
    customerNameController.dispose();

    if (result == null) return;
    if (!mounted) return;

    setState(() => _processingPayment = true);

    try {
      // Offline first, and deliberately before any remote check.
      //
      // A till in a Kenyan shop loses signal constantly, and an M-Pesa sale is
      // a sale regardless: the customer has handed over money in the shop. An
      // STK push needs a network, so with none the only honest outcome is to
      // record the sale and mark the payment unverified — never to refuse it,
      // and never to pretend the push succeeded.
      final linked = await BackendService.isBackendLinked;
      if (!linked) {
        await _recordUnverifiedMpesa(
          phoneNumber: result['phone'] ?? '',
          requireUnitCost: requireUnitCost,
        );
        return;
      }

      final remoteProductIds = <int, String>{};
      if (_cart.any((c) => c.product.remoteId == null)) {
        // M-Pesa's backend route requires tenant-scoped opaque product IDs.
        // Await catalogue sync and reload the rows: posting the stale cart
        // objects here would send null product IDs and fail after the customer
        // has already started an STK payment.
        await BackendService.syncProductsToBackend();
      }
      for (final cartItem in _cart) {
        final productId = cartItem.product.id;
        final product = productId == null
            ? null
            : await DatabaseHelper.instance.getProductById(productId);
        final remoteId = product?.remoteId ?? cartItem.product.remoteId;
        if (productId != null && remoteId != null && remoteId.isNotEmpty) {
          remoteProductIds[productId] = remoteId;
        }
      }
      if (_cart.any((c) =>
          c.product.id == null || remoteProductIds[c.product.id] == null)) {
        throw StateError(
            'Some products are not linked to the backend yet. Sync the catalogue and try again.');
      }

      await BackendService.syncStaffToBackend();
      final staff = await DatabaseHelper.instance.getStaff();
      final matchingStaff =
          staff.where((s) => s.name == state.currentStaffName).toList();
      final cashierProfile = matchingStaff.isEmpty ? null : matchingStaff.first;
      if (!state.isOwnerSession && cashierProfile?.remoteId == null) {
        throw StateError(
            'Cashier profile is not linked yet. Sync staff and try again.');
      }

      // A previous push for this basket may still be awaiting confirmation.
      // Never issue a second STK push for an outstanding reference: that is the
      // double-charge path. Sweep rows the provider will never confirm, then
      // let the operator reconcile anything still outstanding.
      await DatabaseHelper.instance.deleteStalePendingPayments();
      final outstanding =
          await DatabaseHelper.instance.getBlockingPendingPayments();
      if (outstanding.isNotEmpty) {
        if (!mounted) return;
        await _reconcileOutstandingPayment(outstanding.first);
        return;
      }

      final paymentItems = _cart
          .map((c) => {
                'product_id': remoteProductIds[c.product.id],
                // The provider bills for a name, and a variant's name is the
                // one the customer asked for.
                'product_name': c.foldedName,
                'qty': c.qty,
                'portion': c.portion,
              })
          .toList();
      final useQr = result['mode'] == 'qr';
      final String reference;
      String? qrCode;
      final operationId = 'DUKA-${generateUuid()}';
      if (useQr) {
        final session = await BackendService.initiateQrPayment(
          items: paymentItems,
          staffName: state.currentStaffName ?? 'Unknown',
          staffProfileId:
              state.isOwnerSession ? null : cashierProfile!.remoteId,
          customerName: result['customer'],
          operationId: operationId,
        );
        reference = session.reference;
        qrCode = session.qrCode;
      } else {
        reference = await BackendService.initiatePayment(
          items: paymentItems,
          phoneNumber: result['phone']!,
          staffName: state.currentStaffName ?? 'Unknown',
          staffProfileId:
              state.isOwnerSession ? null : cashierProfile!.remoteId,
          customerName: result['customer'],
          operationId: operationId,
        );
      }

      // Durable record written BEFORE polling. If the poll times out the cart
      // survives, and this row prevents the same basket being pushed again.
      final cartJson = jsonEncode(_cart
          .map((c) => {
                'productId': c.product.id,
                // Already the folded variant name, so a sale booked days later
                // from this snapshot prints and reports the same line the
                // customer was charged for.
                'productName': c.foldedName,
                'variantId': c.variant?.id,
                'variantName': c.variant?.name ?? '',
                'qty': c.qty,
                // Minor units, not the Money object. jsonEncode throws on
                // anything it cannot encode, so writing `c.unitPrice` here
                // failed outright — and it failed *after* the payment had been
                // initiated, which is the worst possible moment to lose the
                // record of a sale whose money already moved.
                'unitPrice': c.unitPrice.minorUnits,
                'unitCost': c.unitCost.minorUnits,
                'discountMinor': c.discountMinor,
                'discountReasonId': c.discountReasonId,
                'portion': c.portion,
                'portionMl': c.portionMl,
              })
          .toList());
      await DatabaseHelper.instance.recordPendingPayment(
        reference: reference,
        amount: _total,
        cartJson: cartJson,
        phoneNumber: result['phone'],
        staffName: state.currentStaffName,
        staffId: state.isOwnerSession ? null : cashierProfile?.id,
        intendedTotal: _total,
      );

      // Show the payment waiting surface. QR uses the same durable polling and
      // sale-finalization path as STK, but puts the image in a rounded, quiet
      // card so the customer can scan without losing the reference.
      //
      // `showDialog` pushes onto the ROOT navigator, so popping it with the
      // screen's own context closed the SELL SCREEN and left the spinner
      // hanging over the next route. The dialog also refuses the back button,
      // so the only way out of it is the one that pops it — which makes the
      // root navigator's top route unambiguously this dialog.
      if (mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext dialogContext) => PopScope(
            canPop: false,
            child: AlertDialog(
              title:
                  Text(AppLocalizations.of(context).sellProcessingMpesaTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  if (qrCode != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.memory(
                        base64Decode(qrCode),
                        width: 240,
                        height: 240,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          size: 48,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(qrScanWithAppLabel),
                  ] else
                    Text(
                      AppLocalizations.of(context)
                          .sellCheckPhoneForStk('${result['phone']}'),
                    ),
                  const SizedBox(height: 8),
                  Text(AppLocalizations.of(context)
                      .sellReferenceValue(reference)),
                ],
              ),
            ),
          ),
        );
      }

      // Poll for status
      final outcome = await BackendService.pollPaymentStatus(reference);

      if (mounted) {
        Navigator.of(context, rootNavigator: true)
            .pop(); // Close waiting dialog

        if (outcome == PaymentOutcome.success) {
          final state = context.read<AppState>();
          // Resolved once, before the sale is written, so the queue decision and the
          // post-sale flush cannot disagree about whether this sale owes KRA a
          // receipt.
          final etimsEnabled = await EtimsService().isEnabledForSales();
          final localItems = _cart.map(_saleItemFor).toList();
          final openShift = await DatabaseHelper.instance.getAnyOpenShift();
          try {
            final saleId = await DatabaseHelper.instance.recordSale(
              staffName: state.currentStaffName ?? 'Unknown',
              items: localItems,
              // The backend already confirmed payment and authoritative stock.
              // Keep the local ledger in sync even if its cached stock drifted.
              enforceStock: false,
              paymentMethod: 'mpesa',
              paymentReference: reference,
              staffId: state.isOwnerSession ? null : cashierProfile?.id,
              etimsPending: etimsEnabled,
              discountApprovedBy: _discountApprovedBy,
              orderDiscountReasonId: _orderDiscountReasonId,
              shiftId: openShift?.id,
              requireUnitCost: requireUnitCost,
            );
            await recordActionAudit(
              state,
              action: AuditAction.saleRecorded,
              entity: AuditEntity.sale,
              entityId: 'id-$saleId',
              detail: '${localItems.length} line(s), M-Pesa, confirmed',
            );
            await DatabaseHelper.instance.resolvePendingPayment(reference);
            // Same post-sale path as the cash route. Forgetting it here is the
            // easiest mistake in this file to make: the M-Pesa branch has its
            // own confirmation SnackBar and its own error handling, so it reads
            // like a complete flow on its own.
            unawaited(_afterSale(saleId, etimsEnabled: etimsEnabled));
          } catch (_) {
            // Never imply the payment failed: the customer has already paid.
            // Clear the cart to prevent a second charge and surface the
            // ledger repair requirement clearly to the operator.
            _announceStatus(
                'M-Pesa payment succeeded, but the local sale record needs attention.');
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                  content: Text(AppLocalizations.of(context)
                      .paymentSucceededLocalRecordingFailedContactSupportBeforeReconcilingReports)),
            );
            setState(() {
              _cart.clear();
              _heldCustomerId = null;
              _rebuildReservations();
            });
            _loadProducts();
            return;
          }
          _announceStatus('M-Pesa payment successful. Sale recorded.');
          if (!mounted) return;
          // Same rule as the cash route: the total is read BEFORE the cart
          // goes, or the popup reports a sale of nothing.
          final Money mpesaTotal = _total;
          setState(() {
            _cart.clear();
            _heldCustomerId = null;
            _rebuildReservations();
          });
          _loadProducts();
          if (!mounted) return;
          // A POPUP, not the sale-complete screen.
          //
          // The screen is for a cash sale, where there is change to count
          // out. An M-Pesa payment has no change and no cash to hand over —
          // the customer has already paid — so there is nothing to hold the
          // cashier on a screen while the next customer waits.
          //
          // (amount, method) — gen-l10n sorts the placeholders alphabetically.
          showAppSnackBar(
            context,
            message: AppLocalizations.of(context).sellCompletePaidOther(
              formatMoney(mpesaTotal),
              AppLocalizations.of(context).sellCompletePaidMpesa,
            ),
          );
        } else {
          // Only a definitive decline means the push can safely be retried, so
          // only then does the guard row go. On a timeout the outcome is still
          // unknown: the customer may already have paid, so the row must
          // survive or the same basket can be charged twice.
          if (outcome == PaymentOutcome.failed) {
            await DatabaseHelper.instance.resolvePendingPayment(reference);
          }
          if (!mounted) return;
          final message = switch (outcome) {
            PaymentOutcome.failed => 'M-Pesa payment failed.',
            PaymentOutcome.reviewRequired =>
              'M-Pesa payment requires reconciliation. Do not charge again.',
            PaymentOutcome.sessionExpired =>
              'Your session expired while checking the M-Pesa payment. Sign in again; do not charge again.',
            PaymentOutcome.accessDenied =>
              'You are not authorized to check this M-Pesa payment. Ask an administrator; do not charge again.',
            PaymentOutcome.statusUnavailable =>
              'M-Pesa payment status is unavailable. Try again later; do not charge again.',
            _ => 'M-Pesa payment timed out. Do not charge again.',
          };
          _announceStatus(message);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(outcome == PaymentOutcome.failed
                    ? 'Payment failed - customer cancelled or insufficient funds'
                    : '$message Reference $reference is saved and will be reconciled before another payment.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _announceStatus(
            'M-Pesa payment could not be started. Check your connection and try again.');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(AppLocalizations.of(context)
                  .paymentCouldNotBeStartedCheckYourConnectionAndTryAgain)),
        );
      }
    } finally {
      if (mounted) setState(() => _processingPayment = false);
    }
  }

  Future<void> _sellShot() async {
    if (_shots.isEmpty) return;
    final parentIds = _shots.map((c) => c.productId).toSet();
    final parents = _products.where((p) => parentIds.contains(p.id)).toList();
    if (parents.isEmpty) return;

    int? selectedParentId = parents.first.id;
    int? selectedCupId =
        _shots.where((c) => c.productId == selectedParentId).firstOrNull?.id;

    final result = await showDialog<ShotCup>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final cups =
              _shots.where((c) => c.productId == selectedParentId).toList();
          if (selectedCupId == null ||
              !cups.any((c) => c.id == selectedCupId)) {
            selectedCupId = cups.isEmpty ? null : cups.first.id;
          }
          return AlertDialog(
            title: Text(AppLocalizations.of(context).sellShot),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<int>(
                  initialValue: selectedParentId,
                  decoration: const InputDecoration(labelText: 'Drink'),
                  items: <DropdownMenuItem<int>>[
                    for (final p in parents)
                      DropdownMenuItem<int>(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (v) => setState(() => selectedParentId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: selectedCupId,
                  decoration: const InputDecoration(labelText: 'Shot glass'),
                  items: <DropdownMenuItem<int>>[
                    for (final c in cups)
                      DropdownMenuItem<int>(
                        value: c.id,
                        child: Text('${c.label} - ${formatMoney(c.price)}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => selectedCupId = v),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppLocalizations.of(context).cancel),
              ),
              FilledButton(
                onPressed: () {
                  final cup = cups.firstWhere(
                    (c) => c.id == selectedCupId,
                    orElse: () => cups.first,
                  );
                  Navigator.pop(ctx, cup);
                },
                child: Text(AppLocalizations.of(context).add),
              ),
            ],
          );
        },
      ),
    );

    if (result == null || !mounted) return;
    final parent = parents.firstWhere(
      (p) => p.id == result.productId,
      orElse: () => parents.first,
    );
    await _addToCartDirect(parent, SalePortion.measured, shotCup: result);
  }

  @override
  Widget build(BuildContext context) {
    // Published for the sign-out sheet, which warns about a part-built cart
    // before ending the session. Safe to assign here: `CartLineCount` is a plain
    // holder with no listeners, so this cannot notify anything mid-build, and
    // reading it in the sheet's own `build` would be equally current.
    context.read<CartLineCount>().set(_cart.length);

    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppSpacing spacing = AppSpacing.of(context);

    final query = _searchQuery.trim().toLowerCase();
    final categories = <String>{
      for (final Product p in _products)
        if (p.category.isNotEmpty) p.category,
    };
    final filteredProducts = _products
        .where((p) =>
            (_selectedCategory == null || p.category == _selectedCategory) &&
            (query.isEmpty ||
                p.name.toLowerCase().contains(query) ||
                p.category.toLowerCase().contains(query)))
        .toList();

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // `autofocus: true` is not a nicety, it is what makes the scanner work.
        //
        // Flutter dispatches a key event ONLY to `primaryFocus` and its
        // ancestors, and drops it entirely when nothing has focus
        // (`focus_manager.dart`: "if (FocusManager.instance.primaryFocus ==
        // null) ... return false"). So a listener that is never focused sees
        // nothing at all in the idle state — which is exactly the state a till
        // is in 99% of the time. This node was created, disposed, and never
        // armed, and the hardware scanner typed into the void.
        //
        // The node remains `skipTraversal`, so it takes focus on mount without
        // joining Tab order. When the cashier taps search, focus moves to the
        // TextField — which is a descendant, so this listener still runs and
        // `_searchHasFocus` disarms it. The two states are both correct.
        return KeyboardListener(
          focusNode: _wedgeFocus,
          autofocus: true,
          onKeyEvent: _onKeyEvent,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // The screen's own name, on the canvas.
                //
                // It used to be a brand strip — a logo and the wordmark, and
                // no name for the screen. The shell's bar carries the mark
                // now, and the till needs its rows: this line is the one
                // thing above the catalogue that says what the screen is.
                Padding(
                  // The page's gutter, from the shared helper, so the till's
                  // chrome lines up with the dashboard's.
                  padding: EdgeInsetsDirectional.only(
                    start: PageGutter.of(context).left,
                    end: PageGutter.of(context).right,
                    top: spacing.sm,
                    bottom: spacing.sm,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.navSell,
                      style: AppTypography.of(context).titleLarge,
                    ),
                  ),
                ),
                // The two panes.
                //
                // Inside an `Expanded`, and that word is the whole fix: a
                // Column hands its non-flexible children an UNBOUNDED height,
                // and the pane layout divides a height. Given an unbounded one
                // it divided infinity, the grid's scroll extent became
                // infinite, and the sliver's index arithmetic threw "Infinity
                // or NaN to Int" the moment the till opened on a phone.
                if (context.read<AppState>().shopProfile == ShopProfile.open ||
                    context.read<AppState>().shopProfile == ShopProfile.duka ||
                    context.read<AppState>().shopProfile == ShopProfile.fashion)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: PageGutter.of(context).left,
                      end: PageGutter.of(context).right,
                      bottom: spacing.sm,
                    ),
                    child: FilledButton.icon(
                      onPressed: () => showQuickSaleDialog(
                        context: context,
                        profile: context.read<AppState>().shopProfile,
                      ),
                      icon: const Icon(Icons.point_of_sale_outlined),
                      label:
                          Text(AppLocalizations.of(context).recordSaleAmount),
                    ),
                  ),
                if (context.read<AppState>().shopProfile ==
                        ShopProfile.drinks &&
                    _shots.isNotEmpty)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: PageGutter.of(context).left,
                      end: PageGutter.of(context).right,
                      bottom: spacing.sm,
                    ),
                    child: FilledButton.icon(
                      onPressed: _sellShot,
                      icon: const Icon(Icons.local_drink_outlined),
                      label: Text(AppLocalizations.of(context).sellShot),
                    ),
                  ),
                // Category chips: "All drinks" plus each distinct product
                // category, horizontally scrollable. Tapping one filters the
                // catalogue; tapping "All drinks" shows everything again.
                if (categories.length > 1 || _selectedCategory != null)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: PageGutter.of(context).left,
                      end: PageGutter.of(context).right,
                      bottom: spacing.sm,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ChoiceChip(
                            label: Text(l10n.sellCategoryAll),
                            selected: _selectedCategory == null,
                            onSelected: (bool selected) =>
                                setState(() => _selectedCategory = null),
                          ),
                          for (final String category
                              in categories.toList(growable: false)..sort())
                            ChoiceChip(
                              label: Text(category),
                              selected: _selectedCategory == category,
                              onSelected: (bool selected) =>
                                  setState(() => _selectedCategory = category),
                            ),
                        ],
                      ),
                    ),
                  ),
                // Recently sold products: quick re-sell of what just went out.
                if (_recentlySold.isNotEmpty)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: PageGutter.of(context).left,
                      end: PageGutter.of(context).right,
                      bottom: spacing.sm,
                    ),
                    child: _ProductDiscoveryRow(
                      title: l10n.sellRecentlySold,
                      items: _recentlySold
                          .map((p) => _tileDataFor(p))
                          .toList(growable: false),
                      onProduct: _addToCart,
                    ),
                  ),
                // Frequently sold products: the shop's movers, one tap away.
                if (_frequentlySold.isNotEmpty)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: PageGutter.of(context).left,
                      end: PageGutter.of(context).right,
                      bottom: spacing.sm,
                    ),
                    child: _ProductDiscoveryRow(
                      title: l10n.sellFrequentlySold,
                      items: _frequentlySold,
                      onProduct: _addToCart,
                    ),
                  ),
                Expanded(
                  child: Stack(
                    children: <Widget>[
                      SellCataloguePane(
                        controller: _searchController,
                        focusNode: _searchFocus,
                        query: _searchQuery,
                        onQueryChanged: (String value) =>
                            setState(() => _searchQuery = value),
                        onClearQuery: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        onScan: _scanWithCamera,
                        scanning: _scanInFlight,
                        loading: _loading,
                        items: <ProductTileData>[
                          for (final Product p in filteredProducts)
                            _tileDataFor(p),
                        ],
                        onProduct: _addToCart,
                        error: _catalogueError,
                        onRetry: _loadProducts,
                      ),
                      if (_cartOpen)
                        Positioned.fill(
                          child: Material(
                            color: Theme.of(context).colorScheme.surface,
                            child: Column(
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    IconButton(
                                      icon: const Icon(Icons.close),
                                      onPressed: () =>
                                          setState(() => _cartOpen = false),
                                    ),
                                    Expanded(
                                      child: Text(
                                        l10n.sellCartItemCount(_cart.length),
                                        style: AppTypography.of(context)
                                            .titleMedium,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          setState(() => _cartOpen = false),
                                      child: Text(AppLocalizations.of(context)
                                          .addMoreProducts),
                                    ),
                                  ],
                                ),
                                const Divider(height: 1),
                                Expanded(
                                  child: SellCartPane(
                                    lines: _cartLines(l10n),
                                    itemCountLabel:
                                        l10n.sellCartItemCount(_cart.length),
                                    totalLabel: formatMoney(_total),
                                    emptyHint: l10n.sellCartEmptyHint,
                                    offlineLabel: l10n.sellOfflinePaymentAction,
                                    mpesaLabel: l10n.settingsMpesaMethod,
                                    onOffline: _checkoutOffline,
                                    onMpesa: _checkoutMpesa,
                                    onHold: _holdCart,
                                    onHeld: _showHeldCarts,
                                    onDiscount: _applyOrderDiscount,
                                    processing: _processingPayment,
                                    statusMessage: _statusMessage,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: Badge(
                          label: Text('${_cart.length}'),
                          child: FloatingActionButton(
                            onPressed: () => setState(() => _cartOpen = true),
                            child: const Icon(Icons.shopping_cart),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The cart, as the pane draws it.
  ///
  /// Built here rather than passed in, because the pane is a view and the
  /// cart is the screen's business.
  List<SellCartLine> _cartLines(AppLocalizations l10n) {
    return <SellCartLine>[
      for (int i = 0; i < _cart.length; i++)
        SellCartLine(
          title: _cart[i].cartTitle,
          subtitle: _cart[i].cartSubtitle,
          quantity: _quantityText(_cart[i].qty),
          decreaseLabel: l10n.sellDecreaseItem(_cart[i].label),
          increaseLabel: l10n.sellIncreaseItem(_cart[i].label),
          removeLabel: l10n.sellRemoveItem(_cart[i].label),
          onDecrease: () => _updateQty(i, -1),
          onIncrease: () => _updateQty(i, 1),
          onRemove: () => _removeFromCart(i),
          onEdit: () => _editCartLine(i),
          profitLabel: formatMoney(
              Money.fromMinor(_cart[i].total.minorUnits - _costForCartLine(i))),
        ),
    ];
  }

  /// A quantity, as the cashier reads it.
  ///
  /// 2, or 0.5 — never 0.5 written as "1" and never 0.4 written as "0".
  static String _quantityText(double qty) =>
      qty % 1 == 0 ? '${qty.toInt()}' : qty.toStringAsFixed(1);
}

/// A horizontal row of quick-reach product tiles for recently sold and
/// frequently sold products.
class _ProductDiscoveryRow extends StatelessWidget {
  const _ProductDiscoveryRow({
    required this.title,
    required this.items,
    required this.onProduct,
  });

  final String title;
  final List<ProductTileData> items;
  final void Function(Product product) onProduct;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: PageGutter.of(context).left,
            end: PageGutter.of(context).right,
            bottom: spacing.xs,
          ),
          child: Text(
            title,
            style: AppTypography.of(context).titleMedium,
          ),
        ),
        SizedBox(
          height: 140,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsetsDirectional.only(
              start: PageGutter.of(context).left,
              end: PageGutter.of(context).right,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Semantics(
                button: true,
                label:
                    '${item.product.name}, ${formatMoney(item.product.sellPrice)}, ${item.stockLine(l10n)}',
                child: ExcludeSemantics(
                  child: Padding(
                    padding: EdgeInsets.only(right: spacing.sm),
                    child: SizedBox(
                      width: 120,
                      child: SurfaceCard(
                        onTap: () => onProduct(item.product),
                        padding: EdgeInsets.all(spacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                item.product.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.of(context).bodyMedium,
                              ),
                            ),
                            SizedBox(height: spacing.xs),
                            Text(
                              formatMoney(item.product.sellPrice),
                              style: AppTypography.money(
                                context,
                                size: 14,
                                weight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: spacing.xs),
                            Text(
                              item.stockLine(l10n),
                              style: AppTypography.of(context)
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.of(context).onSurfaceMuted,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// One line in the cart.
///
/// Carries an optional [variant] directly rather than through a side table keyed
/// by line index. A `Map<int, ProductVariant>` was the other option and it is
/// the worse one: the index is only meaningful while the list is unchanged, so
/// removing a line, reordering, or reading a line after a rebuild would silently
/// attach the wrong variant's price to the wrong bottle. Holding it on the line

class CartItem {
  final Product product;
  final String portion;

  final ProductVariant? variant;

  final ShotCup? shotCup;
  final ProductPack? pack;

  double qty;
  int discountMinor = 0;
  int? discountReasonId;

  CartItem({
    required this.product,
    required this.portion,
    required this.qty,
    this.variant,
    this.shotCup,
    this.pack,
  });

  bool get isVariant => variant != null;
  bool get isShot => shotCup != null;
  bool get isPack => pack != null;

  double get fraction {
    if (isVariant) return 1;
    final shot = shotCup;
    if (shot != null) {
      // Capped at one container for the same reason `recordSale` caps it: a
      // capacity larger than the bottle is a configuration mistake, and
      // emptying that bottle is the least wrong reading of it.
      // A shot with no size takes nothing that can be measured, so it costs
      // the drink nothing and reserves nothing: the whole price is the
      // profit, because the drink that went into it is not being counted.
      final servingMl = measuredServingMillilitres(
        shot.capacity,
        shot.unit,
        millilitresPerKilogram: product.millilitresPerKilogram,
      );
      if (servingMl == null || servingMl <= 0 || product.bottleMl <= 0) {
        return 0;
      }
      final f = servingMl / product.bottleMl;
      return f > 1 ? 1 : f;
    }
    return product.fractionFor(portion);
  }

  double get stockUnits => qty * fraction;

  double get portionMl {
    final shot = shotCup;
    if (shot != null) {
      return measuredServingMillilitres(
            shot.capacity,
            shot.unit,
            millilitresPerKilogram: product.millilitresPerKilogram,
          ) ??
          0;
    }
    return (variant?.sizeMl)?.toDouble() ?? product.mlFor(portion).toDouble();
  }

  String get label => variant?.label ?? product.name;

  String get foldedName {
    final shot = shotCup;
    if (shot != null) return '${product.name} · ${shot.label}';
    final v = variant;
    if (v != null) return foldedVariantName(product, v);
    if (pack != null) return '${product.name} · ${pack!.name}';
    return product.name;
  }

  String get sizeLabel {
    final ml = portionMl;
    return ml > 0 ? Volume(ml.toDouble()).display : '';
  }

  Money get unitPrice {
    final carton = pack;
    if (carton?.sellPrice != null) {
      return Money.fromMinor(divideMoneyHalfUp(
          carton!.sellPrice!.minorUnits, carton.unitsPerPack.round()));
    }
    final shot = shotCup;
    if (shot != null) return shot.price;
    return variant?.sellPrice ?? product.priceFor(portion);
  }

  Money get unitCost {
    final carton = pack;
    if (carton != null) {
      return Money.fromMinor(divideMoneyHalfUp(
          carton.unitCost.minorUnits, carton.unitsPerPack.round()));
    }
    final shot = shotCup;
    if (shot != null && product.bottleMl > 0) {
      return product.costPrice.times(fraction);
    }
    return variant?.costPrice ?? product.costPrice.times(fraction);
  }

  String get portionLabel => portion[0].toUpperCase() + portion.substring(1);

  String get cartTitle {
    if (isVariant) return '${product.name} · ${variant!.label}';
    if (isPack) return '${product.name} · ${pack!.name}';
    final shot = shotCup;
    if (shot != null) return '${product.name} · ${shot.label}';
    return '${product.name} · $portionLabel';
  }

  String get cartSubtitle {
    final amount = formatMoney(total);
    final price = sizeLabel.isEmpty ? amount : '$sizeLabel · $amount';
    if (discountMinor == 0) return price;
    final original = formatMoney(unitPrice.times(qty));
    return '${sizeLabel.isEmpty ? '' : '$sizeLabel · '}$original → $amount';
  }

  Money get total => unitPrice.times(qty) - Money.fromMinor(discountMinor);
}
