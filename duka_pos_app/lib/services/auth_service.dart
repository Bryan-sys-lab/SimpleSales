import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart' show Hmac, Pbkdf2, SecretKey;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'workspace_service.dart';

/// Arguments for a PBKDF2-HMAC-SHA256 derivation, sent to a background isolate.
///
/// Plain data only: the PIN, its salt and the work factor. Nothing here needs a
/// platform channel, which is what makes it safe to hand to [compute].
@immutable
class Pbkdf2Request {
  const Pbkdf2Request(this.pin, this.salt, this.iterations, this.bits);
  final String pin;
  final List<int> salt;
  final int iterations;
  final int bits;
}

/// The CPU-bound half of PIN derivation, run off the UI isolate.
///
/// `Pbkdf2` is synchronous inside its iteration loop, so at 120,000 iterations
/// it produces roughly 60 long synchronous chunks (the implementation only
/// yields every 2,000 iterations). Keeping that off the frame loop is what
/// stops the login and PIN-reset screens freezing on a budget phone.
Future<List<int>> derivePbkdf2Key(Pbkdf2Request request) async {
  final kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: request.iterations,
    bits: request.bits,
  );
  final key = await kdf.deriveKey(
    secretKey: SecretKey(utf8.encode(request.pin)),
    nonce: request.salt,
  );
  return key.extractBytes();
}

/// PIN credentials and brute-force throttling for the till.
///
/// PINs are short numeric secrets (V2 creates 6-digit staff PINs; legacy 4-digit
/// PINs remain login-compatible during migration), so the keyspace is small. A
/// plain fast hash therefore hands a stolen database straight to an attacker,
/// which is why PINs are derived with PBKDF2-HMAC-SHA256 over a per-user random
/// salt. The stored value is self-describing
/// (`pbkdf2$v2$sha256$<iterations>$<salt>$<key>` for V2, with legacy formats
/// still verifiable during migration), so verification needs no side channel.
///
/// Lockout state is persisted rather than held in memory: an in-memory counter
/// dies with the process, and force-stopping a till app is trivial, which
/// would make the throttle meaningless.
class AuthService {
  static const _storage = FlutterSecureStorage();
  static const _legacySaltKey = 'duka_pos_pin_salt';
  static const _lockoutPrefix = 'duka_pin_lockout_v2_';

  /// Storage key for the till-wide throttle.
  ///
  /// Intentionally outside the [_lockoutPrefix] namespace. A per-user key is
  /// `$_lockoutPrefix<staff name>`, and a staff name is arbitrary user input,
  /// so any key shaped like a name risks colliding with this one and letting a
  /// shop's throttle double as one cashier's lockout record.
  static const _tillThrottleKey = 'duka_till_pin_throttle_v2';

  /// V2: PBKDF2-HMAC-SHA256. Workers WebCrypto/node:crypto caps PBKDF2 at 100k iterations;
  /// use the platform maximum and keep the versioned format for future increases.
  static const int defaultIterations = 100000;
  static const int legacyIterations = 120000;
  static const int v2Iterations = 100000;
  static const String v2Format = 'v2-pbkdf2-sha256';
  static const String legacyFormat = 'legacy-pbkdf2';

  /// Test-only override for repeated destructive-flow setup. Production never
  /// sets this, so shipped PIN hashes keep the configured work factor.
  @visibleForTesting
  static int? iterationsForTest;

  static final _kdfHmac = Hmac.sha256();

  static Pbkdf2 _kdfFor(int iterations, {int bits = 256}) => Pbkdf2(
        macAlgorithm: _kdfHmac,
        iterations: iterations,
        bits: bits,
      );

  /// The configured default KDF. Held as an instance so there is exactly one
  /// definition of the current work factor, and used for the inline path
  /// [derivePbkdf2Key] cannot take.
  static final Pbkdf2 _kdf = _kdfFor(defaultIterations);

  static const String _prefix = 'pbkdf2';
  static const String _v2Version = 'v2';
  static const String _v2Prf = 'sha256';

