import 'package:shared_preferences/shared_preferences.dart';

import '../db/database_helper.dart';
import '../models/audit_log.dart';
import 'backend_service.dart';
import 'workspace_service.dart';

class SecurityEventUploadService {
  SecurityEventUploadService._();

  static final SecurityEventUploadService instance =
      SecurityEventUploadService._();
  static const int _batchSize = 50;
  static const int _auditLogLimit = 5000;
  static final Set<String> _uploadingWorkspaces = <String>{};

  Future<void> uploadPending({
    required String tenantId,
    required String staffSessionToken,
  }) async {
    final workspaceKey = await WorkspaceService.activeWorkspaceKey();
    if (!_uploadingWorkspaces.add(workspaceKey)) return;

    try {
      final preferences = await SharedPreferences.getInstance();
      final cursorKey =
          'client_security_events_cursor_${Uri.encodeComponent(workspaceKey)}';
      var cursor = preferences.getInt(cursorKey) ?? 0;
      final deviceId = await BackendService.syncDeviceId;

      while (true) {
        final rows = await DatabaseHelper.instance.auditLog(
          const AuditLogQuery(
            actions: <AuditAction>[
              AuditAction.staffLoginSucceeded,
              AuditAction.staffLoginDenied,
              AuditAction.staffLoginLocked,
            ],
            limit: _auditLogLimit,
          ),
        );
        if (rows.any((event) => event.id == null)) {
          throw StateError('Persisted security event is missing its ID');
        }
        final pending = rows.where((event) => (event.id ?? 0) > cursor).toList()
          ..sort((left, right) => left.id!.compareTo(right.id!));
        if (pending.isEmpty) return;

        final reportable = pending
            .where(
                (event) => event.detail?.startsWith('Client-reported:') == true)
            .toList();
        if (reportable.isEmpty) {
          await _saveCursor(preferences, cursorKey, pending.last.id!);
          return;
        }

        final batch = reportable.take(_batchSize).toList();
        final events = batch.map((event) {
          return <String, dynamic>{
            'clientEventId': '$deviceId:${event.id}',
            'eventType': event.action.wire,
            'occurredAt':
                DateTime.parse(event.createdAt).toUtc().toIso8601String(),
          };
        }).toList();
        final accepted = await BackendService.postClientSecurityEvents(
          tenantId: tenantId,
          staffSessionToken: staffSessionToken,
          deviceId: deviceId,
          events: events,
        );
        final expected =
            events.map((event) => event['clientEventId'] as String).toSet();
        if (!accepted.containsAll(expected)) {
          throw StateError(
              'Security event upload did not acknowledge the complete batch');
        }

        cursor = batch.last.id!;
        await _saveCursor(preferences, cursorKey, cursor);
      }
    } finally {
      _uploadingWorkspaces.remove(workspaceKey);
    }
  }

  Future<void> _saveCursor(
    SharedPreferences preferences,
    String key,
    int value,
  ) async {
    if (!await preferences.setInt(key, value)) {
      throw StateError('Could not persist the security event upload cursor');
    }
  }
}
