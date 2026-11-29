import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:go_router/go_router.dart';

import '../db/database_helper.dart';
import '../l10n/generated/app_localizations.dart';
import '../routing/routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/controls.dart';
import '../ui/components/status.dart';
import '../ui/components/surface.dart';
import '../ui/layout/page.dart';
import '../utils/crypto_utils.dart';
import '../utils/money.dart';
import '../models/models.dart';
import '../services/app_state.dart';
import '../services/roles.dart';
import '../widgets/backup_reminder_banner.dart';

const double _openCostGroupDetailMaxWidth = 900;

/// One cost group's detail: info, investment, allocations, remaining balance,
/// movement history.
class OpenCostGroupDetailScreen extends StatefulWidget {
  const OpenCostGroupDetailScreen({
    super.key,
    required this.poolId,
    this.loadPools,
    this.loadProducts,
    this.loadEntries,
  });

  final int poolId;
  final Future<List<Map<String, dynamic>>> Function()? loadPools;
  final Future<List<Product>> Function()? loadProducts;
  final Future<List<Map<String, dynamic>>> Function(int poolId)? loadEntries;

  @override
  State<OpenCostGroupDetailScreen> createState() =>
      _OpenCostGroupDetailScreenState();
}

class _OpenCostGroupDetailScreenState extends State<OpenCostGroupDetailScreen> {
  Map<String, dynamic>? _pool;
  List<Map<String, dynamic>> _entries = const [];
  List<Product> _products = const [];
  bool _loading = true;
  bool _loadError = false;
  bool _adjusting = false;