  /// Hashes [pin] for storage in the `owner`/`staff` `pin_hash` column.
  ///
  /// Emits V2 format: `pbkdf2$v2$sha256$<iterations>$<salt>$<key>`.
  /// [userKey] identifies *whose* credential is being (re)derived and is
  /// deliberately not used to build the salt: the salt is random per
  /// derivation, so re-hashing the same PIN never collides and the stored value
  /// carries no correlation between shops.
  static Future<String> hashPin(String pin, {int? userKey}) async {
    final salt = _randomBytes(16);
    final iterations = iterationsForTest ?? defaultIterations;
    final derived =
        await _deriveInBackground(Pbkdf2Request(pin, salt, iterations, 256));
    return '$_prefix\$$_v2Version\$$_v2Prf\$$iterations\$${base64UrlEncode(salt)}\$${base64UrlEncode(derived)}';
  }

  /// Verifies [pin] against a stored hash, accepting V2 PBKDF2
  /// (`pbkdf2$v2$sha256$...`), legacy PBKDF2 (`pbkdf2$<iter>$...`), and the
  /// legacy salted single-round SHA-256 used before v2.
  static Future<bool> verifyPin(String pin, String storedHash) async {
    if (storedHash.startsWith('$_prefix\$')) {
      final parts = storedHash.split('\$');
      if (parts.length == 6 && parts[1] == _v2Version && parts[2] == _v2Prf) {
        final iterations = int.tryParse(parts[3]);
        final minimumIterations = iterationsForTest ?? defaultIterations;
        if (iterations == null ||
            iterations < minimumIterations ||
            iterations > maxStoredIterations) {
          return false;
        }
        final List<int> salt;
        final List<int> expected;
        try {
          salt = base64Url.decode(parts[4]);
          expected = base64Url.decode(parts[5]);
        } catch (_) {
          return false;
        }
        if (salt.isEmpty || expected.length < 16 || expected.length > 64) {
          return false;
        }
        final derived = await _deriveInBackground(
            Pbkdf2Request(pin, salt, iterations, expected.length * 8));
        return _constantTimeEquals(derived, expected);
      }
      if (parts.length == 4) {
        final iterations = int.tryParse(parts[1]);
        final minimumIterations = iterationsForTest ?? defaultIterations;
        // Bounded: the count is read from the stored hash, and a tampered row
        // with a huge one would otherwise freeze the sign-in screen.
        if (iterations == null ||
            iterations < minimumIterations ||
            iterations > maxStoredIterations) {
          return false;
        }
        final List<int> salt;
        final List<int> expected;
        try {
          salt = base64Url.decode(parts[2]);
          expected = base64Url.decode(parts[3]);
        } catch (_) {
          return false;
        }
        final derived = await _deriveInBackground(
            Pbkdf2Request(pin, salt, iterations, expected.length * 8));
        return _constantTimeEquals(derived, expected);
      }
      return false;
    }
    // Constant-time for the legacy path too. A plain `==` on the hex digest
    // short-circuits on the first differing character, which leaks how much of
    // a guess was correct; comparing the raw bytes keeps every legacy check as
    // opaque as the PBKDF2 one.
    return _constantTimeEquals(
        utf8.encode(await _legacyHash(pin)), utf8.encode(storedHash));
  }

  /// Derives on a background isolate when one is available.
  ///
  /// `compute` needs a live Flutter binding, which is absent in pure-Dart unit
  /// tests and on web; falling back to the configured [_kdf] keeps
  /// [verifyPin] usable anywhere and changes nothing about the result.
  static Future<List<int>> _deriveInBackground(Pbkdf2Request request) async {
    Future<List<int>> inline() async {
      if (request.iterations == defaultIterations && request.bits == 256) {
        final key = await _kdf.deriveKey(
            secretKey: SecretKey(utf8.encode(request.pin)),
            nonce: request.salt);
        return key.extractBytes();
      }
      return derivePbkdf2Key(request);
    }

    if (kIsWeb) return inline();
    try {
      return await compute(derivePbkdf2Key, request, debugLabel: 'duka-pbkdf2');
    } catch (_) {
      return inline();
    }
  }

