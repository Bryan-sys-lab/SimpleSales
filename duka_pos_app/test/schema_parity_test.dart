import 'package:duka_pos/data/local/database/schema.dart' as fresh_install;
import 'package:duka_pos/db/database_helper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A brand-new install builds its tables through `schema.dart` (each
/// repository's `createTable`), while an upgraded till and `openInMemoryForTests`
/// build them through the older definitions in `database_helper.dart`. When the
/// two disagree, code that works in every other test fails on a fresh install
/// (for example, a table missing a column that a repository writes).
///
/// These are the tables whose columns code actually writes. Add a table here
/// when you touch both definitions of it.
const List<String> _guardedTables = <String>[
  'cost_pools',
  'cost_pool_entries',
  'sale_pool_allocations',
  'sale_pool_allocation_reversals',
  'sale_pool_allocation_lines',
  'sale_pool_allocation_line_reversals',
  'cost_pool_quantity_adjustments',
  'owner_transactions',
  'financial_events',
  'credit_ledger',
  'cup_size_suggestions',
  'discount_reasons',
  'stock_receipts',
  'stock_receipt_items',
  'suppliers',
  'supplier_payables',
  'supplier_payments',
  'supplier_payment_allocations',
  'remote_supplier_payables',
];

Future<Map<String, List<String>>> _columnsByTable(Database db) async {
  final tables = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' "
    "AND name NOT LIKE 'sqlite_%'",
  );
  final out = <String, List<String>>{};
  for (final t in tables) {
    final name = t['name'] as String;
    final info = await db.rawQuery('PRAGMA table_info($name)');
    out[name] = info.map((c) => c['name'] as String).toList()..sort();
  }
  return out;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('fresh-install schema matches the legacy schema for guarded tables',
      () async {
    final freshDb = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: fresh_install.onCreate,
      ),
    );
    addTearDown(freshDb.close);

    DatabaseHelper.resetForTests();
    final legacyDb =
        await (await DatabaseHelper.openInMemoryForTests()).database;

    final fresh = await _columnsByTable(freshDb);
    final legacy = await _columnsByTable(legacyDb);

    for (final table in _guardedTables) {
      expect(fresh[table], isNotNull,
          reason: '$table missing on fresh install');
      expect(legacy[table], isNotNull, reason: '$table missing in legacy path');
      expect(
        fresh[table],
        legacy[table],
        reason: '$table: fresh-install columns differ from the legacy schema',
      );
    }
  });

  test('version 92 upgrade preserves pool history and adds profit accounting',
      () async {
    final oldDb = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 92,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE cost_pools (
              id INTEGER PRIMARY KEY,
              invested_minor INTEGER NOT NULL DEFAULT 0,
              recovered_minor INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE sale_pool_allocations (
              id INTEGER PRIMARY KEY,
              pool_id INTEGER NOT NULL,
              sale_id INTEGER NOT NULL,
              amount_minor INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE sale_pool_allocation_reversals (
              id INTEGER PRIMARY KEY,
              pool_id INTEGER NOT NULL,
              sale_id INTEGER NOT NULL,
              return_id INTEGER NOT NULL,
              amount_minor INTEGER NOT NULL
            )
          ''');
          await db.insert('cost_pools', <String, Object?>{
            'id': 7,
            'invested_minor': 1200,
            'recovered_minor': 300,
          });
          await db.insert('sale_pool_allocations', <String, Object?>{
            'id': 11,
            'pool_id': 7,
            'sale_id': 5,
            'amount_minor': 300,
          });
        },
      ),
    );
    addTearDown(oldDb.close);

    await DatabaseHelper.instance.upgradeSchema(oldDb, 92, 93);
    await oldDb.insert('cost_pool_quantity_adjustments', <String, Object?>{
      'uuid': 'legacy-pool-writeoff',
      'pool_id': 7,
      'delta_quantity_microunits': -1000000,
      'cost_minor': 30,
      'reason': 'Legacy shrinkage',
      'staff_name': 'Owner',
      'created_at': '2026-01-01T00:00:00.000Z',
    });
    await oldDb.update(
      'cost_pools',
      <String, Object?>{'recovered_minor': 330},
      where: 'id = ?',
      whereArgs: <Object?>[7],
    );
    await DatabaseHelper.instance.upgradeSchema(oldDb, 93, 94);
    await oldDb.execute('PRAGMA foreign_keys = OFF');
    await oldDb.insert('sale_pool_allocation_reversals', <String, Object?>{
      'pool_id': 7,
      'sale_id': 5,
      'return_id': 9,
      'amount_minor': 20,
      'proceeds_minor': 40,
      'recovery_minor': 20,
      'profit_minor': 20,
      'quantity_microunits': 1000000,
      'created_at': '2026-01-02T00:00:00.000Z',
    });
    await oldDb.insert('sale_pool_allocation_line_reversals', <String, Object?>{
      'allocation_line_id': 1,
      'return_id': 8,
      'amount_minor': 30,
      'proceeds_minor': 40,
      'recovery_minor': 30,
      'profit_minor': 10,
      'quantity_microunits': 1000000,
      'pool_quantity_microunits': 0,
      'created_at': '2026-01-02T00:00:00.000Z',
    });
    await DatabaseHelper.instance.upgradeSchema(oldDb, 94, 95);

    final pool = (await oldDb.query('cost_pools')).single;
    expect(pool['invested_minor'], 1200);
    expect(pool['recovered_minor'], 300);
    expect(pool['written_off_minor'], 30);
    expect(pool['remaining_quantity_microunits'], isNull);
    expect(pool['profit_minor'], 0);
    final allocation = (await oldDb.query('sale_pool_allocations')).single;
    expect(allocation['amount_minor'], 300);
    expect(allocation['proceeds_minor'], 300);
    expect(allocation['recovery_minor'], 300);
    expect(allocation['profit_minor'], 0);
    expect(allocation['quantity_microunits'], 0);
    expect(
      (await oldDb.query('sqlite_master',
              where: 'type = ? AND name = ?',
              whereArgs: <Object?>['table', 'sale_pool_allocation_lines']))
          .isNotEmpty,
      isTrue,
    );
    expect(
      (await oldDb.query('sqlite_master',
              where: 'type = ? AND name = ?',
              whereArgs: <Object?>[
            'table',
            'cost_pool_quantity_adjustments',
          ]))
          .isNotEmpty,
      isTrue,
    );
    final oldReversal =
        (await oldDb.query('sale_pool_allocation_line_reversals')).single;
    expect(oldReversal['restocked_quantity_microunits'], 1000000);
    final oldAggregateReversal =
        (await oldDb.query('sale_pool_allocation_reversals')).single;
    expect(oldAggregateReversal['amount_minor'], 20);
    expect(oldAggregateReversal['proceeds_minor'], 40);
  });
}