  DatabaseHelper get _db => DatabaseHelper.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete cost group?'),
        content:
            const Text('Linked items will be detached and remain as products.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _db.deleteCostPool(widget.poolId);
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete: $e')),
        );
      }
    }
  }

  bool _canManagePoolCosts() {
    final session = context.read<AppState>();
    return session.isOwnerSession ||
        (session.hasPermission(PermissionKey.receiveStock) &&
            session.hasPermission(PermissionKey.viewCost));
  }

  Future<void> _adjustInvestment({bool increaseOnly = false}) async {
    if (!_canManagePoolCosts()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You do not have permission to adjust pool costs'),
        ),
      );
      return;
    }
    final input = await showDialog<_PoolAdjustmentInput>(
      context: context,
      builder: (_) => _PoolAdjustmentDialog(increaseOnly: increaseOnly),
    );
    if (!mounted || input == null) return;
    setState(() => _adjusting = true);
    try {
      await _db.adjustCostPoolInvestment(
        uuid: generateUuid(),
        poolId: widget.poolId,
        amount: Money.fromMajor(input.amount),
        increase: increaseOnly || input.increase,
        paidFrom: input.paidFrom,
        reason: input.reason,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(increaseOnly
              ? 'Cost added to the pool'
              : 'Pool cost adjustment recorded'),
        ),
      );
    } catch (error, stack) {
      debugPrint('Could not adjust cost-pool investment: $error\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not adjust pool cost: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _adjusting = false);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = false;
    });
    try {
      final pools = await (widget.loadPools?.call() ?? _db.getCostPools());
      final products = await (widget.loadProducts?.call() ?? _db.getProducts());
      final pool = pools.firstWhere(
        (p) => (p['id'] as num).toInt() == widget.poolId,
        orElse: () => <String, dynamic>{},
      );
      final entries = await (widget.loadEntries?.call(widget.poolId) ??
          _db.getCostPoolEntries(widget.poolId));
      if (!mounted) return;
      setState(() {
        _pool = pool;
        _entries = entries;
        _products = products
            .where((Product item) => item.costPoolId == widget.poolId)
            .toList();
        _loading = false;
      });
    } catch (error, stack) {
      debugPrint('Could not load cost group detail: $error\n$stack');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = true;
      });
    }
  }

  int _investedMinor() => (_pool?['invested_minor'] as num?)?.toInt() ?? 0;
  int _recoveredMinor() => (_pool?['recovered_minor'] as num?)?.toInt() ?? 0;
  int _profitMinor() => (_pool?['profit_minor'] as num?)?.toInt() ?? 0;
  int _writtenOffMinor() => (_pool?['written_off_minor'] as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final l10n = AppLocalizations.of(context);

    if (_loading) {
      return AdaptivePage(
        maxContentWidth: _openCostGroupDetailMaxWidth,
        padding: PageGutter.of(context),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadError) {
      return AdaptivePage(
        maxContentWidth: _openCostGroupDetailMaxWidth,
        padding: PageGutter.of(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            BackupReminderBanner(onBackupNow: () => performBackup(context)),
            SizedBox(height: spacing.section),
            PersistentBanner(
              message: l10n.openCostGroupDetailLoadFailed,
              icon: Icons.error_outline,
              actionLabel: l10n.openCostGroupDetailRetry,
              onAction: _load,
              tone: StatusTone.danger,
            ),
          ],
        ),
      );
    }

    if (_pool == null || _pool!.isEmpty) {
      return AdaptivePage(
        maxContentWidth: _openCostGroupDetailMaxWidth,
        padding: PageGutter.of(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            BackupReminderBanner(onBackupNow: () => performBackup(context)),
            SizedBox(height: spacing.section),
            Text(
              l10n.openCostGroupDetailNotFound,
              style: AppTypography.of(context).headlineSmall,
            ),
          ],
        ),
      );
    }

    final invested = Money.fromMinor(_investedMinor());
    final recovered = Money.fromMinor(_recoveredMinor());
    final profit = Money.fromMinor(_profitMinor());
    final writtenOff = Money.fromMinor(_writtenOffMinor());
    final remaining = Money.fromMinor(
        (invested.minorUnits - recovered.minorUnits - writtenOff.minorUnits)
            .clamp(0, 0x7fffffffffffffff)
            .toInt());

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: AdaptivePage(
          scrollable: true,
          maxContentWidth: _openCostGroupDetailMaxWidth,
          padding: PageGutter.of(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              BackupReminderBanner(onBackupNow: () => performBackup(context)),
              SizedBox(height: spacing.section),
              LayoutBuilder(
                builder: (context, constraints) {
                  final details = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _pool!['name'] as String,
                        style: AppTypography.of(context).headlineSmall,
                      ),
                      SizedBox(height: spacing.xs),
                      Text(
                        _pool!['note'] as String? ??
                            l10n.openCostGroupDetailNoNote,
                        style: AppTypography.of(context)
                            .bodyMedium
                            ?.copyWith(color: colors.onSurfaceMuted),
                      ),
                    ],
                  );
                  final status = StatusChip(
                    tone: remaining.minorUnits > 0
                        ? StatusTone.neutral
                        : StatusTone.success,
                    text: remaining.minorUnits > 0
                        ? l10n.openCostGroupDetailHasRemaining
                        : l10n.openCostGroupDetailFullyAllocated,
                  );
                  if (constraints.maxWidth < 400) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        details,
                        SizedBox(height: spacing.xs),
                        status,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: details),
                      status,
                    ],
                  );
                },
              ),
              SizedBox(height: spacing.sm),
              Wrap(
                spacing: spacing.xs,
                runSpacing: spacing.xs,
                children: <Widget>[
                  TextButton.icon(
                    onPressed: () => context.push(
                      Routes.openCostGroupNew,
                      extra: _pool,
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                  TextButton.icon(
                    onPressed: _adjusting ? null : _adjustInvestment,
                    icon: const Icon(Icons.edit_note_outlined),
                    label: const Text('Adjust cost'),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: _adjusting
                    ? null
                    : () => _adjustInvestment(increaseOnly: true),
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Add cost to pool'),
              ),
              SizedBox(height: spacing.lg),
              _DetailSection(
                title: l10n.openCostGroupDetailInvestment,
                children: <Widget>[
                  _DetailRow(
                    label: l10n.openCostGroupDetailInitialInvestment,
                    value: formatMoney(invested),
                  ),
                  _DetailRow(
                    label: l10n.openCostGroupDetailAllocated,
                    value: formatMoney(recovered),
                  ),
                  _DetailRow(
                    label: l10n.openCostGroupsProfit,
                    value: formatMoney(profit),
                  ),
                  _DetailRow(
                    label: l10n.openCostGroupsWrittenOff,
                    value: formatMoney(writtenOff),
                  ),
                  _DetailRow(
                    label: l10n.openCostGroupDetailRemaining,
                    value: formatMoney(remaining),
                    tone: remaining.minorUnits > 0
                        ? StatusTone.neutral
                        : StatusTone.success,
                  ),
                ],
              ),
              SizedBox(height: spacing.lg),
              _DetailSection(
                title: l10n.openCostGroupDetailLinkedItems,
                children: <Widget>[
                  if (_products.isEmpty)
                    Text(
                      l10n.openCostGroupDetailNoLinkedItems,
                      style: AppTypography.of(context)
                          .labelSmall
                          ?.copyWith(color: colors.onSurfaceMuted),
                    )
                  else
                    for (final Product item in _products)
                      _PoolProductRow(product: item),
                ],
              ),
              SizedBox(height: spacing.lg),
              _DetailSection(
                title: l10n.openCostGroupDetailMovementHistory,
                children: <Widget>[
                  if (_entries.isEmpty)
                    Text(
                      l10n.openCostGroupDetailNoMovements,
                      style: AppTypography.of(context)
                          .labelSmall
                          ?.copyWith(color: colors.onSurfaceMuted),
                    )
                  else
                    for (final entry in _entries)
                      _MovementRow(
                        label: entry['description'] as String? ??
                            l10n.openCostGroupDetailEntry,
                        amountText: formatMoney(
                          Money.fromMinor(
                            (entry['entry_type'] == 'adjustment_decrease'
                                    ? -1
                                    : 1) *
                                ((entry['amount_minor'] as num?)?.toInt() ?? 0),
                          ),
                        ),
                        when: entry['created_at'] as String? ?? '',
                      ),
                ],
              ),
              SizedBox(height: spacing.section),
            ],
          ),
        ),
      ),
    );
  }
}