  /// True when a stored hash still uses a legacy or outdated format and should
  /// be re-derived with the current V2 parameters on the next successful sign-in.
  static bool needsUpgrade(String storedHash) {
    if (!storedHash.startsWith('$_prefix\$')) return true;
    final parts = storedHash.split('\$');
    if (parts.length != 6 || parts[1] != _v2Version || parts[2] != _v2Prf) {
      return true;
    }
    final iterations = int.tryParse(parts[3]);
    final target = iterationsForTest ?? defaultIterations;
    return iterations == null || iterations < target;
  }

  static List<int> _randomBytes(int length) {
    final rnd = Random.secure();
    return List<int>.generate(length, (_) => rnd.nextInt(256));
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  // ---------------- Legacy v1 compatibility ----------------

  static String? _cachedLegacySalt;

  static Future<String> _legacySalt() async {
    if (_cachedLegacySalt != null) return _cachedLegacySalt!;
    var salt = await _storage.read(key: _legacySaltKey);
    salt ??= base64UrlEncode(_randomBytes(32));
    await _storage.write(key: _legacySaltKey, value: salt);
    _cachedLegacySalt = salt;
    return salt;
  }

  static Future<String> _legacyHash(String pin) async {
    final salt = await _legacySalt();
    return sha256.convert(utf8.encode('$salt:$pin')).toString();
  }

  // ---------------- Persisted lockout ----------------

  /// The lockout key for the owner's own PIN.
  ///
  /// The same literal the login pad uses for its owner entry, so a wrong PIN
  /// typed on the login pad, in the verify-identity dialog, and in the
  /// delete-account dialog all count against ONE budget. Three copies of this
  /// string — which is what existed before — is how a path ends up with its own
  /// private attempt allowance, and a PIN that can be guessed 10,000 times on
  /// one screen is not a PIN.
  static const ownerLockoutKey = '__owner__';

  static const int maxAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 30);
  static const Duration maxLockoutDuration = Duration(minutes: 30);

  /// The most PBKDF2 iterations a stored hash may ask for. Well above the
  /// 120,000 used for PINs and the 600,000 used for portable backups.
  static const int maxStoredIterations = 2000000;

  /// A clock that only moves forward while this process runs.
  ///
  /// The lockout is stored against the wall clock so it survives a restart, but
  /// the wall clock can be set forward to skip the wait. Within one run this
  /// stopwatch is checked as well, so changing the date no longer ends a
  /// lockout early. (Across a restart only the wall clock is available.)
  static final Stopwatch _clock = Stopwatch()..start();
  static final Map<String, Duration> _lastFailureAt = <String, Duration>{};

  static Future<bool> isLockedOut(String userKey) async =>
      (await lockoutRemaining(userKey)) != null;

  /// The storage key for one person's failed attempts IN ONE SHOP.
  ///
  /// The shop is part of the key because the same person can be an owner of
  /// two shops on one phone, and because the owner key — `'__owner__'` — is
  /// the same literal in every shop. Without the shop in the key, five wrong
  /// PINs at shop A locked the owner out of shop B, which is one shop's
  /// mistake refusing another shop's till.
  ///
  /// The till-wide throttle is deliberately NOT scoped this way: it is about
  /// somebody with the handset in their hands, and that is the same physical
  /// risk whichever shop the phone is opened on.
  static Future<String> _lockoutKeyFor(String userKey) async {
    // The shop, when it can be read.
    //
    // It cannot always be: the preferences are a platform channel, and a
    // lockout that REFUSES to be written because a platform channel is
    // missing is a lockout that does not lock anybody out. So the key falls
    // back to a single shop, and the lockout is still a lockout.
    String workspace = 'default';
    try {
      workspace = await WorkspaceService.activeWorkspaceKey();
    } catch (_) {
      // No preferences: the till has one shop as far as this can tell.
    }
    final String safe = workspace.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return '$_lockoutPrefix$safe#$userKey';
  }

  /// True when *any* sign-in attempt is currently refused, regardless of which
  /// user was selected.
  ///
  /// Per-user lockout on its own is not a real defence on a shared till: the
  /// PIN pad asks who is signing in *before* the PIN is entered, so an attacker
  /// with physical access simply spreads attempts across the roster — five
  /// tries each against Alice, then Bob, then Carol — and never trips any one
  /// user's limit. With a small numeric PIN keyspace that turns the space
  /// into a handful of tries per person per cycle, repeating indefinitely.
  ///
  /// This counts every failure no matter which user was chosen, so the whole
  /// till throttles together.
  static Future<bool> isTillLockedOut() async =>
      (await tillLockoutRemaining()) != null;

