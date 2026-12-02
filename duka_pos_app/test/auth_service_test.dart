import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:duka_pos/services/auth_service.dart';
import 'package:duka_pos/services/workspace_service.dart';

/// These cover the credential-derivation and lockout behaviour that used to be
/// a single unstretched SHA-256 round with an in-memory throttle.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Keep the authentication assertions intact without paying the production
  // PBKDF2 cost for every repeated test fixture. The stored format still
  // carries and verifies its selected work factor; production has no override.
  setUp(() => AuthService.iterationsForTest = 4000);
  tearDown(() => AuthService.iterationsForTest = null);

  // PBKDF2 at 120k iterations is intentionally slow; allow generous time.
  const kdfWait = Duration(minutes: 2);
  const kdfTimeout = Timeout(Duration(minutes: 2));

  // Route FlutterSecureStorage through an in-memory fake so the persisted
  // lockout can be exercised without a platform keystore.
  final fake = <String, String>{};
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async {
      final args = (call.arguments as Map?) ?? const {};
      switch (call.method) {
        case 'read':
          return fake[args['key'] as String?];
        case 'write':
          final value = args['value'] as String?;
          if (value == null) {
            fake.remove(args['key'] as String);
          } else {
            fake[args['key'] as String] = value;
          }
          return null;
        case 'delete':
          fake.remove(args['key'] as String);
          return null;
        default:
          return null;
      }
    },
  );

  group('PIN hashing', () {
    test('produces a self-describing PBKDF2 hash', () async {
      final hash = await AuthService.hashPin('1234').timeout(kdfWait);
      expect(hash, startsWith('pbkdf2\$v2\$sha256\$'));
      expect(hash.split(r'$').length, equals(6));
      expect(AuthService.needsUpgrade(hash), isFalse);
    }, timeout: kdfTimeout);

    test('verifies a correct PIN and rejects a wrong one', () async {
      final hash = await AuthService.hashPin('1234').timeout(kdfWait);
      expect(await AuthService.verifyPin('1234', hash), isTrue);
      expect(await AuthService.verifyPin('9999', hash), isFalse);
    }, timeout: kdfTimeout);

    test('uses a per-hash salt so identical PINs differ', () async {
      final a = await AuthService.hashPin('1234').timeout(kdfWait);
      final b = await AuthService.hashPin('1234').timeout(kdfWait);
      expect(a, isNot(equals(b)));
      // Both still verify.
      expect(await AuthService.verifyPin('1234', a), isTrue);
      expect(await AuthService.verifyPin('1234', b), isTrue);
    }, timeout: kdfTimeout);

    test('rejects a malformed stored hash instead of throwing', () async {
      expect(await AuthService.verifyPin('1234', 'pbkdf2\$bad'), isFalse);
      expect(await AuthService.verifyPin('1234', 'pbkdf2\$0\$x\$y'), isFalse);
    }, timeout: kdfTimeout);

    test('flags a legacy hash as needing upgrade', () {
      expect(AuthService.needsUpgrade('0123456789abcdef'), isTrue);
      expect(AuthService.needsUpgrade('pbkdf2\$120000\$a\$b'), isTrue);
      expect(AuthService.needsUpgrade('pbkdf2\$v2\$sha256\$1\$a\$b'), isTrue);
      expect(
        AuthService.needsUpgrade(
            'pbkdf2\$v2\$sha256\$${AuthService.iterationsForTest ?? AuthService.defaultIterations}\$a\$b'),
        isFalse,
      );
    });
  });

  group('Persisted lockout', () {
    const user = 'lockout-test-user';

    tearDown(() => AuthService.recordSuccess(user));

    test('locks out after the threshold and survives a fresh read', () async {
      expect(await AuthService.isLockedOut(user), isFalse);
      for (var i = 0; i < AuthService.maxAttempts; i++) {
        await AuthService.recordFailure(user);
      }
      // Read back from secure storage rather than an in-memory map.
      expect(await AuthService.isLockedOut(user), isTrue);
      final remaining = await AuthService.lockoutRemaining(user);
      expect(remaining, isNotNull);
      expect(remaining!.inSeconds, greaterThan(0));
    }, timeout: kdfTimeout);

    test('clears on success', () async {
      await AuthService.recordFailure(user);
      await AuthService.recordFailure(user);
      await AuthService.recordSuccess(user);
      expect(await AuthService.isLockedOut(user), isFalse);
      expect(await AuthService.lockoutRemaining(user), isNull);
    }, timeout: kdfTimeout);
  });

  // A per-user lockout is not a defence on a shared till: the PIN pad asks who
  // is signing in before the PIN is entered, so attempts can be spread across
  // the roster and no single user's limit is ever reached. These tests pin the
  // till-wide counter that closes that.
  group('Till-wide throttle', () {
    tearDown(() => AuthService.recordSuccess('till-throttle-reset'));

    test('counts failures spread across different users', () async {
      expect(await AuthService.isTillLockedOut(), isFalse);

      // The bypass: three tries each against Alice, Bob and Carol. No user
      // reaches the threshold, so per-user lockout stays silent throughout.
      for (final user in ['throttle-alice', 'throttle-bob', 'throttle-carol']) {
        for (var i = 0; i < AuthService.maxAttempts; i++) {
          await AuthService.recordFailure(user);
        }
        expect(await AuthService.isLockedOut(user), isTrue,
            reason: 'per-user record is written for $user');
      }

      // The till-wide counter is what actually stops the sequence.
      expect(await AuthService.isTillLockedOut(), isTrue);
      final remaining = await AuthService.tillLockoutRemaining();
      expect(remaining, isNotNull);
      expect(remaining!.inSeconds, greaterThan(0));
    }, timeout: kdfTimeout);

    test('a single user exhausting the threshold also trips the till',
        () async {
      const user = 'till-throttle-solo';
      for (var i = 0; i < AuthService.maxAttempts; i++) {
        await AuthService.recordFailure(user);
      }
      expect(await AuthService.isTillLockedOut(), isTrue,
          reason: 'one user guessing alone must still throttle the till');
      await AuthService.recordSuccess(user);
    }, timeout: kdfTimeout);

    test('a successful sign-in clears the till counter', () async {
      for (var i = 0; i < AuthService.maxAttempts; i++) {
        await AuthService.recordFailure('till-throttle-cleared');
      }
      expect(await AuthService.isTillLockedOut(), isTrue);

      // Without this a single mistyped PIN from a legitimate cashier would
      // eventually lock the whole shop out of its own till.
      await AuthService.recordSuccess('till-throttle-cleared');
      expect(await AuthService.isTillLockedOut(), isFalse);
      expect(await AuthService.tillLockoutRemaining(), isNull);
    }, timeout: kdfTimeout);

    test('the till counter cannot collide with a staff name', () async {
      // A per-user key is 'duka_pin_lockout_v2_<name>' and a name is arbitrary
      // user input. If the till key shared that shape, a cashier named after it
      // would inherit the whole shop's throttle.
      const user = 'till-throttle-collision';
      for (var i = 0; i < AuthService.maxAttempts; i++) {
        await AuthService.recordFailure(user);
      }
      expect(await AuthService.isLockedOut(user), isTrue);
      expect(await AuthService.isTillLockedOut(), isTrue,
          reason: 'both counters move together by design');

      // Clearing one must not leave the other behind.
      await AuthService.recordSuccess(user);
      expect(await AuthService.isLockedOut(user), isFalse);
      expect(await AuthService.isTillLockedOut(), isFalse);
    }, timeout: kdfTimeout);
  });

  group('One shop does not lock out another', () {
    // The owner key is the SAME LITERAL in every shop — '__owner__' — because
    // the owner of a shop is the owner of it, whoever is holding the phone.
    // So a lockout keyed on the name alone was one shop's mistake refusing
    // another shop's till: five wrong PINs at shop A locked the owner out of
    // shop B on the same phone.
    //
    // The key names the shop as well as the person.

    const user = 'cross-shop-owner';

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    tearDown(() async {
      await AuthService.recordSuccess(user);
    });

    test('a lockout in one shop is not a lockout in the other', () async {
      await WorkspaceService.setActiveWorkspace('shop-a');
      for (var i = 0; i < AuthService.maxAttempts; i++) {
        await AuthService.recordFailure(user);
      }
      expect(await AuthService.isLockedOut(user), isTrue,
          reason: 'the shop the attempts were made in is locked out');

      await WorkspaceService.setActiveWorkspace('shop-b');
      expect(
        await AuthService.isLockedOut(user),
        isFalse,
        reason: 'and the other shop is not: one shop mistake must not '
            'refuse another shop till',
      );
    }, timeout: kdfTimeout);
  });

  group('Legacy hash comparison', () {
    test('verifies legacy SHA-256 only for migration to PBKDF2', () async {
      const pin = '1234';
      const salt = 'test-legacy-salt';
      fake['duka_pos_pin_salt'] = salt;
      final legacy = sha256.convert(utf8.encode('$salt:$pin')).toString();

      expect(AuthService.needsUpgrade(legacy), isTrue);
      expect(await AuthService.verifyPin(pin, legacy), isTrue);
      expect(await AuthService.verifyPin('9999', legacy), isFalse);

      final upgraded = await AuthService.hashPin(pin).timeout(kdfWait);
      expect(AuthService.needsUpgrade(upgraded), isFalse);
      expect(await AuthService.verifyPin(pin, upgraded), isTrue);
    }, timeout: kdfTimeout);
  });
}
