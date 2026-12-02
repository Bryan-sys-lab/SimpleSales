import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/models/audit_log.dart';
import 'package:duka_pos/services/backend_service.dart';
import 'package:duka_pos/services/security_event_upload_service.dart';
import 'package:duka_pos/services/workspace_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _SecurityUploadAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];
  bool acknowledgeEvents = true;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = options.data;
    final events = body is Map ? body['events'] : null;
    final acceptedIds = acknowledgeEvents && events is List
        ? events
            .whereType<Map>()
            .map((event) => event['clientEventId'])
            .whereType<String>()
            .toList()
        : <String>[];
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{
        'acceptedClientEventIds': acceptedIds,
      }),
      options.path.endsWith('/ready') ? 200 : 201,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final secureStorage = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        final args = (call.arguments as Map?) ?? const {};
        final key = args['key'] as String?;
        switch (call.method) {
          case 'read':
            return key == null ? null : secureStorage[key];
          case 'write':
            final value = args['value'] as String?;
            if (key != null && value != null) secureStorage[key] = value;
            return null;
          case 'delete':
            if (key != null) secureStorage.remove(key);
            return null;
          default:
            return null;
        }
      },
    );
  });

  late DatabaseHelper database;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    DatabaseHelper.resetForTests();
    database = await DatabaseHelper.openInMemoryForTests();
    await WorkspaceService.register(
      workspaceKey: 'security-upload-shop',
      tenantId: 'tenant-security-1',
      shopName: 'Security upload shop',
    );
    await WorkspaceService.setActiveWorkspace('security-upload-shop');
  });

  test('uploads only client-reported events and advances after acknowledgement',
      () async {
    final adapter = _SecurityUploadAdapter();
    BackendService.setHttpClientAdapterForTesting(adapter);
    addTearDown(() => BackendService.setHttpClientAdapterForTesting(null));

    await database.recordAudit(AuditLogEntry(
      action: AuditAction.staffLoginDenied,
      entity: AuditEntity.staff,
      actorName: 'Private staff name',
      detail: 'Client-reported: backend unavailable during sign-in',
      createdAt: '2026-12-02T10:00:00.000Z',
    ));
    await database.recordAudit(AuditLogEntry(
      action: AuditAction.staffLoginSucceeded,
      entity: AuditEntity.staff,
      actorName: 'Private staff name',
      createdAt: '2026-12-02T10:01:00.000Z',
    ));

    final service = SecurityEventUploadService.instance;
    await service.uploadPending(
      tenantId: 'tenant-security-1',
      staffSessionToken: 'staff-session-token',
    );

    final uploadRequests = adapter.requests
        .where((request) => request.path.endsWith('/tenant/security-events'))
        .toList();
    expect(uploadRequests, hasLength(1));
    final request = uploadRequests.single;
    expect(request.headers['Authorization'], 'Bearer staff-session-token');
    expect(request.headers['x-tenant-id'], 'tenant-security-1');
    final body = Map<String, dynamic>.from(request.data as Map);
    expect(body['events'], hasLength(1));
    expect(
      (body['events'] as List).single['eventType'],
      'staff_login_denied',
    );
    expect(jsonEncode(body), isNot(contains('Private staff name')));
    expect(jsonEncode(body), isNot(contains('actorId')));

    await service.uploadPending(
      tenantId: 'tenant-security-1',
      staffSessionToken: 'staff-session-token',
    );
    expect(
      adapter.requests
          .where((request) => request.path.endsWith('/tenant/security-events'))
          .length,
      1,
    );
  });

  test('does not advance the cursor when the server omits an acknowledgement',
      () async {
    final adapter = _SecurityUploadAdapter()..acknowledgeEvents = false;
    BackendService.setHttpClientAdapterForTesting(adapter);
    addTearDown(() => BackendService.setHttpClientAdapterForTesting(null));

    await database.recordAudit(AuditLogEntry(
      action: AuditAction.staffLoginLocked,
      entity: AuditEntity.staff,
      actorName: 'Private staff name',
      detail: 'Client-reported: local sign-in lockout',
      createdAt: '2026-12-02T10:00:00.000Z',
    ));

    final service = SecurityEventUploadService.instance;
    Future<void> upload() => service.uploadPending(
          tenantId: 'tenant-security-1',
          staffSessionToken: 'staff-session-token',
        );
    await expectLater(upload(), throwsStateError);

    adapter.acknowledgeEvents = true;
    await upload();
    expect(
      adapter.requests
          .where((request) => request.path.endsWith('/tenant/security-events'))
          .length,
      2,
    );
  });
}
