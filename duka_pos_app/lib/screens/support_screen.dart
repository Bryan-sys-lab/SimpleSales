/// Support: where a shopkeeper tells us what is broken and what they need next.
///
/// Two lists, one form each:
///
///   * **Support tickets** — "my printer will not connect", "the till froze at
///     lunchtime". A ticket has a title, a description, and a status
///     (open → in progress → resolved).
///   * **Feature requests** — "I need M-Pesa on the second till", "show me last
///     month's profit by product". A request has a title and a description.
///
/// Entries are stored locally first. New submissions are sent to the support
/// backend only after the user sees the upload disclosure on this screen;
/// entries saved by older versions remain local.
///
/// One screen, reachable from the shell by anyone who can sell — a cashier
/// filing a ticket is not an admin action.
library;

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/backend_service.dart';
import '../services/build_configuration.dart';
import '../services/telemetry_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/screen_title.dart';
import '../ui/components/status.dart';
import '../ui/components/surface.dart';
import '../ui/layout/page.dart';
import '../utils/crypto_utils.dart';

/// A support ticket or a feature request: one thing a shopkeeper wants.
///
/// Stored as a JSON map in shared_preferences, keyed under
/// `_kSupportTickets` or `_kFeatureRequests`, then synchronized to the backend
/// when the shop user submits it and the app is connected.
@immutable
class SupportItem {
  const SupportItem({
    required this.id,
    required this.title,
    required this.description,
    required this.createdAt,
    this.status = 'open',
    this.syncConsent = false,
    this.remoteStatus,
  });

  final String id;
  final String title;
  final String description;
  final String createdAt;
  final String status;
  final bool syncConsent;
  final String? remoteStatus;

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'title': title,
        'description': description,
        'createdAt': createdAt,
        'status': status,
        'syncConsent': syncConsent,
        'remoteStatus': remoteStatus,
      };

  static SupportItem fromMap(Map<String, dynamic> m) => SupportItem(
        id: m['id'] as String,
        title: m['title'] as String,
        description: m['description'] as String,
        createdAt: m['createdAt'] as String,
        status: (m['status'] as String? ?? 'open'),
        syncConsent: m['syncConsent'] as bool? ?? false,
        remoteStatus: m['remoteStatus'] as String?,
      );

  SupportItem copyWith({String? status, String? remoteStatus}) => SupportItem(
        id: id,
        title: title,
        description: description,
        createdAt: createdAt,
        status: status ?? this.status,
        syncConsent: syncConsent,
        remoteStatus: remoteStatus ?? this.remoteStatus,
      );
}

/// The key under which support tickets are stored.
const String _kSupportTickets = 'support_tickets';

/// The key under which feature requests are stored.
const String _kFeatureRequests = 'support_feature_requests';
const int _supportUploadBatchSize = 100;

/// Owns the support items: reading, writing, listing.
///
/// A `ChangeNotifier` so the screen rebuilds when a new item is added, and a
/// singleton so the submit form and the list share one store.
class SupportService extends ChangeNotifier {
  SupportService({
    SupportBatchUploader? uploadBatch,
    bool Function()? canUpload,
  })  : _uploadBatch = uploadBatch ?? BackendService.postSupportItems,
        _canUpload = canUpload ?? (() => BuildConfiguration.isConnected) {
    _ready = _load();
  }

  final SupportBatchUploader _uploadBatch;
  final bool Function() _canUpload;
  late final Future<void> _ready;

  Future<void> get ready => _ready;

  /// The shared preferences instance, loaded lazily on first use.
  late final Future<SharedPreferences> _prefsFuture =
      SharedPreferences.getInstance();

  final List<SupportItem> _tickets = <SupportItem>[];
  final List<SupportItem> _requests = <SupportItem>[];

  List<SupportItem> get tickets => List.unmodifiable(_tickets);
  List<SupportItem> get requests => List.unmodifiable(_requests);

  bool _busy = false;
  bool get busy => _busy;
  bool _uploading = false;
  bool get uploading => _uploading;
  bool _uploadFailed = false;
  bool get uploadFailed => _uploadFailed;
  int get pendingSyncCount => <SupportItem>[
        ..._tickets,
        ..._requests,
      ]
          .where((item) => item.syncConsent && item.remoteStatus != item.status)
          .length;

  Future<void> _load() async {
    final prefs = await _prefsFuture;
    for (final raw in (prefs.getStringList(_kSupportTickets) ?? <String>[])) {
      try {
        _tickets
            .add(SupportItem.fromMap(jsonDecode(raw) as Map<String, dynamic>));
      } on Object {
        // A corrupt ticket is skipped, not fatal.
      }
    }
    for (final raw in (prefs.getStringList(_kFeatureRequests) ?? <String>[])) {
      try {
        _requests
            .add(SupportItem.fromMap(jsonDecode(raw) as Map<String, dynamic>));
      } on Object {
        // A corrupt request is skipped, not fatal.
      }
    }
    notifyListeners();
  }

