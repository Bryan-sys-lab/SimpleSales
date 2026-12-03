// The customer's own account: detail, a payment received, a reminder, a
// statement, and the editor — the sheets of feature 7 (customers and credit).
//
// ## THE ORDER OF WRITING
//
// Every act here is a LEDGER write through DatabaseHelper; the screen's own
// opinion of the balance is always read back AFTER the write, from the cache
// the transaction just updated. A sheet that computes the "new balance"
// locally and shows it before the database agrees would be showing a number
// the shop cannot yet bank on.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../db/database_helper.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/audit_log.dart';
import '../models/credit.dart';
import '../models/models.dart';
import 'package:provider/provider.dart';

import '../services/audit_actor.dart';
import '../services/app_state.dart';
import '../services/backend_service.dart';
import '../services/telemetry_service.dart' show telemetry;
import '../services/roles.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/controls.dart';
import '../ui/components/states.dart';
import '../ui/dialogs/manager_approval_sheet.dart';
import 'shift_start_sheet.dart';
import '../ui/components/status.dart';
import '../utils/kenya_phone.dart';
import '../utils/money.dart';

/// The customer's detail, as a sheet.
///
/// Returns true when anything about the customer changed (a payment, an
/// edit, a deactivation), so the caller reloads its list.
Future<bool> showCustomerDetailSheet(BuildContext context, Customer customer,
    {bool editable = true}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) =>
        _CustomerDetailSheet(customer: customer, editable: editable),
  );
  return result ?? false;
}

class _CustomerDetailSheet extends StatefulWidget {
  const _CustomerDetailSheet({required this.customer, required this.editable});

  final Customer customer;
  final bool editable;

  @override
  State<_CustomerDetailSheet> createState() => _CustomerDetailSheetState();
}

class _CustomerDetailSheetState extends State<_CustomerDetailSheet> {
  late Customer _customer = widget.customer;

  /// The customer's row id, or null for an unsaved customer.
  int? get _customerId => widget.customer.id;
  List<CreditLedgerEntry> _entries = const [];
  int _shopDefaultLimit = 0;
  bool _loading = true;
  String? _error;

