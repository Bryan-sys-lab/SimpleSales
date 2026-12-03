import 'package:sqflite/sqflite.dart';

import '../../../db/database_helper.dart';

/// Transactional queue for financial evidence sync.
class OutboxRepository {
  OutboxRepository._();
  static final OutboxRepository instance = OutboxRepository._();

  Future<String?> Function()? workspaceUuidResolver;

  // ── Write (within a transaction) ───────────────────────────────────

  /// Inserts an event within [txn]. A future business writer must call this
  /// in the same transaction as its record.
  Future<void> insertOutboxEventInTransaction(
    DatabaseExecutor txn, {
    required String operationUuid,
    required String workspaceUuid,
    required String aggregateType,
    required String aggregateUuid,
    required String operationType,
    required String payload,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await txn.insert('outbox', {
      'operation_uuid': operationUuid,
      'workspace_uuid': workspaceUuid,
      'aggregate_type': aggregateType,
      'aggregate_uuid': aggregateUuid,
      'operation_type': operationType,
      'payload': payload,
      'created_at_utc': now,
      'attempt_count': 0,
      'last_attempt_at_utc': null,
      'acknowledged_at_utc': null,
      'last_error': null,
    });
  }

  // ── Read (for the synchronizer) ────────────────────────────────────

  /// Reads unacknowledged outbox events, ordered by creation time.
  Future<List<Map<String, dynamic>>> getUnacknowledgedEvents({
    String? workspaceUuid,
    String? aggregateType,
    int limit = 100,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final filters = <String>['acknowledged_at_utc IS NULL'];
    final args = <Object?>[];
    if (workspaceUuid != null) {
      filters.add('workspace_uuid = ?');
      args.add(workspaceUuid);
    }
    if (aggregateType != null) {
      filters.add('aggregate_type = ?');
      args.add(aggregateType);
    }
    return db.query(
      'outbox',
      where: filters.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at_utc ASC',
      limit: limit,
    );
  }

  /// Marks an outbox event as acknowledged.
  Future<void> acknowledgeEvent(String operationUuid) async {
    final db = await DatabaseHelper.instance.database;
    await db.update(
      'outbox',
      {'acknowledged_at_utc': DateTime.now().toUtc().toIso8601String()},
      where: 'operation_uuid = ?',
      whereArgs: [operationUuid],
    );
  }

  /// Records a failed attempt on an outbox event.
  Future<void> recordAttempt(String operationUuid, String? error) async {
    final db = await DatabaseHelper.instance.database;
    await db.rawUpdate(
      'UPDATE outbox SET attempt_count = attempt_count + 1, '
      'last_attempt_at_utc = ?, last_error = ? WHERE operation_uuid = ?',
      [DateTime.now().toUtc().toIso8601String(), error, operationUuid],
    );
  }
}