  Future<void> _persist(String key, List<SupportItem> items) async {
    final prefs = await _prefsFuture;
    await prefs.setStringList(
      key,
      items.map((item) => jsonEncode(item.toMap())).toList(),
    );
  }

  /// Uploads only items whose author explicitly agreed to send them.
  ///
  /// Items created before backend submission was enabled remain local.
  Future<void> syncPending() async {
    await _ready;
    if (!_canUpload() || _uploading || pendingSyncCount == 0) return;

    final pending = <(SupportItem, String)>[
      for (final item in _tickets)
        if (item.syncConsent && item.remoteStatus != item.status)
          (item, 'ticket'),
      for (final item in _requests)
        if (item.syncConsent && item.remoteStatus != item.status)
          (item, 'request'),
    ];
    final pendingStatuses = <String, String>{
      for (final (item, _) in pending) item.id: item.status,
    };
    final payload = <Map<String, dynamic>>[
      for (final (item, type) in pending)
        <String, dynamic>{
          'clientTicketId': item.id,
          'type': type,
          'title': item.title,
          'description': item.description,
          'status': item.status,
          'createdAt': DateTime.parse(item.createdAt).toUtc().toIso8601String(),
        },
    ];

    _uploading = true;
    _uploadFailed = false;
    notifyListeners();
    try {
      final acceptedIds = <String>{};
      for (var start = 0;
          start < payload.length;
          start += _supportUploadBatchSize) {
        final end = start + _supportUploadBatchSize < payload.length
            ? start + _supportUploadBatchSize
            : payload.length;
        acceptedIds.addAll(await _uploadBatch(payload.sublist(start, end)));
      }
      final missingIds =
          pendingStatuses.keys.where((id) => !acceptedIds.contains(id));
      if (missingIds.isNotEmpty) {
        throw StateError('Support upload did not acknowledge every item');
      }

      List<SupportItem> withRemoteStatus(List<SupportItem> items) =>
          <SupportItem>[
            for (final item in items)
              if (pendingStatuses.containsKey(item.id) &&
                  item.status == pendingStatuses[item.id])
                item.copyWith(remoteStatus: pendingStatuses[item.id])
              else
                item,
          ];

      final updatedTickets = withRemoteStatus(_tickets);
      final updatedRequests = withRemoteStatus(_requests);
      await _persist(_kSupportTickets, updatedTickets);
      await _persist(_kFeatureRequests, updatedRequests);
      _tickets
        ..clear()
        ..addAll(updatedTickets);
      _requests
        ..clear()
        ..addAll(updatedRequests);
    } catch (error, stackTrace) {
      _uploadFailed = true;
      debugPrint(
        'Support upload failed; items remain queued: $error\n$stackTrace',
      );
    } finally {
      _uploading = false;
      notifyListeners();
    }
  }

