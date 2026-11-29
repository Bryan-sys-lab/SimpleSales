/// Telemetry: what the phone records about its own use, so the app can tell
/// when a till is idle, how often it is opened, and whether a shop is drifting
/// away.
///
/// Three rules, copied from [CrashLog]:
///
/// 1. IT NEVER BLOCKS. Recording an event happens after the fact and swallows
///    its own errors. A till that cannot sell must not be stalled by analytics.
/// 2. IT IS BOUNDED AND SELF-DELETING. The event list keeps its newest
///    [kMaxStoredEvents] rows and drops the rest on write, so a phone left on a
///    shelf cannot fill storage with telemetry.
/// 3. IT CARRIES NO SECRETS. Route names, feature names and timestamps only —
///    no PINs, no tokens, no sale amounts, no customer data.
///
/// ## What "idle" means here
///
/// A till is idle when no one has touched it for [kIdleWindow]. The
/// [IdleGuard] already signs the session out after that window; thi s service
/// records *when* the idle started and ended so churn analytics can tell a
/// shop that has gone quiet from one that is simply closed for the weekend.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'backend_service.dart';
import 'identity_service.dart';
import 'workspace_service.dart';
import 'build_configuration.dart';
import 'diagnostics_upload_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The most recent telemetry events are kept. Older ones are dropped on write,
/// so a phone left on a shelf cannot fill storage.
const int kMaxStoredEvents = 200;

/// A till is idle when no one has touched it for this long. Matches
/// [IdleGuard.kIdleTimeout] so the two services agree about what "idle" is.
const Duration kIdleWindow = Duration(minutes: 15);

/// The date a shop was last seen active, used by [ChurnAnalytics] for its
/// streak and churn-risk calculations.
const String _kLastActiveDate = 'telemetry_last_active_date';

/// Consecutive days the shop has been active, used for the Duolingo-style
/// streak.
const String _kStreakCount = 'telemetry_streak_count';

/// Total number of app opens (sessions) ever recorded.
const String _kTotalSessions = 'telemetry_total_sessions';

/// Whether the owner has allowed automatic updates (download + install when
/// the till is idle).
const String _kAutoUpdateEnabled = 'telemetry_auto_update_enabled';

/// The most recent telemetry events, as a JSON array of maps.
const String _kEvents = 'telemetry_events';
const String _kUploadedEventIds = 'telemetry_uploaded_event_ids';

String _newTelemetryId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32).toRadixString(16)}';

/// One recorded event: what happened, when, and where.
@immutable
class TelemetryEvent {
  const TelemetryEvent({
    required this.clientEventId,
    required this.name,
    required this.at,
    this.route,
    this.detail,
  });

  final String clientEventId;
  final String name;
  final DateTime at;
  final String? route;
  final String? detail;

  Map<String, Object?> toMap() => <String, Object?>{
        'clientEventId': clientEventId,
        'name': name,
        'at': at.toIso8601String(),
        if (route != null) 'route': route,
        if (detail != null) 'detail': detail,
      };

  static TelemetryEvent fromMap(Map<String, dynamic> m) => TelemetryEvent(
        clientEventId: m['clientEventId'] as String? ?? _newTelemetryId(),
        name: m['name'] as String,
        at: DateTime.tryParse(m['at'] as String? ?? '') ?? DateTime.now(),
        route: m['route'] as String?,
        detail: m['detail'] as String?,
      );
}

/// Owns recording telemetry and exposing the derived facts churn analytics
/// needs.
///
/// A `ChangeNotifier` so screens can watch it, and a singleton so any part of
/// the app can record an event without plumbing a dependency through
/// constructors.
class TelemetryService extends ChangeNotifier {
  /// Completes once persisted telemetry state has been loaded. Callers must
  /// await this before relying on `isIdle`, `events`, or any persisted value,
  /// otherwise events recorded during startup can be overwritten by stale
  /// persisted data.
  Future<void> get initialized => _initFuture;

  late final Future<void> _initFuture;

  TelemetryService() {
    _initFuture = _load();
  }

  /// The shared preferences instance, loaded lazily on first use.
  SharedPreferences? _prefs;

