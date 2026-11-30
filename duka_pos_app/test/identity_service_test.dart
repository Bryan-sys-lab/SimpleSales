import 'dart:convert';

import 'package:duka_pos/services/identity_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' show Response;
import 'package:http/testing.dart';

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

  setUp(() => secureStorage.clear());
  tearDown(() {
    IdentityService.setHttpClientForTesting(null);
  });

  test('refreshes an online app session before its access token expires',
      () async {
    final requests = <Uri>[];
    IdentityService.setHttpClientForTesting(MockClient((request) async {
      requests.add(request.url);
      if (request.url.path.endsWith('/health')) {
        return Response('', 200);
      }
      if (request.url.path.endsWith('/auth/refresh')) {
        return Response(
          jsonEncode(<String, Object>{
            'access_token': 'refreshed-access',
            'refresh_token': 'rotated-refresh',
            'expires_in_seconds': 12 * 60 * 60,
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return Response('', 404);
    }));

    final storage = const FlutterSecureStorage();
    final now = DateTime.now();
    await storage.write(key: 'refresh_token', value: 'current-refresh');
    await storage.write(
      key: 'token_expiry',
      value: now.add(const Duration(hours: 5)).toIso8601String(),
    );

    await IdentityService.refreshIfNeeded(now: now);

    expect(requests, hasLength(2));
    expect(requests.first.path, endsWith('/health'));
    expect(requests.last.path, endsWith('/auth/refresh'));
    expect(await storage.read(key: 'access_token'), 'refreshed-access');
    expect(await storage.read(key: 'refresh_token'), 'rotated-refresh');
  });

  test('does not refresh a session with more than six hours remaining',
      () async {
    final requests = <Uri>[];
    IdentityService.setHttpClientForTesting(MockClient((request) async {
      requests.add(request.url);
      return Response('', 200);
    }));
    final storage = const FlutterSecureStorage();
    final now = DateTime.now();
    await storage.write(key: 'refresh_token', value: 'current-refresh');
    await storage.write(
      key: 'token_expiry',
      value: now.add(const Duration(hours: 7)).toIso8601String(),
    );

    await IdentityService.refreshIfNeeded(now: now);

    expect(requests, isEmpty);
  });
}