  /// File a support ticket. Never throws.
  Future<void> fileTicket({
    required String title,
    required String description,
  }) async {
    await _ready;
    if (title.trim().isEmpty || description.trim().isEmpty) return;
    _busy = true;
    notifyListeners();
    try {
      final item = SupportItem(
        id: generateUuid(),
        title: title.trim(),
        description: description.trim(),
        createdAt: DateTime.now().toUtc().toIso8601String(),
        status: 'open',
        syncConsent: true,
      );
      _tickets.insert(0, item);
      await _persist(_kSupportTickets, _tickets);
      telemetry.recordFeatureUse('support_ticket_filed');
      await syncPending();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// File a feature request. Never throws.
  Future<void> fileRequest({
    required String title,
    required String description,
  }) async {
    await _ready;
    if (title.trim().isEmpty || description.trim().isEmpty) return;
    _busy = true;
    notifyListeners();
    try {
      final item = SupportItem(
        id: generateUuid(),
        title: title.trim(),
        description: description.trim(),
        createdAt: DateTime.now().toUtc().toIso8601String(),
        status: 'open',
        syncConsent: true,
      );
      _requests.insert(0, item);
      await _persist(_kFeatureRequests, _requests);
      telemetry.recordFeatureUse('feature_request_filed');
      await syncPending();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Mark an item as resolved.
  Future<void> resolveItem(String key, String id) async {
    await _ready;
    final list = key == _kSupportTickets ? _tickets : _requests;
    final index = list.indexWhere((item) => item.id == id);
    if (index == -1) return;
    list[index] = list[index].copyWith(status: 'resolved');
    await _persist(key, list);
    notifyListeners();
    await syncPending();
  }
}

typedef SupportBatchUploader = Future<Set<String>> Function(
  List<Map<String, dynamic>> items,
);

SupportService? _support;

/// The singleton. Every part of the app that reads or writes support items
/// uses this one instance.
SupportService get support => _support ??= SupportService();

/// The support screen: tickets and feature requests, side by side.
///
/// Reachable by anyone who can sell — a cashier filing a ticket is not an
/// admin action, so it is its own destination rather than hiding inside
/// Settings.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  bool _submittingTicket = false;
  bool _submittingRequest = false;

  @override
  void initState() {
    super.initState();
    support.addListener(_onSupportChanged);
    unawaited(support.syncPending());
  }

  void _onSupportChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    support.removeListener(_onSupportChanged);
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = AppSpacing.of(context);

    return AdaptivePage(
      scrollable: true,
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The screen's NAME, large and on the canvas. The brand lockup that
          // used to sit here spent the first line of the screen on the
          // product's name instead of on the thing the shopkeeper came to do.
          ScreenTitle(
            title: l10n.supportTitle,
            padding: EdgeInsetsDirectional.only(
              top: spacing.sm,
              bottom: spacing.lg,
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: spacing.md),
            child: Text(
              l10n.supportUploadDisclosure,
              style: AppTypography.of(context).bodySmall?.copyWith(
                    color: AppColors.of(context).onSurfaceMuted,
                  ),
            ),
          ),
          if (BuildConfiguration.isConnected &&
              support.pendingSyncCount > 0) ...<Widget>[
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: EdgeInsets.only(bottom: spacing.md),
                child: SurfaceCard(
                  padding: EdgeInsets.all(spacing.md),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          support.uploadFailed
                              ? l10n.supportUploadFailed
                              : l10n.supportUploadPending,
                          style: AppTypography.of(context).bodySmall,
                        ),
                      ),
                      if (BuildConfiguration.isConnected)
                        TextButton(
                          onPressed: support.uploading
                              ? null
                              : () => unawaited(support.syncPending()),
                          child: Text(
                            support.uploading
                                ? l10n.supportUploadInProgress
                                : l10n.supportUploadRetry,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          // ---- Support tickets ----
          _SectionCard(
            title: l10n.supportTicketsSection,
            subtitle: l10n.supportTicketsSubtitle,
            icon: Icons.help_outline,
            children: <Widget>[
              _ItemList(
                items: support.tickets,
                emptyMessage: l10n.supportNoTickets,
                onResolve: (id) => support.resolveItem(_kSupportTickets, id),
              ),
              SizedBox(height: spacing.lg),
              _SubmitForm(
                label: l10n.supportFileTicketLabel,
                hint: l10n.supportTicketHint,
                submitLabel: l10n.supportFileTicketAction,
                submitting: _submittingTicket,
                onSubmit: (title, description) async {
                  setState(() => _submittingTicket = true);
                  await support.fileTicket(
                      title: title, description: description);
                  if (mounted) setState(() => _submittingTicket = false);
                },
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          // ---- Feature requests ----
          _SectionCard(
            title: l10n.supportFeatureRequestsSection,
            subtitle: l10n.supportFeatureRequestsSubtitle,
            icon: Icons.lightbulb_outline,
            children: <Widget>[
              _ItemList(
                items: support.requests,
                emptyMessage: l10n.supportNoRequests,
                onResolve: (id) => support.resolveItem(_kFeatureRequests, id),
              ),
              SizedBox(height: spacing.lg),
              _SubmitForm(
                label: l10n.supportFileRequestLabel,
                hint: l10n.supportRequestHint,
                submitLabel: l10n.supportFileRequestAction,
                submitting: _submittingRequest,
                onSubmit: (title, description) async {
                  setState(() => _submittingRequest = true);
                  await support.fileRequest(
                      title: title, description: description);
                  if (mounted) setState(() => _submittingRequest = false);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One section: a header, the list of items, and the form to add one.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final spacing = AppSpacing.of(context);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      clipContent: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: spacing.xl,
              end: spacing.md,
              top: spacing.sm,
              bottom: spacing.sm,
            ),
            child: Row(
              children: <Widget>[
                // The tonal badge that marks a section: a circle, so the eye
                // reads it as a marker and moves on to the words.
                IconBadge(icon: icon),
                SizedBox(width: spacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        style: AppTypography.of(context).titleMedium,
                      ),
                      SizedBox(height: spacing.xs),
                      Text(
                        subtitle,
                        style: AppTypography.of(context).bodySmall?.copyWith(
                              color: colors.onSurfaceMuted,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.outline),
          ...children,
        ],
      ),
    );
  }
}

/// A list of support items: each row is title, description, status chip.
class _ItemList extends StatelessWidget {
  const _ItemList({
    required this.items,
    required this.emptyMessage,
    required this.onResolve,
  });

  final List<SupportItem> items;
  final String emptyMessage;
  final ValueChanged<String> onResolve;

  @override
  Widget build(BuildContext context) {
    final spacing = AppSpacing.of(context);
    final colors = AppColors.of(context);

    if (items.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(spacing.xl),
        child: Row(
          children: <Widget>[
            Icon(Icons.info_outline, size: 20, color: colors.onSurfaceMuted),
            SizedBox(width: spacing.md),
            Expanded(
              child: Text(
                emptyMessage,
                style: AppTypography.of(context).bodyMedium?.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
              ),
            ),
          ],
        ),
      );
    }

    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, color: colors.outline));
      }
      rows.add(_ItemRow(item: items[i], onResolve: onResolve));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

/// One item row: title, description, status, resolve button.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.onResolve,
  });

  final SupportItem item;
  final ValueChanged<String> onResolve;

  StatusTone _tone(String status) => switch (status) {
        'open' => StatusTone.warning,
        'in_progress' => StatusTone.pending,
        'resolved' => StatusTone.success,
        _ => StatusTone.neutral,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final spacing = AppSpacing.of(context);
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);

    final bool resolved = item.status == 'resolved';

    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: spacing.xl,
        end: spacing.xl,
        top: spacing.md,
        bottom: spacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        item.title,
                        style: type.bodyMedium?.copyWith(
                          color: resolved ? colors.onSurfaceMuted : null,
                          decoration:
                              resolved ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    SizedBox(height: spacing.xs),
                    Text(
                      item.description,
                      style: type.bodySmall?.copyWith(
                        color: resolved ? colors.onSurfaceMuted : null,
                        decoration:
                            resolved ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: spacing.md),
              StatusChip(
                tone: _tone(item.status),
                text: item.status == 'resolved'
                    ? l10n.supportStatusResolved
                    : item.status == 'in_progress'
                        ? l10n.supportStatusInProgress
                        : l10n.supportStatusOpen,
              ),
            ],
          ),
          if (!resolved) ...<Widget>[
            SizedBox(height: spacing.md),
            Align(
              // Directional, so the action sits on the END side of the row in
              // every locale — a physically-right-aligned button is a button
              // in the wrong corner for half the world's readers.
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => onResolve(item.id),
                child: Text(l10n.supportMarkResolved),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A form with two fields and a submit button.
class _SubmitForm extends StatefulWidget {
  const _SubmitForm({
    required this.label,
    required this.hint,
    required this.submitLabel,
    required this.submitting,
    required this.onSubmit,
  });

  final String label;
  final String hint;
  final String submitLabel;
  final bool submitting;
  final Future<void> Function(String title, String description) onSubmit;

  @override
  State<_SubmitForm> createState() => _SubmitFormState();
}

class _SubmitFormState extends State<_SubmitForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spacing = AppSpacing.of(context);
    final l10n = AppLocalizations.of(context);

    return Form(
      key: _formKey,
      child: Padding(
        // The gutter the section's ROWS use.
        //
        // The form used to sit flush against the card's edges while the rows
        // above it were inset, so a form field touched the border of the card
        // it lived in — which is what made the section read as a card inside a
        // card. One inset for everything inside a card.
        padding: EdgeInsetsDirectional.fromSTEB(
          spacing.xl,
          spacing.lg,
          spacing.xl,
          spacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextFormField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: widget.hint,
                // No explicit outline. A boxed field inside a card is a second
                // rectangle drawn on the first; the app's own field style is
                // filled, and letting the theme answer keeps the support form
                // looking like the rest of the app.
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  // The LABEL, not the word "field". `validationFieldRequired`
                  // interpolates its argument straight into the sentence, so
                  // passing a field name printed "field is required" on the
                  // screen — the placeholder leaking through to the shop.
                  return l10n.validationFieldRequired(widget.label);
                }
                return null;
              },
              textInputAction: TextInputAction.next,
            ),
            SizedBox(height: spacing.md),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: l10n.supportDescriptionLabel,
                hintText: l10n.supportDescriptionHint,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return l10n.validationFieldRequired(
                    l10n.supportDescriptionLabel,
                  );
                }
                return null;
              },
              maxLines: 4,
              textInputAction: TextInputAction.done,
            ),
            SizedBox(height: spacing.lg),
            FilledButton(
              onPressed: widget.submitting ? null : _submit,
              child: widget.submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.submitLabel),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await widget.onSubmit(
      _titleController.text.trim(),
      _descriptionController.text.trim(),
    );
    _titleController.clear();
    _descriptionController.clear();
  }
}
