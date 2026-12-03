import 'package:sqflite/sqflite.dart';

import '../../../db/database_helper.dart';

/// Database integrity verification.
///
/// Runs after migrations and restores to confirm the database is in a
/// consistent, verifiable state. Includes foreign-key checks and financial
/// event ledger integrity verification.
class DatabaseIntegrity {
  DatabaseIntegrity._();

  /// Runs all integrity checks on [db].
  ///
  /// Throws [StateError] if any check fails. Callers should treat this as a
  /// fatal condition — the database must not be used until the issue is
  /// resolved.
  static Future<void> verify(Database db) async {
    await _verifyForeignKeys(db);
    await _verifyFinancialEventLedger(db);
  }

  /// Enables constraints only after existing references pass a full check.
  ///
  /// Legacy databases with orphaned rows stay intact and are returned as
  /// ineligible rather than being rewritten or silently treated as clean.
  static Future<bool> enableForeignKeysWhenClean(Database db) async {
    final violations = await db.rawQuery('PRAGMA foreign_key_check');
    if (violations.isNotEmpty) return false;
    await DatabaseHelper.enableForeignKeys(db);
    return true;
  }

  /// Runs `PRAGMA foreign_key_check` and reports any violations.
  static Future<void> _verifyForeignKeys(Database db) async {
    final violations = await db.rawQuery('PRAGMA foreign_key_check');
    if (violations.isNotEmpty) {
      throw StateError(
          'Foreign-key integrity violation: ${violations.length} orphaned '
          'references found');
    }
  }

  /// Verifies the financial event ledger's hash-chain integrity.
  ///
  /// Each financial event's `integrity_hash` must chain to the previous event's
  /// hash. A break in the chain means a financial event was tampered with or
  /// partially written.
  static Future<void> _verifyFinancialEventLedger(Database db) async {
    final events = await db.query(
      'financial_events',
      orderBy: 'id ASC',
    );
    if (!DatabaseHelper.verifyFinancialEventRows(events)) {
      throw StateError('Financial event ledger integrity verification failed');
    }
  }
}