  /// Whether anything changed while the sheet was open — returned to the
  /// caller, who reloads its list. A payment or an edit sets it; a peek
  /// does not.
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final db = DatabaseHelper.instance;
      // Sequential reads — small tables, one customer; a fanned-out map of
      // index slices buys nothing and names nothing.
      final List<CreditLedgerEntry> entries = _customerId == null
          ? const <CreditLedgerEntry>[]
          : await db.getCreditEntries(_customerId!);
      final int defaultLimit = await db.getCreditDefaultLimit();
      final Customer? fresh =
          _customerId == null ? null : await db.getCustomerById(_customerId!);
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _shopDefaultLimit = defaultLimit;
        if (fresh != null) _customer = fresh;
        _loading = false;
        _error = null;
      });
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message.toString();
      });
    }
  }

  Future<void> _addPayment() async {
    final bool taken = await showCreditPaymentSheet(context, _customer);
    if (!taken) return;
    _changed = true;
    await _load();
    if (!mounted) return;
    setState(() {}); // the balance header refreshes from _customer.
  }

  Future<void> _addCharge() async {
    final bool taken = await showCreditChargeSheet(context, _customer);
    if (!taken) return;
    _changed = true;
    await _load();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _edit() async {
    final Customer? updated = await showCustomerEditSheet(context, _customer);
    if (updated == null) return;
    _changed = true;
    await _load();
  }

  /// The reminder: the SHop's template + the balance, to the shop's own
  /// composer. The app opens the compose screen; it never sends by itself,
  /// and the customer's number is handed over ONLY to the messaging app.
  Future<void> _sendReminder() async {
    if (_customer.phone == null || !mounted) return;
    final db = DatabaseHelper.instance;
    final template = await db.getCreditReminderTemplate();
    final shopName = await db.getShopName();
    // The message is built from the SHOP'S OWN template — the shop wording,
    // the customer's first name, and the balance. The app opens the composer;
    // it never sends by itself (spec 7.4).
    final message = buildReminderMessage(
      template: template,
      shopName: shopName,
      customerName: _customer.name,
      balance: Money.fromMinor(_customer.balanceMinor),
    );
    final target = phoneComposeTarget(_customer.phone, whatsapp: true);
    if (target == null || !mounted) return;
    final url =
        Uri.parse('https://wa.me/$target?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context).customerReminderFailed)),
      );
    }
  }

  Future<void> _shareStatement() async {
    if (!mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final buffer = StringBuffer();
    buffer.writeln(l10n.customerStatementTitle(_customer.name));
    for (final entry in _entries.take(30)) {
      buffer.writeln(
        '${entry.createdAt}\t${statementLineLabel(l10n, entry)}\t'
        '${formatMoney(Money.fromMinor(entry.amountMinor))}',
      );
    }
    final balance = formatMoney(Money.fromMinor(_customer.balanceMinor));
    buffer.writeln(l10n.customerStatementBalance(balance));
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.customerStatementTitle(_customer.name)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SelectableText(buffer.toString()),
              const SizedBox(height: 12),
              // THE SHARE: the WhatsApp compose with the shop's template.
              Text(l10n.customerStatementShareHint),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: buffer.toString()));
              Navigator.pop(dialogContext);
            },
            child: Text(l10n.customerCopyStatement),
          ),
        ],
      ),
    );
  }

  Future<void> _deactivate() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    // Read BEFORE the await: every fact the call needs is in hand by the time
    // the sheet is gone.
    final state = context.read<AppState>();
    try {
      await DatabaseHelper.instance.deactivateCustomer(_customer.id!);
      await recordActionAudit(
        state,
        action: AuditAction.creditAdjusted,
        entity: AuditEntity.customer,
        entityId: 'customer-${_customer.id}',
        detail: 'deactivated a customer',
      );
      if (!mounted) return;
      navigator.pop(true);
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(l10n.creditDeactivateFailed(error.message.toString()))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppColors colors = AppColors.of(context);
    final AppSpacing spacing = AppSpacing.of(context);
    final TextTheme type = AppTypography.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg,
              spacing.lg + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(_customer.name, style: type.titleLarge),
                  ),
                  if (widget.editable)
                    IconButton(
                      onPressed: _edit,
                      tooltip: l10n.customerEditAction,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  // Done: closes the sheet, and carries whether anything the
                  // caller shows changed.
                  TextButton(
                    onPressed: () => Navigator.pop(context, _changed),
                    child: Text(l10n.actionDone),
                  ),
                ],
              ),
              if (_customer.phoneDisplay != null)
                Text(
                  _customer.phoneDisplay!,
                  style:
                      type.bodyMedium?.copyWith(color: colors.onSurfaceMuted),
                ),
              SizedBox(height: spacing.md),
              // THE BALANCE, large. In credit (a negative balance) is GOOD
              // news and says so.
              Text(
                formatMoney(Money.fromMinor(_customer.balanceMinor.abs())),
                style: type.headlineMedium,
              ),
              Text(
                _customer.balanceMinor > 0
                    ? l10n.customerBalanceOwedHeading
                    : _customer.balanceMinor < 0
                        ? l10n.customerBalanceCreditHeading
                        : l10n.customerBalanceClearHeading,
                style: type.bodyMedium?.copyWith(color: colors.onSurfaceMuted),
              ),
              SizedBox(height: spacing.xs),
              // THE LIMIT + the headroom under it (spec 7.4).
              Builder(builder: (BuildContext context) {
                final int limit = _customer.effectiveLimit(_shopDefaultLimit);
                return Text(
                  l10n.customerBalanceLimitHeading(
                    formatMoney(Money.fromMinor(limit)),
                    formatMoney(Money.fromMinor(
                        (limit - _customer.balanceMinor).abs())),
                  ),
                  style: type.bodySmall?.copyWith(color: colors.onSurfaceMuted),
                );
              }),
              if (widget.editable) ...<Widget>[
                SizedBox(height: spacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _addPayment,
                        icon: const Icon(Icons.payments_outlined),
                        label: Text(l10n.customerAddPayment),
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _addCharge,
                        icon: const Icon(Icons.add_card_outlined),
                        label: const Text('Record charge'),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: spacing.sm),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _shareStatement,
                        icon: const Icon(Icons.description_outlined),
                        label: Text(l10n.customerStatementAction),
                      ),
                    ),
                    SizedBox(width: spacing.sm),
                    OutlinedButton.icon(
                      onPressed: _customer.phone == null ? null : _sendReminder,
                      icon: const Icon(Icons.sms_outlined),
                      label: Text(l10n.customerRemindAction),
                    ),
                    SizedBox(width: spacing.sm),
                    OutlinedButton.icon(
                      onPressed: _deactivate,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.danger,
                      ),
                      icon: const Icon(Icons.person_off_outlined),
                      label: Text(l10n.customerDeactivateAction),
                    ),
                  ],
                ),
              ],
              SizedBox(height: spacing.md),
              Text(l10n.creditHistoryLabel, style: type.labelLarge),
              if (_error != null) ...[
                SizedBox(height: spacing.sm),
                ErrorStateView(message: _error!, onRetry: _load),
              ] else if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_entries.isEmpty)
                Padding(
                  padding: EdgeInsets.all(spacing.md),
                  child: EmptyStateView(
                    title: l10n.creditHistoryEmptyTitle,
                    message: l10n.creditHistoryEmptyMessage,
                  ),
                )
              else
                ListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: <Widget>[
                    for (final CreditLedgerEntry entry in _entries)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          entry.amountMinor >= 0
                              ? Icons.add_circle_outline
                              : Icons.remove_circle_outline,
                          color: entry.amountMinor >= 0
                              ? colors.danger
                              : colors.success,
                        ),
                        title: Text(statementLineLabel(l10n, entry),
                            style: type.bodyMedium),
                        subtitle: Text(
                          <String>[
                            entry.createdAt,
                            if (entry.reference?.isNotEmpty ?? false)
                              entry.reference!,
                            if (entry.dueDate != null)
                              l10n.creditDueDateEntry(entry.dueDate!),
                          ].join(' · '),
                          style: type.bodySmall
                              ?.copyWith(color: colors.onSurfaceMuted),
                        ),
                        trailing: Text(
                          formatMoney(Money.fromMinor(entry.amountMinor)),
                          style: type.bodyMedium,
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one-line label an entry carries on the history and the statement.
String statementLineLabel(AppLocalizations l10n, CreditLedgerEntry entry) {
  switch (entry.entryType) {
    case CreditEntryType.charge:
      return l10n.creditEntryCharge;
    case CreditEntryType.payment:
      return l10n.creditEntryPayment;
    case CreditEntryType.adjustment:
      return l10n.creditEntryAdjustment;
    case CreditEntryType.writeoff:
      return l10n.creditEntryWriteoff;
    case CreditEntryType.returnCredit:
      return l10n.creditEntryReturn;
  }
}

/// Adds or edits a customer.
///
/// Returns the SAVED customer (re-read from the database, so the caller's
/// next balance is the ledger's, not the form's), or null when dismissed.
/// With `null` as the customer it CREATES.
Future<Customer?> showCustomerEditSheet(
    BuildContext context, Customer? customer,
    {bool persist = true}) async {
  final result = await showModalBottomSheet<Customer>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CustomerEditSheet(customer: customer, persist: persist),
  );
  if (result == null) return null;
  if (!persist || result.id == null) return result;
  return DatabaseHelper.instance.getCustomerById(result.id!);
}