  /// Serializes event persistence so concurrent `record()` calls cannot
  /// interleave read-modify-write cycles against SharedPreferences.
  bool _persisting = false;
  Timer? _remoteSyncTimer;
  bool _remoteSyncing = false;
  final List<Future<void>> _pendingWrites = <Future<void>>[];

  DateTime? _lastActiveDate;
  DateTime? get lastActiveDate => _lastActiveDate;

  int _streakCount = 0;
  int get streakCount => _streakCount;

  int _totalSessions = 0;
  int get totalSessions => _totalSessions;

  bool _autoUpdateEnabled = false;
  bool get autoUpdateEnabled => _autoUpdateEnabled;

  /// The timestamp of the most recent *meaningful* user interaction.
  ///
  /// Updated only by real user actions (taps, sales, screen views) — never by
  /// telemetry markers such as `idle_start` or background pings. This is what
  /// `isIdle` is derived from, so a background heartbeat cannot reset the idle
  /// clock.
  DateTime? _lastUserActivityAt;
  DateTime? get lastUserActivityAt => _lastUserActivityAt;

  /// Whether the till is currently idle: no meaningful activity for [kIdleWindow].
  ///
  /// Derived from [lastUserActivityAt], not from the event log. The event list
  /// is newest-first, so reading `_events.last` (the oldest event) would report
  /// idleness based on stale history rather than the last actual activity.
  bool get isIdle {
    final last = _lastUserActivityAt;
    if (last == null) return false;
    return DateTime.now().difference(last) >= kIdleWindow;
  }

  /// The most recent events, newest first.
  final List<TelemetryEvent> _events = <TelemetryEvent>[];
  List<TelemetryEvent> get events => List.unmodifiable(_events);

  Future<SharedPreferences> get _prefsFuture =>
      _prefs != null ? Future.value(_prefs!) : SharedPreferences.getInstance();

  /// Record an event. Never throws: failures are swallowed so a till can keep
  /// selling even if telemetry cannot write.
  ///
  /// When [countsAsActivity] is true (the default for user-initiated events),
  /// the event updates [lastUserActivityAt], which drives `isIdle`. System
  /// markers such as `idle_start` and `app_close` pass `false` so a background
  /// heartbeat cannot reset the idle clock.
  ///
  /// The call awaits initialization first, so events recorded during startup
  /// are never overwritten by persisted stale events.
  void record({
    required String name,
    DateTime? at,
    String? route,
    String? detail,
    bool countsAsActivity = true,
  }) {
    // ignore: unawaited_futures
    _initFuture.then((_) {
      final event = TelemetryEvent(
        clientEventId: _newTelemetryId(),
        name: name,
        at: at ?? DateTime.now(),
        route: route,
        detail: detail,
      );
      _events.insert(0, event);
      if (_events.length > kMaxStoredEvents) {
        _events.removeRange(kMaxStoredEvents, _events.length);
      }
      if (countsAsActivity) {
        _lastUserActivityAt = event.at;
        _maybeUpdateActivity();
      }
      notifyListeners();
      // ignore: unawaited_futures
      _persistEventSerial(event);
      _scheduleRemoteSync();
    });
  }

  /// Reports only a fixed sync-domain token and its outcome. Failure messages
  /// and business payloads are intentionally excluded from telemetry.
  void recordOwnerSyncResult(String domain, {required bool succeeded}) {
    if (!RegExp(r'^[a-z][a-z0-9_]{0,59}$').hasMatch(domain)) {
      debugPrint('Owner sync telemetry skipped for an invalid domain token.');
      return;
    }
    record(
      name: succeeded ? 'owner_sync_success' : 'owner_sync_failure',
      route: '/sync/$domain',
      countsAsActivity: false,
    );
  }

  /// Record that the app was opened (a new session began).
  void recordAppOpen({String? route}) {
    // Load persisted counters first so startup cannot overwrite this session.
    // ignore: unawaited_futures
    _initFuture.then((_) {
      _totalSessions++;
      // ignore: unawaited_futures
      _persistInt(_kTotalSessions, _totalSessions);
      record(name: 'app_open', route: route);
      // ignore: unawaited_futures
      syncChurnSnapshot();
    });
  }

  /// Record that the app was closed or backgrounded.
  void recordAppClose({String? route}) {
    record(name: 'app_close', route: route, countsAsActivity: false);
  }

  /// Record that a screen was viewed.
  void recordScreenView(String route) {
    record(name: 'screen_view', route: route);
  }

