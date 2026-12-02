import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_service.dart';
import 'workspace_service.dart';

/// Offline credential cache for staff sign-in.
///
/// When the backend is unreachable, the till still has to let a known staff
/// member sign in. This cache stores a hashed version of the staff's PIN
/// keyed by their username, so the till can verify the PIN locally without
/// hitting the network.
///
/// The cache is populated on successful backend authentication and cleared
/// on sign-out. It is never the source of truth; it is only a fallback.
///
/// ## WHY THE KEY NAMES THE SHOP
///
/// Staff ids are PER SHOP. Shop A's cashier #1 and shop B's cashier #1 are
/// different people who happen to share a number, because each shop numbers
/// its own roster from one.
///
/// A key of the staff id alone therefore collided: the PIN cached for shop
/// A's cashier #1 was found again for shop B's cashier #1, and a till that
/// could not reach the server accepted one shop's PIN in another shop. The
/// key names the shop as well as the person, so a PIN belongs to the shop it
/// was set in and to nobody else.
class StaffCredentialCache {
  static const _storage = FlutterSecureStorage();
  static const _prefix = 'duka_staff_cred_';
  static const _sessionPrefix = 'duka_staff_session_';

  /// The keys this cache has written, so it can be emptied without enumerating
  /// the keystore.
  ///
  /// `readAll` is the natural way to find owned keys, and it is not implemented
  /// on every platform (it throws `MissingPluginException` under test). Keeping
  /// an index means `clearAll` deletes exactly what this cache wrote, works
  /// everywhere, and never has to guess at other apps' storage.
  static const _indexKey = '${_prefix}index';
  static const _sessionIndexKey = '${_sessionPrefix}index';
  static const _leasePrefix = 'duka_staff_lease_';
  static const _leaseIndexKey = '${_leasePrefix}index';
  static const _promptPrefix = 'duka_staff_pin_prompt_';

  /// The key for one staff member in one shop.
  ///
  /// The workspace key is part of it because staff ids are not unique across
  /// shops, and the workspace key is the part that says WHICH shop.
  static Future<String> _keyFor(int staffId) async {
    // The shop, when it can be read.
    //
    // It cannot always be: the preferences are a platform channel, and a
    // credential cache that REFUSES to store a PIN because a platform channel
    // is missing is a cache that never helps anybody. So the key falls back
    // to a single shop, and the cache is still a cache.
    String workspace = 'default';
    try {
      workspace = await WorkspaceService.activeWorkspaceKey();
    } catch (_) {
      // No preferences: the till has one shop as far as this can tell.
    }
    final String safe = workspace.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '$_prefix$safe#$staffId';
  }

  static Future<String> _sessionKeyFor(int staffId) async {
    final key = await _keyFor(staffId);
    return key.replaceFirst(_prefix, _sessionPrefix);
  }

  static Future<void> storeSessionToken(int staffId, String token) async {
    final key = await _sessionKeyFor(staffId);
    await _storage.write(key: key, value: token);
    await _indexSession(key);
  }

  static Future<String?> readSessionToken(int staffId) async =>
      _storage.read(key: await _sessionKeyFor(staffId));

  static Future<void> clearSessionAndOfflineLease(int staffId) async {
    await _storage.delete(key: await _sessionKeyFor(staffId));
    await _storage.delete(key: await _leaseKeyFor(staffId));
  }

  static Future<String> _leaseKeyFor(int staffId) async {
    final key = await _keyFor(staffId);
    return key.replaceFirst(_prefix, _leasePrefix);
  }

  static Future<void> storeOfflineLease(
    int staffId, {
    required String token,
    required String expiresAt,
  }) async {
    final key = await _leaseKeyFor(staffId);
    await _storage.write(
      key: key,
      value:
          jsonEncode(<String, dynamic>{'token': token, 'expiresAt': expiresAt}),
    );
    await _indexLease(key);
  }