class _CustomerEditSheet extends StatefulWidget {
  const _CustomerEditSheet({this.customer, this.persist = true});

  final Customer? customer;
  final bool persist;

  @override
  State<_CustomerEditSheet> createState() => _CustomerEditSheetState();
}

class _CustomerEditSheetState extends State<_CustomerEditSheet> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _limit = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final Customer? customer = widget.customer;
    _name.text = customer?.name ?? '';
    // The phone shown is the DISPLAY form (07xx); stored, it is canonical —
    // the display form is what a person re-types.
    _phone.text = customer?.phoneDisplay ?? '';
    _notes.text = customer?.notes ?? '';
    _limit.text = customer?.creditLimitMinor == null
        ? ''
        : Money.fromMinor(customer!.creditLimitMinor!).asMajor.toString();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final String typed = _phone.text.trim();
      // Canonical (+254…) or nothing — the display form is for eyes, never
      // for storage: two spellings of one customer would be two customers.
      final String? phone = typed.isEmpty ? null : normaliseKenyanPhone(typed);
      final double? limitMajor = parseMoneyInput(_limit.text.trim());
      final Customer customer = Customer(
        id: widget.customer?.id,
        uuid: widget.customer?.uuid ?? '',
        name: _name.text.trim(),
        phone: phone,
        notes: _notes.text.trim(),
        creditLimitMinor:
            limitMajor == null ? null : Money.fromMajor(limitMajor).minorUnits,
        balanceMinor: widget.customer?.balanceMinor ?? 0,
        active: widget.customer?.active ?? true,
        createdAt:
            widget.customer?.createdAt ?? DateTime.now().toIso8601String(),
      );
      final Customer draft = Customer(
        id: widget.persist ? customer.id : null,
        uuid: customer.uuid.isEmpty ? _newUuid() : customer.uuid,
        name: customer.name,
        phone: customer.phone,
        notes: customer.notes,
        creditLimitMinor: customer.creditLimitMinor,
        balanceMinor: widget.customer?.balanceMinor ?? 0,
        active: widget.customer?.active ?? true,
        createdAt: customer.createdAt,
      );
      final int id = widget.persist
          ? await DatabaseHelper.instance.upsertCustomer(draft)
          : 0;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.customerSavedTitle)),
      );
      Navigator.pop(
          context,
          Customer(
            id: widget.persist ? id : null,
            uuid: draft.uuid,
            name: draft.name,
            phone: draft.phone,
            notes: draft.notes,
            creditLimitMinor: draft.creditLimitMinor,
            balanceMinor: draft.balanceMinor,
            active: draft.active,
            createdAt: draft.createdAt,
          ));
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message.toString();
      });
    }
  }

  String _newUuid() {
    final rng = DateTime.now().microsecondsSinceEpoch;
    final r = rng.remainder(0xffffff);
    final hex = r.abs().toRadixString(16).padLeft(6, '0');
    return 'c-${DateTime.now().millisecondsSinceEpoch.toRadixString(16)}$hex';
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppSpacing spacing = AppSpacing.of(context);
    final TextTheme type = AppTypography.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg,
            spacing.lg + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                widget.customer == null
                    ? l10n.customerAddAction
                    : l10n.customerEditAction,
                style: type.titleLarge,
              ),
              SizedBox(height: spacing.md),
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.name],
                decoration: InputDecoration(
                  labelText: l10n.customerNameLabel,
                ),
                validator: (String? value) => (value ?? '').trim().isEmpty
                    ? l10n.supplierNameTooShort
                    : null,
              ),
              SizedBox(height: spacing.sm),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const <String>[AutofillHints.telephoneNumber],
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d +]')),
                ],
                decoration: InputDecoration(
                  labelText: l10n.supplierPhoneLabel,
                  helperText: l10n.supplierPhoneHelper,
                ),
                validator: (String? value) {
                  final String typed = (value ?? '').trim();
                  if (typed.isEmpty) {
                    return widget.persist ? null : l10n.supplierPhoneInvalid;
                  }
                  return normaliseKenyanPhone(typed) == null
                      ? l10n.supplierPhoneInvalid
                      : null;
                },
              ),
              SizedBox(height: spacing.sm),
              TextFormField(
                controller: _limit,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: l10n.customerLimitLabel,
                  helperText: l10n.customerLimitHelper,
                ),
                validator: (String? value) {
                  final String typed = value?.trim() ?? '';
                  if (typed.isEmpty) return null;
                  final double? parsed = parseMoneyInput(typed);
                  if (parsed == null || parsed < 0) {
                    return l10n.customerLimitInvalid;
                  }
                  return null;
                },
              ),
              SizedBox(height: spacing.sm),
              TextFormField(
                controller: _notes,
                maxLines: 2,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (String _) => _save(),
                decoration: InputDecoration(
                  labelText: l10n.customerNotesLabel,
                ),
              ),
              if (_error != null) ...<Widget>[
                SizedBox(height: spacing.sm),
                PersistentBanner(
                  tone: StatusTone.danger,
                  icon: Icons.error_outline,
                  message: _error!,
                ),
              ],
              SizedBox(height: spacing.md),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.customerSaveAction),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A repayment, recorded against the ledger.