  /// Record that a feature was used (a button tapped, a form submitted).
  void recordFeatureUse(String feature, {String? detail}) {
    record(
      name: 'feature_use',
      detail: '$feature${detail != null ? ': $detail' : ''}',
    );
  }

  /// Record that a sale was recorded. This counts as activity for idle
  /// purposes even if no pointer event fired (a barcode scanner rings up a
  /// sale without a tap).
  void recordSaleRecorded() {
    record(name: 'sale_recorded');
  }

  /// Record that the till went idle (no activity for [kIdleWindow]).
  void recordIdleStart() {
    record(name: 'idle_start', countsAsActivity: false);
  }

  /// Record that the till became active again after being idle.
  void recordIdleEnd() {
    record(name: 'idle_end', countsAsActivity: false);
  }

  /// Whether the owner has allowed automatic updates.
  set autoUpdateEnabled(bool value) {
    if (_autoUpdateEnabled == value) return;
    _autoUpdateEnabled = value;
    // ignore: unawaited_futures
    _persistBool(_kAutoUpdateEnabled, value);
    notifyListeners();
  }

  Future<void> _load() async {
    final prefs = await _prefsFuture;
    _prefs = prefs;
    _lastActiveDate = _parseDate(prefs.getString(_kLastActiveDate));
    _streakCount = prefs.getInt(_kStreakCount) ?? 0;
    _totalSessions = prefs.getInt(_kTotalSessions) ?? 0;
    _autoUpdateEnabled = prefs.getBool(_kAutoUpdateEnabled) ?? false;

    final raw = prefs.getStringList(_kEvents) ?? <String>[];
    for (final encoded in raw) {
      try {
        _events.add(TelemetryEvent.fromMap(
            jsonDecode(encoded) as Map<String, dynamic>));
      } on Object {
        // A corrupt event is skipped, not fatal.
      }
    }
    notifyListeners();
    _scheduleRemoteSync();
  }

  void _scheduleRemoteSync({Duration delay = const Duration(seconds: 4)}) {
    if (!BuildConfiguration.isConnected || _remoteSyncTimer != null) return;
    _remoteSyncTimer = Timer(delay, () {
      _remoteSyncTimer = null;
      // ignore: unawaited_futures
      _flushRemoteEvents();
    });
  }

  Future<void> _flushRemoteEvents() async {
    if (_remoteSyncing || !BuildConfiguration.isConnected || _events.isEmpty) {
      return;
    }
    _remoteSyncing = true;
    try {
      final token = await IdentityService.accessToken;
      final tenantId = await WorkspaceService.activeTenantId();
      if (token == null ||
          token.isEmpty ||
          tenantId == null ||
          tenantId.isEmpty) {
        _scheduleRemoteSync(delay: const Duration(seconds: 30));
        return;
      }
      final prefs = await _prefsFuture;
      final uploaded =
          (prefs.getStringList(_kUploadedEventIds) ?? <String>[]).toSet();
      final pending = _events.reversed
          .where((event) => !uploaded.contains(event.clientEventId))
          .take(50)
          .toList();
      if (pending.isEmpty) return;
      final deviceId = await DiagnosticsUploadService.instance.deviceId;
      await BackendService.postTelemetryEvents(pending.map((event) {
        final rawRoute = event.route;
        final route = rawRoute == null ? null : Uri.tryParse(rawRoute)?.path;
        return <String, dynamic>{
          'clientEventId': event.clientEventId,
          'deviceId': deviceId,
          'name': event.name,
          'at': event.at.toUtc().toIso8601String(),
          if (route != null && route.isNotEmpty) 'route': route,
          // Local details can contain user-entered titles; never upload them.
        };
      }).toList());
      uploaded.addAll(pending.map((event) => event.clientEventId));
      final currentIds = _events.map((event) => event.clientEventId).toSet();
      uploaded.removeWhere((id) => !currentIds.contains(id));
      await prefs.setStringList(_kUploadedEventIds, uploaded.toList());
      if (_events.any((event) => !uploaded.contains(event.clientEventId))) {
        _scheduleRemoteSync();
      }
    } catch (_) {
      // Session telemetry is best-effort. It must never affect checkout or app startup.
      _remoteSyncTimer ??= Timer(const Duration(seconds: 30), () {
        _remoteSyncTimer = null;
        // ignore: unawaited_futures
        _flushRemoteEvents();
      });
    } finally {
      _remoteSyncing = false;
    }
  }