  static Future<Map<String, dynamic>?> readOfflineLease(int staffId) async {
    final raw = await _storage.read(key: await _leaseKeyFor(staffId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final data = jsonDecode(raw);
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> pinPromptSeen(int staffId) async =>
      (await _storage.read(key: '$_promptPrefix${await _keyFor(staffId)}')) ==
      '1';

  static Future<void> markPinPromptSeen(int staffId) async => _storage.write(
      key: '$_promptPrefix${await _keyFor(staffId)}', value: '1');

  static Future<void> cacheStaffCredentials(
      int staffId, String username, String pin) async {
    final salt = _randomBytes(16);
    final hash = await AuthService.hashPin(pin);
    final payload = jsonEncode(<String, dynamic>{
      'staffId': staffId,
      'username': username,
      'hash': hash,
      'salt': base64Url.encode(salt),
    });
    final key = await _keyFor(staffId);
    await _storage.write(key: key, value: payload);
    await _index(key);
  }

  static Future<bool> verifyCachedPin(int staffId, String pin) async {
    final key = await _keyFor(staffId);
    final raw = await _storage.read(key: key);
    if (raw == null) return false;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final expected = data['hash'] as String;
      return await AuthService.verifyPin(pin, expected);
    } catch (_) {
      return false;
    }
  }

  /// Records [key] in the index, without duplicates.
  static Future<void> _index(String key) async {
    try {
      final raw = await _storage.read(key: _indexKey);
      final keys = raw == null || raw.isEmpty
          ? <String>{}
          : raw.split('\n').where((s) => s.isNotEmpty).toSet();
      if (keys.add(key)) {
        await _storage.write(key: _indexKey, value: keys.join('\n'));
      }
    } catch (_) {
      // The index is a convenience, not a credential. Failing to record it only
      // means `clearAll` may miss this entry — and `clearStaffCredentials`
      // still clears it directly, so it is never left behind on the paths that
      // matter (staff removal, account deletion).
    }
  }

  static Future<void> _indexSession(String key) async {
    try {
      final raw = await _storage.read(key: _sessionIndexKey);
      final keys = raw == null || raw.isEmpty
          ? <String>{}
          : raw.split('\n').where((s) => s.isNotEmpty).toSet();
      if (keys.add(key)) {
        await _storage.write(key: _sessionIndexKey, value: keys.join('\n'));
      }
    } catch (_) {}
  }

  static Future<void> _indexLease(String key) async {
    try {
      final raw = await _storage.read(key: _leaseIndexKey);
      final keys = raw == null || raw.isEmpty
          ? <String>{}
          : raw.split('\n').where((s) => s.isNotEmpty).toSet();
      if (keys.add(key)) {
        await _storage.write(key: _leaseIndexKey, value: keys.join('\n'));
      }
    } catch (_) {}
  }

  static Future<void> clearStaffCredentials(int staffId) async {
    await _storage.delete(key: await _keyFor(staffId));
    await _storage.delete(key: await _sessionKeyFor(staffId));
    await _storage.delete(key: await _leaseKeyFor(staffId));
  }

  static Future<void> clearAll() async {
    try {
      final raw = await _storage.read(key: _indexKey);
      final keys = raw == null || raw.isEmpty
          ? const <String>[]
          : raw.split('\n').where((s) => s.isNotEmpty);
      for (final key in keys) {
        await _storage.delete(key: key);
      }
      await _storage.delete(key: _indexKey);
      final sessionRaw = await _storage.read(key: _sessionIndexKey);
      final sessionKeys = sessionRaw == null || sessionRaw.isEmpty
          ? const <String>[]
          : sessionRaw.split('\n').where((s) => s.isNotEmpty);
      for (final key in sessionKeys) {
        await _storage.delete(key: key);
      }
      await _storage.delete(key: _sessionIndexKey);
      final leaseRaw = await _storage.read(key: _leaseIndexKey);
      final leaseKeys = leaseRaw == null || leaseRaw.isEmpty
          ? const <String>[]
          : leaseRaw.split('\n').where((s) => s.isNotEmpty);
      for (final key in leaseKeys) {
        await _storage.delete(key: key);
      }
      await _storage.delete(key: _leaseIndexKey);
    } catch (_) {
      // Swallowed, because this is called from `signOut`, and a sign-out that
      // threw would leave a caller holding a half-ended session — or, under
      // `unawaited`, an unhandled async error that takes the app down.
      //
      // Leaving stale cached credentials on a keystore refusal is not good, but
      // it is strictly better than the till refusing to sign anyone out.
    }
  }

  static List<int> _randomBytes(int length) {
    final rnd = Random.secure();
    return List<int>.generate(length, (_) => rnd.nextInt(256));
  }
}