///
/// Returns true when it took. The amount starts at the WHOLE balance (the
/// usual case), the method at cash (the usual repayment), and the note is
/// optional; an M-Pesa code is asked for as the reference when the method is
/// mpesa. A cash repayment NEEDS the open shift — the drawer it adds to —
/// and the database says so when there is none (spec 7.4).
Future<bool> showCreditChargeSheet(
    BuildContext context, Customer customer) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CreditChargeSheet(customer: customer),
  );
  return result ?? false;
}

class _CreditChargeSheet extends StatefulWidget {
  const _CreditChargeSheet({required this.customer});

  final Customer customer;

  @override
  State<_CreditChargeSheet> createState() => _CreditChargeSheetState();
}

class _CreditChargeSheetState extends State<_CreditChargeSheet> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _qty = TextEditingController(text: '1');
  final TextEditingController _note = TextEditingController();
  List<Product> _products = const [];
  Product? _selectedProduct;
  DateTime? _dueDate;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    try {
      final products = await DatabaseHelper.instance.getProducts();
      if (!mounted) return;
      setState(() => _products = products.where((p) => p.active).toList());
    } catch (error, stack) {
      debugPrint('Could not load products for customer credit: $error\n$stack');
      if (!mounted) return;
      setState(() => _error = 'Products could not be loaded: $error');
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _qty.dispose();
    _note.dispose();
    super.dispose();
  }

  void _recalc() {
    final product = _selectedProduct;
    if (product == null) return;
    final double? q = double.tryParse(_qty.text.trim());
    if (q == null || !q.isFinite || q <= 0) {
      _amount.clear();
      setState(() {});
      return;
    }
    final Money total = product.sellPrice.times(q);
    _amount.text = total.asMajor.toStringAsFixed(2);
    setState(() {});
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    if (_selectedProduct == null &&
        !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final AppState state = context.read<AppState>();
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final DatabaseHelper db = DatabaseHelper.instance;
      final int? customerId = widget.customer.id;
      if (customerId == null) {
        throw StateError('Save the customer before recording a credit charge');
      }
      if (!await db.getCreditEnabled()) {
        throw StateError('Customer credit is disabled in Settings');
      }
      if (!state.isOwnerSession &&
          (!state.hasPermission(PermissionKey.sellOnCredit) ||
              !await db.getCreditCashiersAllowed())) {
        throw StateError('You do not have permission to record credit sales');
      }
      final Customer? customer = await db.getCustomerById(customerId);
      if (customer == null || !customer.active) {
        throw StateError('That customer is not active');
      }

      final Product? product = _selectedProduct;
      late final double productQty;
      final Money chargeAmount;
      if (product != null) {
        final double? qty = double.tryParse(_qty.text.trim());
        if (qty == null || !qty.isFinite || qty <= 0) {
          throw StateError('Enter a quantity greater than zero');
        }
        if (product.id == null || product.sellPrice.minorUnits <= 0) {
          throw StateError('Choose a product with a configured selling price');
        }
        if (state.shopProfile.requiresItemCostForSale &&
            product.costPrice.minorUnits <= 0) {
          throw StateError(
            l10n.sellItemNeedsCost(product.name),
          );
        }
        productQty = qty;
        chargeAmount = product.sellPrice.times(qty);
      } else {
        final double? major = parseMoneyInput(_amount.text.trim());
        if (major == null || major <= 0) {
          throw StateError('Enter a valid amount');
        }
        chargeAmount = Money.fromMajor(major);
      }

      int? creditApprovedBy;
      final int defaultLimit = await db.getCreditDefaultLimit();
      final int limit = customer.effectiveLimit(defaultLimit);
      final int wouldOwe = customer.balanceMinor + chargeAmount.minorUnits;
      if (wouldOwe > limit) {
        final String creditLimitMode = await db.getCreditLimitMode();
        if (!mounted) return;
        final String purpose = AppLocalizations.of(context).sellCreditOverLimit(
          customer.name,
          formatMoney(Money.fromMinor(wouldOwe)),
        );
        if (creditLimitMode == 'warn') {
          final bool allowed =
              await showCreditLimitWarning(context, purpose: purpose);
          if (!mounted) return;
          if (!allowed) {
            if (mounted) setState(() => _saving = false);
            return;
          }
        } else {
          final Staff? approver =
              await showManagerApprovalSheet(context, purpose: purpose);
          if (!mounted) return;
          if (approver == null) {
            setState(() => _saving = false);
            return;
          }
          creditApprovedBy = approver.id;
        }
      }

      if (product != null) {
        await db.recordSale(
          staffName: state.currentStaffName ?? 'Owner',
          staffId: state.currentStaffId,
          items: <SaleItem>[
            SaleItem(
              saleId: 0,
              productId: product.id!,
              productName: product.name,
              qty: productQty,
              unitPrice: product.sellPrice,
              unitCost: product.costPrice,
              portion: 'full',
            ),
          ],
          enforceStock: product.trackStock,
          paymentMethod: 'credit',
          creditApprovedBy: creditApprovedBy,
          creditDueDate:
              _dueDate == null ? null : creditDueDateValue(_dueDate!),
          paymentReference:
              _note.text.trim().isEmpty ? null : _note.text.trim(),
          customerId: customerId,
          requireUnitCost: state.shopProfile.requiresItemCostForSale,
        );
        BackendService.syncSalesToBackendInBackground();
        telemetry.recordSaleRecorded();
      } else {
        await db.recordCreditCharge(
          customerId: customerId,
          amount: chargeAmount,
          dueDate: _dueDate == null ? null : creditDueDateValue(_dueDate!),
          reference: _note.text.trim().isEmpty ? null : _note.text.trim(),
          staffId: state.currentStaffId,
          staffName: state.currentStaffName ?? 'Owner',
          creditApprovedBy: creditApprovedBy,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_selectedProduct == null
              ? 'Credit charge recorded'
              : 'Product added to customer credit'),
        ),
      );
      Navigator.pop(context, true);
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final TextTheme type = AppTypography.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: spacing.md,
        right: spacing.md,
        top: spacing.md,
        bottom: MediaQuery.of(context).viewInsets.bottom + spacing.md,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Add to ${widget.customer.name} credit',
                style: type.titleLarge),
            SizedBox(height: spacing.md),
            DropdownButtonFormField<Product>(
              initialValue: _selectedProduct,
              decoration:
                  const InputDecoration(labelText: 'Product to add (optional)'),
              items: _products
                  .map((p) => DropdownMenuItem<Product>(
                        value: p,
                        child: Text(p.name),
                      ))
                  .toList(),
              onChanged: (p) {
                setState(() => _selectedProduct = p);
                if (p == null) {
                  _amount.clear();
                } else {
                  _recalc();
                }
              },
            ),
            SizedBox(height: spacing.md),
            TextField(
              controller: _qty,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Quantity'),
              onChanged: (_) => _recalc(),
            ),
            SizedBox(height: spacing.md),
            if (_selectedProduct == null)
              TextFormField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Manual charge amount'),
                validator: (v) => (parseMoneyInput(v?.trim() ?? '') == null)
                    ? 'Invalid'
                    : null,
              )
            else
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Product total'),
                child: Text(_amount.text.isEmpty ? '—' : 'KSh ${_amount.text}'),
              ),
            SizedBox(height: spacing.md),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text(l10n.creditDueDateLabel),
              subtitle: Text(
                _dueDate == null
                    ? l10n.creditDueDateNotRecorded
                    : MaterialLocalizations.of(context)
                        .formatMediumDate(_dueDate!),
              ),
              trailing: _dueDate == null
                  ? const Icon(Icons.chevron_right)
                  : IconButton(
                      tooltip: l10n.creditDueDateClear,
                      onPressed: () => setState(() => _dueDate = null),
                      icon: const Icon(Icons.close),
                    ),
              onTap: _pickDueDate,
            ),
            SizedBox(height: spacing.md),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            if (_error != null) ...<Widget>[
              SizedBox(height: spacing.sm),
              Text(_error!, style: TextStyle(color: colors.danger)),
            ],
            SizedBox(height: spacing.md),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Record charge'),
            ),
            SizedBox(height: spacing.md),
          ],
        ),
      ),
    );
  }
}