  Future<void> _persistEventSerial(TelemetryEvent event) async {
    if (_persisting) {
      // A write is already in flight; queue this one to run after it.
      final completer = Completer<void>();
      _pendingWrites.add(completer.future
          .then((_) => _doPersistEvent(event))
          .then((_) => completer.complete()));
      return;
    }
    _persisting = true;
    try {
      await _doPersistEvent(event);
      // Drain any queued writes sequentially.
      while (_pendingWrites.isNotEmpty) {
        final next = _pendingWrites.removeAt(0);
        await next;
      }
    } finally {
      _persisting = false;
    }
  }

  Future<void> _doPersistEvent(TelemetryEvent event) async {
    final prefs = await _prefsFuture;
    final existing = prefs.getStringList(_kEvents) ?? <String>[];
    final encoded = <String>[jsonEncode(event.toMap())];
    encoded.addAll(existing.take(kMaxStoredEvents - 1));
    await prefs.setStringList(_kEvents, encoded);
  }

  Future<void> _persistInt(String key, int value) async {
    final prefs = await _prefsFuture;
    await prefs.setInt(key, value);
  }

  Future<void> _persistBool(String key, bool value) async {
    final prefs = await _prefsFuture;
    await prefs.setBool(key, value);
  }

  @override
  void dispose() {
    _remoteSyncTimer?.cancel();
    super.dispose();
  }

  /// Recalculate streak and last-active date from the recorded events, and
  /// persist them. Called whenever an event is written.
  Future<void> _maybeUpdateActivity() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // The last active date is the date of the most recent event.
    final last = _events.isNotEmpty ? _events.first.at : null;
    if (last != null) {
      final lastDate = DateTime(last.year, last.month, last.day);
      if (_lastActiveDate == null || lastDate.isAfter(_lastActiveDate!)) {
        _lastActiveDate = lastDate;
        await _persistString(_kLastActiveDate, last.toIso8601String());
      }
    }

    // Streak: consecutive days with at least one event. If the last event was
    // today or yesterday, the streak continues; otherwise it resets to 1.
    if (_lastActiveDate != null) {
      final diff = today.difference(_lastActiveDate!).inDays;
      if (diff <= 1) {
        _streakCount = diff == 0 ? _streakCount : _streakCount + 1;
      } else {
        _streakCount = 1;
      }
      await _persistInt(_kStreakCount, _streakCount);
    }
    notifyListeners();
  }

  Future<void> _persistString(String key, String value) async {
    final prefs = await _prefsFuture;
    await prefs.setString(key, value);
  }

  /// Compute a churn snapshot from local telemetry and push it to the backend
  /// so the admin panel can surface drop reasons. Never throws.
  Future<void> syncChurnSnapshot() async {
    try {
      final token = await IdentityService.accessToken;
      final tenantId = await WorkspaceService.activeTenantId();
      if (token == null || tenantId == null) return;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final lastActive = _lastActiveDate;
      final daysSince =
          lastActive == null ? 0 : today.difference(lastActive).inDays;
      final streak = _streakCount;
      final sessions = _totalSessions;

      // Risk heuristic: based on days since last active + streak.
      String risk = 'none';
      double score = 0.0;
      if (daysSince >= 14) {
        risk = 'high';
        score = 0.9;
      } else if (daysSince >= 7) {
        risk = 'medium';
        score = 0.6;
      } else if (daysSince >= 3) {
        risk = 'low';
        score = 0.3;
      }

      await BackendService.postChurnSnapshot(
        token: token,
        tenantId: tenantId,
        deviceId: 'till',
        date: today,
        streakDays: streak,
        daysSinceLastActive: daysSince,
        totalSessions: sessions,
        risk: risk,
        score: score,
      );
    } catch (e) {
      debugPrint('Churn sync failed: $e');
    }
  }

  DateTime? _parseDate(String? value) {
    if (value == null) return null;
    return DateTime.tryParse(value);
  }
}

/// The singleton. Every part of the app that records telemetry uses this one
/// instance so events are never split across two stores.
final TelemetryService telemetry = TelemetryService();
