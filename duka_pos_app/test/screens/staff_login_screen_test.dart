import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:duka_pos/l10n/generated/app_localizations.dart';
import 'package:duka_pos/models/models.dart';
import 'package:duka_pos/screens/staff_login_screen.dart';
import 'package:duka_pos/services/backend_service.dart';
import 'package:duka_pos/services/account_access_revocation_service.dart';
import 'package:duka_pos/services/auth_service.dart';
import 'package:duka_pos/services/staff_credential_cache.dart';
import 'package:duka_pos/services/workspace_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextFormField;
import 'package:shared_preferences/shared_preferences.dart';

import '../support/harness.dart';

class _StaffAuthAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(<String, String>{'error': 'Invalid staff credentials'}),
      401,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _OfflineStaffAuthAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    throw DioException(
      requestOptions: options,
      error: StateError('offline'),
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final Map<String, String> secureStorage = <String, String>{};

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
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

  setUp(() async {
    secureStorage.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await WorkspaceService.register(
      workspaceKey: 'linked-shop',
      tenantId: 'main-shop-1234',
      shopName: 'Main shop',
    );
    await WorkspaceService.setActiveWorkspace('linked-shop');
  });

  testWidgets(
    'tries remote authentication for a synced staff row without a local PIN',
    (WidgetTester tester) async {
      tester.useDevice(Device.small);
      final adapter = _StaffAuthAdapter();
      BackendService.setHttpClientAdapterForTesting(adapter);
      addTearDown(() => BackendService.setHttpClientAdapterForTesting(null));

      await tester.pumpApp(
        home: StaffLoginScreen(
          staffLoader: () async => <Staff>[
            Staff(
              id: 7,
              remoteId: 'remote-staff-7',
              name: 'Amina',
              username: 'amina',
              pinHash: '',
              role: 'cashier',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(1), '  amina  ');
      await tester.enterText(find.byType(TextFormField).at(2), ' 1234 ');
      final AppLocalizations l10n =
          AppLocalizations.of(tester.element(find.byType(StaffLoginScreen)));
      final signInButton = find.text(l10n.loginSignInAction);
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      final staffRequests = adapter.requests
          .where(
              (request) => request.path.endsWith('/tenant/staff/authenticate'))
          .toList();
      expect(staffRequests, hasLength(1));
      expect(
        staffRequests.single.path,
        endsWith('/tenant/staff/authenticate'),
      );
      expect(
        staffRequests.single.headers['x-tenant-id'],
        'main-shop-1234',
      );
      final staffRequestData = Map<String, dynamic>.from(
        staffRequests.single.data as Map,
      );
      expect(staffRequestData, containsPair('username', 'amina'));
      expect(staffRequestData, containsPair('pin', '1234'));
      expect(staffRequestData['device_id'], isA<String>());
      expect((staffRequestData['device_id'] as String).trim(), isNotEmpty);
      expect(find.text(l10n.loginWrongCredentials), findsOneWidget);
      expect(find.text('Staff login diagnostics'), findsNothing);
      expect(find.textContaining('Invalid staff credentials'), findsNothing);
      expect(find.textContaining('HTTP 401'), findsNothing);
    },
  );

  testWidgets(
    'a server-revoked staff profile cannot reuse its cached local PIN',
    (WidgetTester tester) async {
      tester.useDevice(Device.small);
      final adapter = _StaffAuthAdapter();
      BackendService.setHttpClientAdapterForTesting(adapter);
      addTearDown(() async {
        BackendService.setHttpClientAdapterForTesting(null);
        await AccountAccessRevocationService.clearStaffRevocation(
          tenantId: 'main-shop-1234',
          staffId: 7,
        );
        await StaffCredentialCache.clearStaffCredentials(7);
      });

      AuthService.iterationsForTest = 10;
      addTearDown(() => AuthService.iterationsForTest = null);
      const pinHash =
          'pbkdf2\$v2\$sha256\$10\$1WgSJ3smm0q0ylcxcTEsdg==\$iyIg2ymq-aUwFH-CFMkZ4vyxM3wptsQ1CqZb1RSz-CI=';
      await StaffCredentialCache.storeOfflineLease(
        7,
        token: 'valid-offline-lease',
        expiresAt:
            DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
      );
      await tester.pumpApp(
        home: StaffLoginScreen(
          staffLoader: () async => <Staff>[
            Staff(
              id: 7,
              remoteId: 'remote-staff-7',
              name: 'Amina',
              username: 'amina',
              pinHash: pinHash,
              role: 'cashier',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(1), 'amina');
      await tester.enterText(find.byType(TextFormField).at(2), '1234');
      final AppLocalizations l10n =
          AppLocalizations.of(tester.element(find.byType(StaffLoginScreen)));
      final signInButton = find.text(l10n.loginSignInAction);
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(adapter.requests, hasLength(1));
      expect(find.text(l10n.loginAccountAccessRevoked), findsOneWidget);
      expect(
        await AccountAccessRevocationService.isStaffRevoked(
          tenantId: 'main-shop-1234',
          staffId: 7,
        ),
        isTrue,
      );

      BackendService.setHttpClientAdapterForTesting(_OfflineStaffAuthAdapter());
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.loginNetworkError), findsOneWidget);
    },
  );

  testWidgets(
    'linked staff without an offline lease cannot sign in while the server is unreachable',
    (WidgetTester tester) async {
      tester.useDevice(Device.small);
      BackendService.setHttpClientAdapterForTesting(_OfflineStaffAuthAdapter());
      addTearDown(() => BackendService.setHttpClientAdapterForTesting(null));

      AuthService.iterationsForTest = 10;
      addTearDown(() => AuthService.iterationsForTest = null);
      const pinHash =
          'pbkdf2\$v2\$sha256\$10\$1WgSJ3smm0q0ylcxcTEsdg==\$iyIg2ymq-aUwFH-CFMkZ4vyxM3wptsQ1CqZb1RSz-CI=';
      await tester.pumpApp(
        home: StaffLoginScreen(
          staffLoader: () async => <Staff>[
            Staff(
              id: 8,
              remoteId: 'remote-staff-8',
              name: 'Baraka',
              username: 'baraka',
              pinHash: pinHash,
              role: 'cashier',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(1), 'baraka');
      await tester.enterText(find.byType(TextFormField).at(2), '1234');
      final AppLocalizations l10n =
          AppLocalizations.of(tester.element(find.byType(StaffLoginScreen)));
      final signInButton = find.text(l10n.loginSignInAction);
      await tester.ensureVisible(signInButton);
      await tester.tap(signInButton);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.loginNetworkError), findsOneWidget);
    },
  );
}