Future<bool> showCreditPaymentSheet(
    BuildContext context, Customer customer) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _CreditPaymentSheet(customer: customer),
  );
  return result ?? false;
}

class _CreditPaymentSheet extends StatefulWidget {
  const _CreditPaymentSheet({required this.customer});

  final Customer customer;

  @override
  State<_CreditPaymentSheet> createState() => _CreditPaymentSheetState();
}

class _CreditPaymentSheetState extends State<_CreditPaymentSheet> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _amount = TextEditingController(
    text: Money.fromMinor(widget.customer.balanceMinor).asMajor.toString(),
  );
  final TextEditingController _reference = TextEditingController();
  final TextEditingController _note = TextEditingController();
  String _method = 'cash';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppState state = context.read<AppState>();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final double? major = parseMoneyInput(_amount.text.trim());
      if (major == null || major <= 0) {
        setState(() {
          _saving = false;
          _error = l10n.creditPaymentAmountInvalid;
        });
        return;
      }
      // Cash repayments need a drawer: if no shift is open, prompt to start one.
      if (_method == 'cash') {
        final shift = await DatabaseHelper.instance.getAnyOpenShift();
        if (shift == null) {
          if (!mounted) return;
          final started = await promptToStartShift(
            context: context,
            appState: state,
            purpose: 'record a cash credit repayment',
          );
          if (!started || !mounted) {
            setState(() {
              _saving = false;
            });
            return;
          }
        }
      }
      await DatabaseHelper.instance.recordCreditRepayment(
        customerId: widget.customer.id!,
        amount: Money.fromMajor(major),
        method: _method,
        reference:
            _reference.text.trim().isEmpty ? null : _reference.text.trim(),
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        staffId: state.currentStaffId,
        staffName: state.currentStaffName ?? '',
      );
      await recordActionAudit(
        state,
        action: AuditAction.creditRepayment,
        entity: AuditEntity.customer,
        entityId: 'customer-${widget.customer.id}',
        detail: 'repaid ${_amount.text} $_method ${_reference.text.trim()}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.creditPaymentTaken(
              widget.customer.name, _amount.text.trim())),
        ),
      );
      Navigator.pop(context, true);
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppSpacing spacing = AppSpacing.of(context);
    final AppColors colors = AppColors.of(context);
    final TextTheme type = AppTypography.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg,
            spacing.lg + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(widget.customer.name, style: type.titleLarge),
              Text(
                l10n.creditPaymentOwes(
                    formatMoney(Money.fromMinor(widget.customer.balanceMinor))),
                style: type.bodySmall?.copyWith(color: colors.onSurfaceMuted),
              ),
              SizedBox(height: spacing.md),
              TextFormField(
                controller: _amount,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                decoration: InputDecoration(
                  labelText: l10n.creditPaymentAmountLabel,
                  prefixText: 'KSh ',
                  helperText: l10n.creditPaymentAmountHelper,
                ),
                validator: (String? value) {
                  final double? parsed = parseMoneyInput(value?.trim() ?? '');
                  if (parsed == null || parsed <= 0) {
                    return l10n.creditPaymentAmountInvalid;
                  }
                  return null;
                },
              ),
              SizedBox(height: spacing.sm),
              SegmentedButton<String>(
                segments: <ButtonSegment<String>>[
                  ButtonSegment<String>(
                    value: 'cash',
                    label: Text(l10n.creditPaymentCash),
                  ),
                  ButtonSegment<String>(
                    value: 'mpesa',
                    label: Text(l10n.creditPaymentMpesa),
                  ),
                ],
                selected: <String>{_method},
                onSelectionChanged: (Set<String> value) =>
                    setState(() => _method = value.first),
              ),
              if (_method == 'mpesa') ...<Widget>[
                SizedBox(height: spacing.sm),
                TextFormField(
                  controller: _reference,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (String value) => _save(),
                  decoration: InputDecoration(
                    labelText: l10n.creditPaymentCodeLabel,
                  ),
                ),
              ],
              SizedBox(height: spacing.sm),
              if (_error != null) ...<Widget>[
                PersistentBanner(
                  tone: StatusTone.danger,
                  icon: Icons.error_outline,
                  message: _error!,
                ),
                SizedBox(height: spacing.sm),
              ],
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(l10n.creditPaymentConfirmAction),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The customer picker for taking a sale on account.
///
/// Search, tap to choose; the "add one" row is the picker's own form section,
/// because the sale is mid-service and cannot be sent to another screen. A
/// customer's row carries the balance and the ROOM under the limit — the two
/// facts a decision to extend credit is made on.
Future<Customer?> showCustomerPickerSheet(BuildContext context,
    {bool persistNewCustomer = true}) {
  return showModalBottomSheet<Customer>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) => CustomerPickerSheet(
      persistNewCustomer: persistNewCustomer,
    ),
  );
}

