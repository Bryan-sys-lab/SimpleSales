import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/merchant_data_share.dart';
import '../profile/commercial_consent.dart';
import '../services/backend_service.dart';

class MerchantDataSharingScreen extends StatefulWidget {
  const MerchantDataSharingScreen({super.key});

  @override
  State<MerchantDataSharingScreen> createState() =>
      _MerchantDataSharingScreenState();
}

class _MerchantDataSharingScreenState extends State<MerchantDataSharingScreen> {
  late DateTime _periodStart;
  late DateTime _periodEnd;
  late DateTime _expiresAt;
  List<MerchantDataShareInstitution> _institutions = const [];
  List<MerchantDataShareGrant> _grants = const [];
  final Set<String> _selectedScopes = {};
  String? _partnerId;
  String _purpose = 'lending';
  String? _error;
  bool _liveAccessEnabled = false;
  bool _loading = true;
  bool _saving = false;
  bool _consentConfirmed = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _periodStart = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 89));
    _periodEnd = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 1));
    _expiresAt = DateTime(today.year, today.month, today.day)
        .add(const Duration(days: 30));
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = await BackendService.fetchMerchantDataShareInstitutions();
      final grants = await BackendService.fetchMerchantDataShareGrants();
      if (!mounted) return;
      setState(() {
        _institutions = catalog.institutions;
        _liveAccessEnabled = catalog.liveAccessEnabled;
        _grants = grants;
        _partnerId = _institutions.any((item) => item.id == _partnerId)
            ? _partnerId
            : null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  List<MerchantDataShareInstitution> get _eligibleInstitutions => _institutions
      .where((institution) => institution.purposes.contains(_purpose))
      .toList();

  Future<DateTime?> _pickDate(DateTime initial,
          {DateTime? first, DateTime? last}) =>
      showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first ?? DateTime(2000),
        lastDate: last ?? DateTime.now(),
      );

  Future<void> _selectPeriodStart() async {
    final value = await _pickDate(_periodStart, last: _periodEnd);
    if (value != null && mounted) setState(() => _periodStart = value);
  }

  Future<void> _selectPeriodEnd() async {
    final value = await _pickDate(_periodEnd, first: _periodStart);
    if (value != null && mounted) setState(() => _periodEnd = value);
  }

  Future<void> _selectExpiry() async {
    final today = DateTime.now();
    final value = await _pickDate(
      _expiresAt,
      first: DateTime(today.year, today.month, today.day),
      last: DateTime(today.year, today.month, today.day)
          .add(const Duration(days: 90)),
    );
    if (value != null && mounted) setState(() => _expiresAt = value);
  }

  DateTime _utcDate(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  Future<void> _createGrant() async {
    final l10n = AppLocalizations.of(context);
    final eligible = _eligibleInstitutions;
    if (!_liveAccessEnabled ||
        _partnerId == null ||
        _selectedScopes.isEmpty ||
        !_consentConfirmed ||
        !_institutions
            .any((item) => item.id == _partnerId && eligible.contains(item))) {
      setState(() => _error = l10n.merchantDataSharingRequiredFields);
      return;
    }
    if (_periodStart.isAfter(_periodEnd)) {
      setState(() => _error = l10n.merchantDataSharingPeriodHelp);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final response = await BackendService.createMerchantDataShareGrant(
        requestId: CommercialConsentGrant.createGrantUuid(),
        partnerId: _partnerId!,
        purpose: _purpose,
        scopes: _selectedScopes.toList()..sort(),
        periodStart: _utcDate(_periodStart),
        periodEnd: _utcDate(_periodEnd).add(const Duration(days: 1)),
        expiresAt: DateTime.utc(
          _expiresAt.year,
          _expiresAt.month,
          _expiresAt.day,
          23,
          59,
          59,
        ),
        confirmConsent: true,
      );
      if (!mounted) return;
      final institution = eligible
          .where((item) => item.id == _partnerId)
          .map((item) => item.name)
          .first;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.merchantDataSharingCreated(institution))),
      );
      setState(() {
        _selectedScopes.clear();
        _consentConfirmed = false;
      });
      if (response['status'] != 'active') {
        setState(() => _error =
            response['error']?.toString() ?? 'The grant was not activated.');
      }
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _revoke(MerchantDataShareGrant grant) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.merchantDataSharingRevoke),
        content: Text(l10n.merchantDataSharingRevokeConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.merchantDataSharingRevoke),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await BackendService.revokeMerchantDataShareGrant(grant.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.merchantDataSharingRevoked)),
      );
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  String _scopeLabel(AppLocalizations l10n, String scope) => switch (scope) {
        'business_profile' => l10n.merchantDataSharingScopeBusinessProfile,
        'financial_activity' => l10n.merchantDataSharingScopeFinancialActivity,
        'financing_history' => l10n.merchantDataSharingScopeFinancingHistory,
        'liabilities_summary' => l10n.merchantDataSharingScopeLiabilities,
        'operational_readiness' => l10n.merchantDataSharingScopeOperational,
        _ => scope,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dateFormat = DateFormat.yMMMd();
    final eligibleInstitutions = _eligibleInstitutions;
    MerchantDataShareInstitution? selectedInstitution;
    for (final institution in eligibleInstitutions) {
      if (institution.id == _partnerId) {
        selectedInstitution = institution;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.merchantDataSharingTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(l10n.merchantDataSharingDescription),
                  const SizedBox(height: 12),
                  Text(l10n.merchantDataSharingNoticeLabel,
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(MerchantDataShareNotice.text),
                    ),
                  ),
                  Text(l10n.merchantDataSharingPeriodHelp),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.merchantDataSharingLoadError(_error!),
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      ),
                    ),
                  ],
                  if (!_liveAccessEnabled) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.merchantDataSharingDisabled,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  if (_liveAccessEnabled) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _purpose,
                      decoration: InputDecoration(
                          labelText: l10n.merchantDataSharingPurpose),
                      items: [
                        DropdownMenuItem(
                            value: 'lending',
                            child: Text(l10n.merchantDataSharingLending)),
                        DropdownMenuItem(
                            value: 'insurance',
                            child: Text(l10n.merchantDataSharingInsurance)),
                      ],
                      onChanged: (value) => setState(() {
                        _purpose = value ?? 'lending';
                        _partnerId = null;
                      }),
                    ),
                    const SizedBox(height: 12),
                    if (eligibleInstitutions.isEmpty)
                      Text(l10n.merchantDataSharingNoInstitutions)
                    else
                      DropdownButtonFormField<String>(
                        initialValue: selectedInstitution?.id,
                        decoration: InputDecoration(
                            labelText: l10n.merchantDataSharingInstitution),
                        items: eligibleInstitutions
                            .map((institution) => DropdownMenuItem(
                                  value: institution.id,
                                  child: Text(institution.name,
                                      overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (value) =>
                            setState(() => _partnerId = value),
                      ),
                    const SizedBox(height: 16),
                    Text(l10n.merchantDataSharingScopeHeading,
                        style: Theme.of(context).textTheme.titleMedium),
                    ...MerchantDataShareNotice.scopes
                        .map((scope) => CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(_scopeLabel(l10n, scope)),
                              value: _selectedScopes.contains(scope),
                              onChanged: (checked) => setState(() {
                                if (checked == true) {
                                  _selectedScopes.add(scope);
                                } else {
                                  _selectedScopes.remove(scope);
                                }
                              }),
                            )),
                    const SizedBox(height: 8),
                    _dateButton(
                      label: l10n.merchantDataSharingPeriodStart,
                      value: dateFormat.format(_periodStart),
                      onPressed: _selectPeriodStart,
                    ),
                    _dateButton(
                      label: l10n.merchantDataSharingPeriodEnd,
                      value: dateFormat.format(_periodEnd),
                      onPressed: _selectPeriodEnd,
                    ),
                    _dateButton(
                      label: l10n.merchantDataSharingExpiry,
                      value: dateFormat.format(_expiresAt),
                      onPressed: _selectExpiry,
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(l10n.merchantDataSharingAgree),
                      value: _consentConfirmed,
                      onChanged: (value) =>
                          setState(() => _consentConfirmed = value ?? false),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _saving || eligibleInstitutions.isEmpty
                          ? null
                          : _createGrant,
                      child: _saving
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(l10n.merchantDataSharingGrant),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(l10n.merchantDataSharingActiveGrants,
                      style: Theme.of(context).textTheme.titleLarge),
                  if (_grants.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(l10n.merchantDataSharingEmpty),
                    ),
                  ..._grants.map((grant) => Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(grant.institutionName,
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              Text(
                                  '${grant.purpose == 'lending' ? l10n.merchantDataSharingLending : l10n.merchantDataSharingInsurance} · ${grant.status}'),
                              Text(
                                  '${dateFormat.format(grant.periodStart.toLocal())} – ${dateFormat.format(grant.periodEnd.toLocal().subtract(const Duration(days: 1)))}'),
                              Text(
                                  '${l10n.merchantDataSharingExpiry}: ${dateFormat.format(grant.expiresAt.toLocal())}'),
                              if (grant.evidencePackHash != null)
                                SelectableText(
                                    '${l10n.merchantDataSharingHash}: ${grant.evidencePackHash}'),
                              if (grant.status == 'active')
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton(
                                    onPressed: () => _revoke(grant),
                                    child: Text(l10n.merchantDataSharingRevoke),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      )),
                ],
              ),
            ),
    );
  }

  Widget _dateButton({
    required String label,
    required String value,
    required Future<void> Function() onPressed,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: OutlinedButton(
          onPressed: onPressed,
          child: Row(
            children: [
              Expanded(child: Text('$label: $value')),
              const Icon(Icons.calendar_today_outlined, size: 18),
            ],
          ),
        ),
      );
}