  static Future<Duration?> tillLockoutRemaining() async =>
      _remainingFor(await _readRecord(_tillThrottleKey), _tillThrottleKey);

  /// How much longer sign-in stays refused for [record], or null when it is not.
  ///
  /// The longer of the wall-clock and in-process answers wins, so moving the
  /// device date forward cannot end a lockout this run has already seen.
  static Duration? _remainingFor(
      Map<String, dynamic>? record, String storageKey) {
    if (record == null) return null;
    final count = record['count'] as int? ?? 0;
    if (count < maxAttempts) return null;
    final window = Duration(seconds: record['window'] as int? ?? 30);
    Duration? remaining;
    final last = DateTime.tryParse(record['last'] as String? ?? '');
    if (last != null) {
      final wall = window - DateTime.now().difference(last);
      if (wall > Duration.zero) remaining = wall;
    }
    final seen = _lastFailureAt[storageKey];
    if (seen != null) {
      final mono = window - (_clock.elapsed - seen);
      if (mono > Duration.zero && (remaining == null || mono > remaining)) {
        remaining = mono;
      }
    }
    return remaining;
  }

  static Future<Duration?> lockoutRemaining(String userKey) async {
    final key = await _lockoutKeyFor(userKey);
    return _remainingFor(await _readRecord(key), key);
  }

  /// Records one failed attempt against both [userKey] and the till as a whole.
  /// Call sites only ever need this one method: forgetting the till-wide half
  /// at a call site would silently reopen the bypass it exists to close.
  static Future<void> recordFailure(String userKey) async {
    await _registerFailure(await _lockoutKeyFor(userKey));
    await _registerFailure(_tillThrottleKey);
  }

  static Future<void> _registerFailure(String storageKey) async {
    final record = (await _readRecord(storageKey)) ??
        <String, dynamic>{'count': 0, 'window': lockoutDuration.inSeconds};
    final count = (record['count'] as int) + 1;
    // Exponential backoff: 30s, 60s, 120s ... capped at 30 minutes, so a
    // persistent attacker is throttled even across app restarts.
    final exponent = (count - maxAttempts).clamp(0, 6);
    final windowSeconds = min(
      lockoutDuration.inSeconds * pow(2, exponent).toInt(),
      maxLockoutDuration.inSeconds,
    );
    await _writeRecord(storageKey, {
      'count': count,
      'window': windowSeconds,
      'last': DateTime.now().toIso8601String(),
    });
    _lastFailureAt[storageKey] = _clock.elapsed;
  }

  /// Clears both the user and the till counters.
  ///
  /// Clearing on success is safe against the bypass it guards: reaching this
  /// path requires a PIN that already verified, and anyone holding a working PIN
  /// has no reason to keep guessing. Without this, one mistyped PIN from a
  /// legitimate cashier would eventually lock the whole shop out of its till.
  static Future<void> recordSuccess(String userKey) async {
    await _clearRecord(await _lockoutKeyFor(userKey));
    await _clearRecord(_tillThrottleKey);
  }

  static Future<Map<String, dynamic>?> _readRecord(String storageKey) async {
    final raw = await _storage.read(key: storageKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeRecord(
          String storageKey, Map<String, dynamic> value) =>
      _storage.write(key: storageKey, value: jsonEncode(value));

  static Future<void> _clearRecord(String storageKey) {
    _lastFailureAt.remove(storageKey);
    return _storage.delete(key: storageKey);
  }

  /// Clears one person's failed attempts and leaves the till-wide throttle
  /// alone. For checks that prove a PIN without signing anybody in (a manager
  /// approval): clearing the till throttle there would let anyone who knows one
  /// working PIN reset the counter between bursts of guesses at another.
  static Future<void> clearUserFailures(String userKey) async =>
      _clearRecord(await _lockoutKeyFor(userKey));
}