class CustomerPickerSheet extends StatefulWidget {
  const CustomerPickerSheet({super.key, this.persistNewCustomer = true});

  final bool persistNewCustomer;

  @override
  State<CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<CustomerPickerSheet> {
  final TextEditingController _search = TextEditingController();
  List<Customer> _customers = const <Customer>[];
  int _defaultLimitMinor = 0;
  bool _loading = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final List<Customer> customers =
        await DatabaseHelper.instance.getCustomers(search: _search.text);
    final int defaultLimit =
        await DatabaseHelper.instance.getCreditDefaultLimit();
    if (!mounted) return;
    setState(() {
      _customers = customers;
      _defaultLimitMinor = defaultLimit;
      _loading = false;
    });
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _load);
  }

  Future<void> _addInline() async {
    final Customer? created = await showCustomerEditSheet(
      context,
      null,
      persist: widget.persistNewCustomer,
    );
    if (created == null || !mounted) return;
    Navigator.pop(context, created);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppColors colors = AppColors.of(context);
    final AppSpacing spacing = AppSpacing.of(context);
    final TextTheme type = AppTypography.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(spacing.lg, spacing.lg, spacing.lg, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l10n.sellCreditPickCustomer, style: type.titleLarge),
            SizedBox(height: spacing.sm),
            TextField(
              controller: _search,
              onChanged: _onSearch,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.customerSearchHint,
                prefixIcon: const Icon(Icons.search),
              ),
            ),
            SizedBox(height: spacing.sm),
            OutlinedButton.icon(
              onPressed: _addInline,
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(l10n.customerAddInlineAction),
            ),
            SizedBox(height: spacing.sm),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_customers.isEmpty)
                    Padding(
                      padding: EdgeInsets.all(spacing.md),
                      child: Text(
                        l10n.customersNoMatchesMessage,
                        style: type.bodyMedium
                            ?.copyWith(color: colors.onSurfaceMuted),
                      ),
                    )
                  else
                    for (final Customer customer in _customers)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(customer.name),
                        subtitle: Text(
                          customer.owes
                              ? l10n.customerOwesChip(formatMoney(
                                  Money.fromMinor(customer.balanceMinor)))
                              : l10n.customerBalanceClearHeading,
                          style: type.bodySmall
                              ?.copyWith(color: colors.onSurfaceMuted),
                        ),
                        trailing: Text(
                          formatMoney(Money.fromMinor(
                              customer.effectiveLimit(_defaultLimitMinor) -
                                  customer.balanceMinor)),
                          style: type.bodySmall
                              ?.copyWith(color: colors.onSurfaceMuted),
                        ),
                        onTap: () => Navigator.pop(context, customer),
                      ),
                ],
              ),
            ),
            SizedBox(height: spacing.md),
          ],
        ),
      ),
    );
  }
}