class _PoolProductRow extends StatelessWidget {
  const _PoolProductRow({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppColors.of(context);
    final AppSpacing spacing = AppSpacing.of(context);
    final TextTheme type = AppTypography.of(context);
    final String stock =
        '${product.stockQty.toStringAsFixed(2)} ${product.unit.wire}';

    return Semantics(
      label: '${product.name}, $stock, ${formatMoney(product.sellPrice)}',
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: spacing.xs),
        child: Row(
          children: <Widget>[
            Icon(Icons.inventory_2_outlined, color: colors.onSurfaceMuted),
            SizedBox(width: spacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    product.name,
                    style: type.bodyMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    stock,
                    style: type.labelSmall?.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: spacing.sm),
            Text(
              formatMoney(product.sellPrice),
              style: type.labelMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(label: title),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              spacing.md,
              0,
              spacing.md,
              spacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.tone,
  });

  final String label;
  final String value;
  final StatusTone? tone;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final type = AppTypography.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: type.bodyMedium?.copyWith(color: colors.onSurfaceMuted),
            ),
          ),
          SizedBox(width: spacing.md),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: type.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: tone?.color(colors) ?? colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({
    required this.label,
    required this.amountText,
    required this.when,
  });

  final String label;
  final String amountText;
  final String when;

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final type = AppTypography.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: type.bodyMedium,
                ),
                SizedBox(height: spacing.xs),
                Text(
                  when,
                  style:
                      type.labelSmall?.copyWith(color: colors.onSurfaceMuted),
                ),
              ],
            ),
          ),
          Text(
            amountText,
            style: type.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _PoolAdjustmentInput {
  const _PoolAdjustmentInput({
    required this.amount,
    required this.increase,
    required this.paidFrom,
    required this.reason,
  });

  final double amount;
  final bool increase;
  final String paidFrom;
  final String reason;
}

class _PoolAdjustmentDialog extends StatefulWidget {
  const _PoolAdjustmentDialog({this.increaseOnly = false});

  final bool increaseOnly;

  @override
  State<_PoolAdjustmentDialog> createState() => _PoolAdjustmentDialogState();
}

class _PoolAdjustmentDialogState extends State<_PoolAdjustmentDialog> {
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  bool _increase = true;
  String _paidFrom = 'other';
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _save() {
    final amountText = _amountController.text.trim();
    final double? amount = parseMoneyInput(amountText);
    if (amount == null || !amount.isFinite || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero');
      return;
    }
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Enter a reason for the adjustment');
      return;
    }
    Navigator.of(context).pop(
      _PoolAdjustmentInput(
        amount: amount,
        increase: _increase,
        paidFrom: _paidFrom,
        reason: reason,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.increaseOnly ? 'Add cost to pool' : 'Adjust cost'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!widget.increaseOnly)
            DropdownButtonFormField<bool>(
              initialValue: _increase,
              decoration: const InputDecoration(labelText: 'Adjustment'),
              items: const <DropdownMenuItem<bool>>[
                DropdownMenuItem(value: true, child: Text('Increase')),
                DropdownMenuItem(value: false, child: Text('Decrease')),
              ],
              onChanged: (value) => setState(() => _increase = value ?? true),
            ),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount'),
          ),
          DropdownButtonFormField<String>(
            initialValue: _paidFrom,
            decoration: InputDecoration(
              labelText: widget.increaseOnly
                  ? 'Payment source'
                  : 'Payment / refund source',
              helperText:
                  'Cash moves in/out of the drawer; credit adjusts the payable; other records no cash movement.',
            ),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'till_cash', child: Text('Till cash')),
              DropdownMenuItem(value: 'credit', child: Text('Supplier credit')),
              DropdownMenuItem(value: 'other', child: Text('Other')),
            ],
            onChanged: (value) => setState(() => _paidFrom = value ?? 'other'),
          ),
          TextField(
            controller: _reasonController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Reason',
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(widget.increaseOnly ? 'Add cost' : 'Record adjustment'),
        ),
      ],
    );
  }
}
