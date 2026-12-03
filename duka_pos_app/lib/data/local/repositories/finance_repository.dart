import 'dart:convert';
import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';
import 'package:crypto/crypto.dart' show sha256;

import '../../../db/database_helper.dart';
import '../../../models/financial_event.dart';
import '../../../models/models.dart';
import '../../../models/stock_movement.dart';
import 'customer_repository.dart';
import '../synchronization/outbox_repository.dart';
import '../../../utils/money.dart';

class PoolSaleAllocationLine {
  const PoolSaleAllocationLine({
    required this.saleItemId,
    required this.amountMinor,
    this.proceedsMinor = 0,
    this.recoveryMinor = 0,
    this.profitMinor = 0,
    required this.quantityMicrounits,
    required this.poolQuantityMicrounits,
  });

  final int saleItemId;

  /// Actual item COGS, independent of pool proceeds recovery.
  final int amountMinor;
  final int proceedsMinor;
  final int recoveryMinor;
  final int profitMinor;
  final int quantityMicrounits;
  final int poolQuantityMicrounits;
}

/// Repository for finance: expenses, payments, ledger.
///
/// Manages persistence of expense records, expense payments, and financial
/// events. Operations that touch multiple tables (e.g. recording an expense
/// and appending its financial event together) use transaction-aware variants
/// so the operation is atomic.
class FinanceRepository {
  FinanceRepository._();
  static final FinanceRepository instance = FinanceRepository._();

  /// Creates (or verifies) the finance tables: `expense_categories`, `expenses`,
  /// `till_movements` and `expense_payments`.
  ///
  /// Mirrors `_createExpenseTables`/`_createExpensePaymentsTable` so fresh
  /// installs and upgraded tills match. Default expense categories are seeded
  /// on first creation.
  static Future<void> createTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expense_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        active INTEGER NOT NULL DEFAULT 1,
        system INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        shift_id INTEGER,
        category_id INTEGER NOT NULL,
        amount_minor INTEGER NOT NULL,
        paid_from TEXT NOT NULL DEFAULT 'till_cash',
        note TEXT,
        photo_path TEXT,
        staff_id INTEGER,
        approved_by INTEGER,
        staff_name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'posted',
        synced_to_backend INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_expenses_shift ON expenses (shift_id, created_at)');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS till_movements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        shift_id INTEGER NOT NULL,
        movement_type TEXT NOT NULL,
        amount_minor INTEGER NOT NULL,
        note TEXT,
        staff_id INTEGER,
        staff_name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'posted',
        synced_to_backend INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_till_movements_shift ON till_movements (shift_id, created_at)');
    await db.execute('''CREATE TABLE IF NOT EXISTS expense_payments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      expense_id INTEGER NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
      payment_method TEXT NOT NULL,
      reference TEXT,
      shift_id INTEGER,
      created_at TEXT NOT NULL,
      FOREIGN KEY (expense_id) REFERENCES expenses (id)
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_expense_payments_expense '
        'ON expense_payments (expense_id, created_at)');

    final existing = await db.query('expense_categories', limit: 1);
    if (existing.isEmpty) {
      const categories = <String>[
        'Rent',
        'Electricity and water',
        'Transport',
        'Wages',
        'Supplies',
        'Airtime and data',
        'Licences and fees',
        'Bad debts',
        'Other',
      ];
      for (final name in categories) {
        await db.insert(
          'expense_categories',
          {'name': name, 'active': 1, 'system': 1},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }

    await db.execute('''CREATE TABLE IF NOT EXISTS financial_events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      event_type TEXT NOT NULL,
      source_type TEXT NOT NULL,
      source_id INTEGER,
      occurred_at_utc TEXT NOT NULL,
      revenue_minor INTEGER NOT NULL DEFAULT 0,
      cash_in_minor INTEGER NOT NULL DEFAULT 0,
      cash_out_minor INTEGER NOT NULL DEFAULT 0,
      cogs_minor INTEGER NOT NULL DEFAULT 0,
      operating_expense_minor INTEGER NOT NULL DEFAULT 0,
      tax_collected_minor INTEGER NOT NULL DEFAULT 0,
      receivable_delta_minor INTEGER NOT NULL DEFAULT 0,
      payable_delta_minor INTEGER NOT NULL DEFAULT 0,
      customer_deposit_delta_minor INTEGER NOT NULL DEFAULT 0,
      inventory_delta_milliunits INTEGER NOT NULL DEFAULT 0,
      metadata_json TEXT NOT NULL DEFAULT '{}',
      previous_hash TEXT,
      integrity_hash TEXT NOT NULL,
      sync_previous_hash TEXT,
      sync_integrity_hash TEXT,
      synced_to_backend INTEGER NOT NULL DEFAULT 0
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_financial_events_occurred '
        'ON financial_events (occurred_at_utc, id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_financial_events_source '
        'ON financial_events (source_type, source_id)');

    await db.execute('''CREATE TABLE IF NOT EXISTS owner_transactions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      transaction_type TEXT NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
      shift_id INTEGER,
      staff_id INTEGER,
      staff_name TEXT NOT NULL,
      note TEXT,
      created_at TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'posted',
      synced_to_backend INTEGER NOT NULL DEFAULT 0
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_owner_transactions_date '
        'ON owner_transactions (created_at, id)');

    await db.execute('''CREATE TABLE IF NOT EXISTS cost_pools (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      name TEXT NOT NULL,
      pool_type TEXT NOT NULL CHECK (pool_type IN ('lot', 'rolling_stock', 'bale')),
      invested_minor INTEGER NOT NULL DEFAULT 0,
      recovered_minor INTEGER NOT NULL DEFAULT 0,
      profit_minor INTEGER NOT NULL DEFAULT 0,
      written_off_minor INTEGER NOT NULL DEFAULT 0,
      remaining_quantity_microunits INTEGER,
      status TEXT NOT NULL DEFAULT 'open',
      note TEXT,
      units TEXT,
      created_at TEXT NOT NULL,
      closed_at TEXT
    )''');

    await db.execute('''CREATE TABLE IF NOT EXISTS cost_pool_entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      pool_id INTEGER NOT NULL,
      entry_type TEXT NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
      paid_from TEXT NOT NULL DEFAULT 'other',
      description TEXT,
      created_at TEXT NOT NULL,
      FOREIGN KEY (pool_id) REFERENCES cost_pools (id)
    )''');

    await db.execute('''CREATE TABLE IF NOT EXISTS sale_pool_allocations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      pool_id INTEGER NOT NULL,
      sale_id INTEGER NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
      proceeds_minor INTEGER NOT NULL DEFAULT 0 CHECK (proceeds_minor >= 0),
      recovery_minor INTEGER NOT NULL DEFAULT 0 CHECK (recovery_minor >= 0),
      profit_minor INTEGER NOT NULL DEFAULT 0 CHECK (profit_minor >= 0),
      quantity_microunits INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      UNIQUE (pool_id, sale_id),
      FOREIGN KEY (pool_id) REFERENCES cost_pools (id)
    )''');
    await db
        .execute('''CREATE TABLE IF NOT EXISTS sale_pool_allocation_reversals (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      pool_id INTEGER NOT NULL,
      sale_id INTEGER NOT NULL,
      return_id INTEGER NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor >= 0),
      proceeds_minor INTEGER NOT NULL DEFAULT 0 CHECK (proceeds_minor >= 0),
      recovery_minor INTEGER NOT NULL DEFAULT 0 CHECK (recovery_minor >= 0),
      profit_minor INTEGER NOT NULL DEFAULT 0 CHECK (profit_minor >= 0),
      quantity_microunits INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      UNIQUE (pool_id, return_id),
      FOREIGN KEY (pool_id) REFERENCES cost_pools (id)
    )''');

    await db.execute('''CREATE TABLE IF NOT EXISTS sale_pool_allocation_lines (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      pool_id INTEGER NOT NULL,
      sale_id INTEGER NOT NULL,
      sale_item_id INTEGER NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor >= 0),
      proceeds_minor INTEGER NOT NULL DEFAULT 0 CHECK (proceeds_minor >= 0),
      recovery_minor INTEGER NOT NULL DEFAULT 0 CHECK (recovery_minor >= 0),
      profit_minor INTEGER NOT NULL DEFAULT 0 CHECK (profit_minor >= 0),
      quantity_microunits INTEGER NOT NULL CHECK (quantity_microunits > 0),
      pool_quantity_microunits INTEGER NOT NULL
        CHECK (pool_quantity_microunits >= 0),
      created_at TEXT NOT NULL,
      UNIQUE (pool_id, sale_item_id),
      FOREIGN KEY (pool_id) REFERENCES cost_pools (id),
      FOREIGN KEY (sale_id) REFERENCES sales (id),
      FOREIGN KEY (sale_item_id) REFERENCES sale_items (id)
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS
        sale_pool_allocation_line_reversals (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      allocation_line_id INTEGER NOT NULL,
      return_id INTEGER NOT NULL,
      amount_minor INTEGER NOT NULL CHECK (amount_minor >= 0),
      proceeds_minor INTEGER NOT NULL DEFAULT 0 CHECK (proceeds_minor >= 0),
      recovery_minor INTEGER NOT NULL DEFAULT 0 CHECK (recovery_minor >= 0),
      profit_minor INTEGER NOT NULL DEFAULT 0 CHECK (profit_minor >= 0),
      quantity_microunits INTEGER NOT NULL CHECK (quantity_microunits > 0),
      restocked_quantity_microunits INTEGER NOT NULL DEFAULT 0
        CHECK (restocked_quantity_microunits >= 0),
      pool_quantity_microunits INTEGER NOT NULL
        CHECK (pool_quantity_microunits >= 0),
      created_at TEXT NOT NULL,
      UNIQUE (allocation_line_id, return_id),
      FOREIGN KEY (allocation_line_id)
        REFERENCES sale_pool_allocation_lines (id)
    )''');
    await db
        .execute('''CREATE TABLE IF NOT EXISTS cost_pool_quantity_adjustments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      pool_id INTEGER NOT NULL,
      delta_quantity_microunits INTEGER NOT NULL
        CHECK (delta_quantity_microunits != 0),
      cost_minor INTEGER NOT NULL DEFAULT 0 CHECK (cost_minor >= 0),
      reason TEXT NOT NULL,
      staff_id INTEGER,
      staff_name TEXT NOT NULL,
      created_at TEXT NOT NULL,
      FOREIGN KEY (pool_id) REFERENCES cost_pools (id)
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pool_allocation_lines_item '
      'ON sale_pool_allocation_lines (sale_item_id, pool_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pool_quantity_adjustments_pool '
      'ON cost_pool_quantity_adjustments (pool_id, created_at, id)',
    );

    await db.execute('''CREATE TABLE IF NOT EXISTS drawer_events (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      shift_id INTEGER,
      event_type TEXT NOT NULL,
      reason TEXT,
      staff_id INTEGER,
      staff_name TEXT NOT NULL,
      sale_id INTEGER,
      approved_by TEXT,
      created_at TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'recorded',
      success INTEGER NOT NULL DEFAULT 0,
      synced_to_backend INTEGER NOT NULL DEFAULT 0,
      FOREIGN KEY (shift_id) REFERENCES shifts (id) ON DELETE SET NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_drawer_events_created '
        'ON drawer_events (created_at DESC)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_drawer_events_shift '
        'ON drawer_events (shift_id, created_at DESC)');

    await db.execute('''CREATE TABLE IF NOT EXISTS backup_log (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      kind TEXT NOT NULL,
      path TEXT,
      created_at TEXT NOT NULL,
      clear_bytes INTEGER NOT NULL DEFAULT 0,
      manifest_json TEXT,
      status TEXT NOT NULL DEFAULT 'written'
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_backup_log_created '
        'ON backup_log (created_at DESC)');

    await db.execute('''CREATE TABLE IF NOT EXISTS incoming_payments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      remote_id TEXT NOT NULL UNIQUE,
      trans_id TEXT NOT NULL,
      amount_minor INTEGER NOT NULL,
      payer_masked TEXT NOT NULL DEFAULT '',
      received_at TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'unclaimed',
      claimed_at TEXT,
      claimed_by TEXT,
      updated_at TEXT NOT NULL
    )''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_incoming_payments_status '
        'ON incoming_payments (status, received_at DESC)');

    await db.execute('''CREATE TABLE IF NOT EXISTS incoming_payment_claims (
      remote_id TEXT PRIMARY KEY,
      sale_id INTEGER NOT NULL,
      sale_uuid TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending',
      reason TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_incoming_payment_claims_status '
        'ON incoming_payment_claims (status, updated_at)');

    await db.execute('''CREATE TABLE IF NOT EXISTS discount_reasons (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      active INTEGER NOT NULL DEFAULT 1
    )''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_discount_reasons_name ON discount_reasons (name)');

    await db.execute('''CREATE TABLE IF NOT EXISTS label_print_jobs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      uuid TEXT NOT NULL UNIQUE,
      product_id INTEGER NOT NULL,
      product_name TEXT NOT NULL,
      barcode TEXT NOT NULL,
      price_minor INTEGER NOT NULL,
      quantity INTEGER NOT NULL,
      printed_quantity INTEGER NOT NULL DEFAULT 0,
      status TEXT NOT NULL DEFAULT 'pending',
      paper_width INTEGER NOT NULL,
      error TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_label_print_jobs_status ON label_print_jobs (status, updated_at DESC)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        order_number TEXT NOT NULL UNIQUE,
        supplier_id INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'draft',
        ordered_at TEXT,
        expected_at TEXT,
      note TEXT,
      units TEXT,
      created_at TEXT NOT NULL,
        staff_id INTEGER,
        staff_name TEXT NOT NULL,
        synced_to_backend INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_order_lines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        purchase_order_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        product_name TEXT NOT NULL,
        qty REAL NOT NULL,
        unit_cost_minor INTEGER NOT NULL DEFAULT 0,
        received_qty REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders (id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE
      )
    ''');

    const discountReasons = <String>[
      'Staff discount',
      'Loyalty',
      'Damaged packaging',
      'Promotion',
      'Other',
    ];
    for (final name in discountReasons) {
      await db.insert(
        'discount_reasons',
        {'name': name},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  /// Appends one normalized financial event within [txn], which is already part
  /// of a larger transaction. Never opens its own transaction.
  ///
  /// Mirrors the historical `DatabaseHelper._appendFinancialEvent`. The UUID
  /// minting and canonical hashing helpers intentionally remain on
  /// `DatabaseHelper` until every domain method is extracted.
  Future<int> appendFinancialEventInTransaction({
    required DatabaseExecutor txn,
    required String eventType,
    required String sourceType,
    int? sourceId,
    required String occurredAtUtc,
    int revenueMinor = 0,
    int cashInMinor = 0,
    int cashOutMinor = 0,
    int cogsMinor = 0,
    int operatingExpenseMinor = 0,
    int taxCollectedMinor = 0,
    int receivableDeltaMinor = 0,
    int payableDeltaMinor = 0,
    int customerDepositDeltaMinor = 0,
    int inventoryDeltaMilliunits = 0,
    Map<String, Object?> metadata = const <String, Object?>{},
  }) async {
    FinancialEventContract.validate(
      eventType: eventType,
      sourceType: sourceType,
      sourceId: sourceId,
      occurredAtUtc: occurredAtUtc,
      revenueMinor: revenueMinor,
      cashInMinor: cashInMinor,
      cashOutMinor: cashOutMinor,
      cogsMinor: cogsMinor,
      operatingExpenseMinor: operatingExpenseMinor,
      taxCollectedMinor: taxCollectedMinor,
      receivableDeltaMinor: receivableDeltaMinor,
      payableDeltaMinor: payableDeltaMinor,
      customerDepositDeltaMinor: customerDepositDeltaMinor,
      inventoryDeltaMilliunits: inventoryDeltaMilliunits,
    );
    final previousRows = await txn.query(
      'financial_events',
      columns: <String>['integrity_hash'],
      orderBy: 'id DESC',
      limit: 1,
    );
    final previousHash = previousRows.isEmpty
        ? null
        : previousRows.first['integrity_hash'] as String;
    final uuid = DatabaseHelper.newUuid();
    final metadataJson = jsonEncode(metadata);
    final canonical = DatabaseHelper.instance.financialEventCanonical(
      uuid: uuid,
      eventType: eventType,
      sourceType: sourceType,
      sourceId: sourceId,
      occurredAtUtc: occurredAtUtc,
      revenueMinor: revenueMinor,
      cashInMinor: cashInMinor,
      cashOutMinor: cashOutMinor,
      cogsMinor: cogsMinor,
      operatingExpenseMinor: operatingExpenseMinor,
      taxCollectedMinor: taxCollectedMinor,
      receivableDeltaMinor: receivableDeltaMinor,
      payableDeltaMinor: payableDeltaMinor,
      customerDepositDeltaMinor: customerDepositDeltaMinor,
      inventoryDeltaMilliunits: inventoryDeltaMilliunits,
      metadataJson: metadataJson,
      previousHash: previousHash,
    );
    final integrityHash =
        sha256.convert(utf8.encode(jsonEncode(canonical))).toString();
    final previousSyncRows = await txn.query(
      'financial_events',
      columns: <String>['sync_integrity_hash'],
      orderBy: 'id DESC',
      limit: 1,
    );
    final syncPreviousHash = previousSyncRows.isEmpty
        ? null
        : previousSyncRows.first['sync_integrity_hash'] as String?;
    final syncCanonical = <String, Object?>{
      'uuid': uuid,
      'eventType': eventType,
      'sourceType': sourceType,
      'sourceId': sourceId,
      'occurredAtUtc': occurredAtUtc,
      'revenueMinor': revenueMinor,
      'cashInMinor': cashInMinor,
      'cashOutMinor': cashOutMinor,
      'cogsMinor': cogsMinor,
      'operatingExpenseMinor': operatingExpenseMinor,
      'taxCollectedMinor': taxCollectedMinor,
      'receivableDeltaMinor': receivableDeltaMinor,
      'payableDeltaMinor': payableDeltaMinor,
      'customerDepositDeltaMinor': customerDepositDeltaMinor,
      'inventoryDeltaMilliunits': inventoryDeltaMilliunits,
      'previousHash': syncPreviousHash,
    };
    final syncIntegrityHash =
        sha256.convert(utf8.encode(jsonEncode(syncCanonical))).toString();
    final eventId = await txn.insert('financial_events', {
      ...canonical,
      'integrity_hash': integrityHash,
      'sync_previous_hash': syncPreviousHash,
      'sync_integrity_hash': syncIntegrityHash,
    });
    final workspaceUuid =
        await OutboxRepository.instance.workspaceUuidResolver?.call();
    if (workspaceUuid != null && workspaceUuid.isNotEmpty) {
      await OutboxRepository.instance.insertOutboxEventInTransaction(
        txn,
        operationUuid: uuid,
        workspaceUuid: workspaceUuid,
        aggregateType: 'financial_evidence_event',
        aggregateUuid: uuid,
        operationType: 'append',
        payload: jsonEncode(<String, Object?>{
          'localId': eventId,
          'uuid': uuid,
          'eventType': eventType,
          'sourceType': sourceType,
          'sourceId': sourceId,
          'occurredAtUtc': occurredAtUtc,
          'revenueMinor': revenueMinor,
          'cashInMinor': cashInMinor,
          'cashOutMinor': cashOutMinor,
          'cogsMinor': cogsMinor,
          'operatingExpenseMinor': operatingExpenseMinor,
          'taxCollectedMinor': taxCollectedMinor,
          'receivableDeltaMinor': receivableDeltaMinor,
          'payableDeltaMinor': payableDeltaMinor,
          'customerDepositDeltaMinor': customerDepositDeltaMinor,
          'inventoryDeltaMilliunits': inventoryDeltaMilliunits,
          'hashVersion': 'sanitized-v1',
          'previousHash': syncPreviousHash,
          'integrityHash': syncIntegrityHash,
        }),
      );
    }
    return eventId;
  }

  /// Records a pool-backed sale's COGS, proceeds, investment recovery and
  /// profit within [txn]. Never opens its own transaction.
  Future<int> allocateCostPoolToSaleInTransaction({
    required DatabaseExecutor txn,
    required int poolId,
    required int saleId,
    required Money amount,
    int? proceedsMinor,
    int? recoveryMinor,
    int profitMinor = 0,
    int quantityMicrounits = 0,
    List<PoolSaleAllocationLine> lineAllocations =
        const <PoolSaleAllocationLine>[],
    bool appendFinancialEvent = true,
  }) async {
    if (amount.minorUnits < 0 ||
        (recoveryMinor ?? 0) < 0 ||
        profitMinor < 0 ||
        (proceedsMinor ?? 0) < 0 ||
        quantityMicrounits < 0) {
      throw StateError('Pool allocations cannot be negative');
    }
    final pools = await txn.query('cost_pools',
        where: 'id = ?',
        whereArgs: [poolId],
        columns: <String>[
          'invested_minor',
          'recovered_minor',
          'written_off_minor',
        ],
        limit: 1);
    if (pools.isEmpty) throw StateError('Cost pool not found');
    final pool = pools.first;
    final invested = (pool['invested_minor'] as num).toInt();
    final recovered = (pool['recovered_minor'] as num).toInt();
    final writtenOff = (pool['written_off_minor'] as num?)?.toInt() ?? 0;
    final int remainingInvestment =
        math.max(0, invested - recovered - writtenOff);
    final int resolvedProceeds = proceedsMinor ?? amount.minorUnits;
    final int resolvedRecovery =
        recoveryMinor ?? math.min(amount.minorUnits, remainingInvestment);
    final int resolvedProfit = proceedsMinor == null && recoveryMinor == null
        ? resolvedProceeds - resolvedRecovery
        : profitMinor;
    if (resolvedProceeds != resolvedRecovery + resolvedProfit) {
      throw StateError('Pool proceeds must equal recovery plus profit');
    }
    if (resolvedRecovery > remainingInvestment) {
      throw StateError('Pool recovery exceeds the remaining investment');
    }
    final int lineAmount = lineAllocations.fold<int>(
      0,
      (sum, line) => sum + line.amountMinor,
    );
    final int lineRecovery = lineAllocations.fold<int>(
      0,
      (sum, line) => sum + line.recoveryMinor,
    );
    final int lineProceeds = lineAllocations.fold<int>(
      0,
      (sum, line) => sum + line.proceedsMinor,
    );
    final int lineProfit = lineAllocations.fold<int>(
      0,
      (sum, line) => sum + line.profitMinor,
    );
    final int linePoolQuantity = lineAllocations.fold<int>(
      0,
      (sum, line) => sum + line.poolQuantityMicrounits,
    );
    if (lineAllocations.isNotEmpty &&
        (lineAmount != amount.minorUnits ||
            lineProceeds != resolvedProceeds ||
            lineRecovery != resolvedRecovery ||
            lineProfit != resolvedProfit ||
            linePoolQuantity != quantityMicrounits)) {
      throw StateError('Pool allocation lines do not match their total');
    }
    if (lineAllocations.any((line) =>
        line.proceedsMinor != line.recoveryMinor + line.profitMinor)) {
      throw StateError(
          'Pool sale line proceeds must equal recovery plus profit');
    }
    final sale = await txn.query('sales',
        columns: <String>['id'],
        where: 'id = ?',
        whereArgs: [saleId],
        limit: 1);
    if (sale.isEmpty) throw StateError('Sale not found');
    final now = DateTime.now().toIso8601String();
    var allocationId = 0;
    if (amount.minorUnits > 0) {
      allocationId = await txn.insert('sale_pool_allocations', {
        'pool_id': poolId,
        'sale_id': saleId,
        'amount_minor': amount.minorUnits,
        'proceeds_minor': resolvedProceeds,
        'recovery_minor': resolvedRecovery,
        'profit_minor': resolvedProfit,
        'quantity_microunits': quantityMicrounits,
        'created_at': now,
      });
    }
    if (resolvedRecovery > 0 || resolvedProfit > 0) {
      await txn.rawUpdate(
        'UPDATE cost_pools SET recovered_minor = recovered_minor + ?, '
        'profit_minor = profit_minor + ? '
        'WHERE id = ?',
        [resolvedRecovery, resolvedProfit, poolId],
      );
    }
    for (final line in lineAllocations) {
      if (line.amountMinor < 0 ||
          line.recoveryMinor < 0 ||
          line.profitMinor < 0 ||
          line.quantityMicrounits <= 0 ||
          line.poolQuantityMicrounits < 0) {
        throw StateError('Invalid pool sale allocation line');
      }
      await txn.insert('sale_pool_allocation_lines', <String, Object?>{
        'pool_id': poolId,
        'sale_id': saleId,
        'sale_item_id': line.saleItemId,
        'amount_minor': line.amountMinor,
        'proceeds_minor': line.proceedsMinor,
        'recovery_minor': line.recoveryMinor,
        'profit_minor': line.profitMinor,
        'quantity_microunits': line.quantityMicrounits,
        'pool_quantity_microunits': line.poolQuantityMicrounits,
        'created_at': now,
      });
    }
    if (appendFinancialEvent) {
      await appendFinancialEventInTransaction(
        txn: txn,
        eventType: 'cost_pool_allocation',
        sourceType: 'sale_pool_allocation',
        sourceId: allocationId,
        occurredAtUtc: DateTime.now().toUtc().toIso8601String(),
        cogsMinor: amount.minorUnits,
        metadata: <String, Object?>{
          'pool_id': poolId,
          'sale_id': saleId,
        },
      );
    }
    return allocationId;
  }

  Future<int> reverseCostPoolRecoveryInTransaction({
    required Transaction txn,
    required int poolId,
    required int saleId,
    required int returnId,
    required Money amount,
  }) async {
    if (amount.minorUnits <= 0) return 0;
    final allocation = await txn.query(
      'sale_pool_allocations',
      where: 'pool_id = ? AND sale_id = ?',
      whereArgs: [poolId, saleId],
      limit: 1,
    );
    if (allocation.isEmpty) return 0;
    final already = await txn.query(
      'sale_pool_allocation_reversals',
      columns: ['COALESCE(SUM(recovery_minor), 0) AS total'],
      where: 'pool_id = ? AND sale_id = ?',
      whereArgs: [poolId, saleId],
    );
    final allocated = (allocation.first['recovery_minor'] as num?)?.toInt() ??
        (allocation.first['amount_minor'] as num).toInt();
    final reversed = (already.first['total'] as num?)?.toInt() ?? 0;
    final reversalMinor = math.min(amount.minorUnits, allocated - reversed);
    if (reversalMinor <= 0) return 0;
    final allocatedAmount = (allocation.first['amount_minor'] as num).toInt();
    final alreadyRows = await txn.query(
      'sale_pool_allocation_reversals',
      columns: ['COALESCE(SUM(amount_minor), 0) AS total'],
      where: 'pool_id = ? AND sale_id = ?',
      whereArgs: [poolId, saleId],
    );
    final alreadyAmount = (alreadyRows.first['total'] as num?)?.toInt() ?? 0;
    final amountReversal = math.min(
      amount.minorUnits,
      allocatedAmount - alreadyAmount,
    );
    final now = DateTime.now().toIso8601String();
    final id = await txn.insert('sale_pool_allocation_reversals', {
      'pool_id': poolId,
      'sale_id': saleId,
      'return_id': returnId,
      'amount_minor': amountReversal,
      'proceeds_minor': amountReversal,
      'recovery_minor': reversalMinor,
      'created_at': now,
    });
    await txn.rawUpdate(
      'UPDATE cost_pools SET recovered_minor = MAX(0, recovered_minor - ?) WHERE id = ?',
      [reversalMinor, poolId],
    );
    return id;
  }

  Future<int> reverseCostPoolAllocationLineInTransaction({
    required Transaction txn,
    required int saleItemId,
    required int returnId,
    required int quantityMicrounits,
    required int cumulativeQuantityMicrounits,
    required int restockedQuantityMicrounits,
  }) async {
    if (quantityMicrounits <= 0 ||
        cumulativeQuantityMicrounits < quantityMicrounits ||
        restockedQuantityMicrounits < 0 ||
        restockedQuantityMicrounits > quantityMicrounits) {
      throw StateError('Invalid returned pool quantity');
    }
    final lines = await txn.query(
      'sale_pool_allocation_lines',
      where: 'sale_item_id = ?',
      whereArgs: <Object?>[saleItemId],
      orderBy: 'id ASC',
    );
    var totalReversedMinor = 0;
    for (final line in lines) {
      final int allocationLineId = (line['id'] as num).toInt();
      final int originalAmount = (line['amount_minor'] as num).toInt();
      final int originalProceeds =
          (line['proceeds_minor'] as num?)?.toInt() ?? originalAmount;
      final int originalRecovery =
          (line['recovery_minor'] as num?)?.toInt() ?? originalAmount;
      final int originalProfit = (line['profit_minor'] as num?)?.toInt() ?? 0;
      final int originalQuantity = (line['quantity_microunits'] as num).toInt();
      final int originalPoolQuantity =
          (line['pool_quantity_microunits'] as num).toInt();
      final priorRows = await txn.query(
        'sale_pool_allocation_line_reversals',
        columns: <String>[
          'COALESCE(SUM(amount_minor), 0) AS amount',
          'COALESCE(SUM(proceeds_minor), 0) AS proceeds',
          'COALESCE(SUM(recovery_minor), 0) AS recovery',
          'COALESCE(SUM(profit_minor), 0) AS profit',
          'COALESCE(SUM(quantity_microunits), 0) AS quantity',
          'COALESCE(SUM(restocked_quantity_microunits), 0) '
              'AS restocked_quantity',
          'COALESCE(SUM(pool_quantity_microunits), 0) AS pool_quantity',
        ],
        where: 'allocation_line_id = ?',
        whereArgs: <Object?>[allocationLineId],
      );
      final prior = priorRows.single;
      final int priorAmount = (prior['amount'] as num?)?.toInt() ?? 0;
      final int priorProceeds = (prior['proceeds'] as num?)?.toInt() ?? 0;
      final int priorRecovery = (prior['recovery'] as num?)?.toInt() ?? 0;
      final int priorProfit = (prior['profit'] as num?)?.toInt() ?? 0;
      final int priorRestockedQuantity =
          (prior['restocked_quantity'] as num?)?.toInt() ??
              (prior['quantity'] as num?)?.toInt() ??
              0;
      final int priorPoolQuantity =
          (prior['pool_quantity'] as num?)?.toInt() ?? 0;
      final int cumulativeQuantity =
          math.min(cumulativeQuantityMicrounits, originalQuantity);
      final int cumulativeRestockedQuantity = math.min(
        priorRestockedQuantity + restockedQuantityMicrounits,
        originalQuantity,
      );
      final int targetAmount = cumulativeRestockedQuantity == originalQuantity
          ? originalAmount
          : DatabaseHelper.roundHalfUp(
              originalAmount * cumulativeRestockedQuantity / originalQuantity,
            );
      final int reversedAmount = math.max(0, targetAmount - priorAmount);
      final int targetProceeds = cumulativeQuantity == originalQuantity
          ? originalProceeds
          : DatabaseHelper.roundHalfUp(
              originalProceeds * cumulativeQuantity / originalQuantity,
            );
      final int reversedProceeds = math.max(0, targetProceeds - priorProceeds);
      final int targetRecovery = cumulativeQuantity == originalQuantity
          ? originalRecovery
          : DatabaseHelper.roundHalfUp(
              originalRecovery * cumulativeQuantity / originalQuantity,
            );
      final int reversedRecovery = math.max(0, targetRecovery - priorRecovery);
      final int targetProfit = cumulativeQuantity == originalQuantity
          ? originalProfit
          : DatabaseHelper.roundHalfUp(
              originalProfit * cumulativeQuantity / originalQuantity,
            );
      final int reversedProfit = math.max(0, targetProfit - priorProfit);
      final int targetPoolQuantity =
          cumulativeRestockedQuantity == originalQuantity
              ? originalPoolQuantity
              : DatabaseHelper.roundHalfUp(
                  originalPoolQuantity *
                      cumulativeRestockedQuantity /
                      originalQuantity,
                );
      final int restoredPoolQuantity = targetPoolQuantity - priorPoolQuantity;
      final int poolId = (line['pool_id'] as num).toInt();
      final now = DateTime.now().toIso8601String();
      await txn.insert('sale_pool_allocation_line_reversals', {
        'allocation_line_id': allocationLineId,
        'return_id': returnId,
        'amount_minor': reversedAmount,
        'proceeds_minor': reversedProceeds,
        'recovery_minor': reversedRecovery,
        'profit_minor': reversedProfit,
        'quantity_microunits': quantityMicrounits,
        'restocked_quantity_microunits': restockedQuantityMicrounits,
        'pool_quantity_microunits': restoredPoolQuantity,
        'created_at': now,
      });

      if (reversedAmount > 0 ||
          reversedProceeds > 0 ||
          reversedRecovery > 0 ||
          reversedProfit > 0) {
        final aggregateRows = await txn.query(
          'sale_pool_allocation_reversals',
          columns: <String>['id'],
          where: 'pool_id = ? AND return_id = ?',
          whereArgs: <Object?>[poolId, returnId],
          limit: 1,
        );
        if (aggregateRows.isEmpty) {
          await txn.insert('sale_pool_allocation_reversals', {
            'pool_id': poolId,
            'sale_id': line['sale_id'],
            'return_id': returnId,
            'amount_minor': reversedAmount,
            'proceeds_minor': reversedProceeds,
            'recovery_minor': reversedRecovery,
            'profit_minor': reversedProfit,
            'quantity_microunits': quantityMicrounits,
            'created_at': now,
          });
        } else {
          await txn.rawUpdate(
            'UPDATE sale_pool_allocation_reversals '
            'SET amount_minor = amount_minor + ?, '
            'proceeds_minor = proceeds_minor + ?, '
            'recovery_minor = recovery_minor + ?, '
            'profit_minor = profit_minor + ?, '
            'quantity_microunits = quantity_microunits + ? WHERE id = ?',
            [
              reversedAmount,
              reversedProceeds,
              reversedRecovery,
              reversedProfit,
              quantityMicrounits,
              aggregateRows.first['id'],
            ],
          );
        }
      }

      if (reversedRecovery > 0 ||
          reversedProfit > 0 ||
          restoredPoolQuantity > 0) {
        await txn.rawUpdate(
          'UPDATE cost_pools SET '
          'recovered_minor = MAX(0, recovered_minor - ?), '
          'profit_minor = MAX(0, profit_minor - ?), '
          'remaining_quantity_microunits = CASE '
          'WHEN remaining_quantity_microunits IS NULL THEN NULL '
          'ELSE remaining_quantity_microunits + ? END WHERE id = ?',
          [reversedRecovery, reversedProfit, restoredPoolQuantity, poolId],
        );
      }
      totalReversedMinor += reversedAmount;
    }
    return totalReversedMinor;
  }

  Future<int> reloadCostPoolStockInTransaction({
    required Transaction txn,
    required int poolId,
    required int productId,
    required double qty,
    required Money unitCost,
    String paidFrom = 'till_cash',
    String? supplierRef,
    String? note,
    required String staffName,
    int? staffId,
  }) async {
    if (!qty.isFinite || qty <= 0 || qty > 9000000000000) {
      throw StateError('Quantity must be more than zero');
    }
    final pools = await txn.query('cost_pools',
        where: 'id = ?', whereArgs: [poolId], limit: 1);
    if (pools.isEmpty) throw StateError('Cost pool not found');
    final pool = pools.first;
    final status = (pool['status'] as String?) ?? 'open';
    if (status != 'open' && status != 'active') {
      throw StateError('Cost pool is not active');
    }
    final int invested = (pool['invested_minor'] as num?)?.toInt() ?? 0;
    final int recovered = (pool['recovered_minor'] as num?)?.toInt() ?? 0;
    final int writtenOff = (pool['written_off_minor'] as num?)?.toInt() ?? 0;
    final int? currentQuantity =
        (pool['remaining_quantity_microunits'] as num?)?.toInt();
    if (currentQuantity == null && invested - recovered - writtenOff > 0) {
      throw StateError(
        'Set the pool remaining quantity before reloading more stock',
      );
    }
    final int reloadMicrounits = (qty * 1000000).round();
    if (reloadMicrounits <= 0) {
      throw StateError('Quantity must be at least one millionth of a unit');
    }
    final productRows = await txn.query('products',
        where: 'id = ?', whereArgs: [productId], limit: 1);
    if (productRows.isEmpty) throw StateError('Product not found');
    final linkedPoolId = (productRows.first['cost_pool_id'] as num?)?.toInt();
    if (linkedPoolId != null && linkedPoolId != poolId) {
      throw StateError('Product is already linked to another cost pool');
    }
    final receiptId = await postStockReceiptInTransaction(
      txn,
      lines: <StockReceiptLine>[
        StockReceiptLine(
          productId: productId,
          productName: productRows.first['name'] as String? ?? '',
          qty: qty,
          unitCost: unitCost,
        ),
      ],
      supplierRef: supplierRef,
      note: note,
      staffName: staffName,
      staffId: staffId,
      paidFrom: paidFrom,
    );
    final totalCost = (unitCost.minorUnits * qty).round();
    final now = DateTime.now().toIso8601String();
    await txn.insert('cost_pool_entries', {
      'uuid': DatabaseHelper.newUuid(),
      'pool_id': poolId,
      'entry_type': 'purchase',
      'amount_minor': totalCost,
      'paid_from': paidFrom,
      'description': 'Stock reload receipt #$receiptId',
      'created_at': now,
    });
    await txn.rawUpdate(
      'UPDATE cost_pools SET invested_minor = invested_minor + ?, '
      'remaining_quantity_microunits = ? WHERE id = ?',
      [
        totalCost,
        (currentQuantity ?? 0) + reloadMicrounits,
        poolId,
      ],
    );
    // link product to pool if not already
    await txn.rawUpdate(
      'UPDATE products SET cost_pool_id = COALESCE(cost_pool_id, ?) WHERE id = ?',
      [poolId, productId],
    );
    return receiptId;
  }

  // ── Public methods ─────────────────────────────────────────────────

  Future<int> recordExpense({
    required String uuid,
    required int categoryId,
    required Money amount,
    required String paidFrom,
    required String staffName,
    int? staffId,
    String? note,
    String? photoPath,
    int? approvedBy,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) => recordExpenseInTransaction(
          txn,
          uuid: uuid,
          categoryId: categoryId,
          amount: amount,
          paidFrom: paidFrom,
          staffName: staffName,
          staffId: staffId,
          note: note,
          photoPath: photoPath,
          approvedBy: approvedBy,
        ));
  }

  /// Records an expense within [txn]. Never opens its own transaction.
  Future<int> recordExpenseInTransaction(
    Transaction txn, {
    required String uuid,
    required int categoryId,
    required Money amount,
    required String paidFrom,
    required String staffName,
    int? staffId,
    String? note,
    String? photoPath,
    int? approvedBy,
  }) async {
    if (uuid.trim().isEmpty) throw ArgumentError.value(uuid, 'uuid');
    if (amount.minorUnits <= 0) {
      throw StateError('An expense must be more than zero');
    }
    if (paidFrom != 'till_cash' &&
        paidFrom != 'other' &&
        paidFrom != 'payable') {
      throw StateError('An expense is paid from till cash, elsewhere or later');
    }
    final category = await txn.query('expense_categories',
        where: 'id = ? AND active = 1', whereArgs: [categoryId], limit: 1);
    if (category.isEmpty) throw StateError('Expense category not found');

    int? shiftId;
    if (paidFrom == 'till_cash') {
      final shifts = await txn.query('shifts',
          where: 'status = ?',
          whereArgs: ['open'],
          orderBy: 'start_time DESC',
          limit: 1);
      if (shifts.isEmpty) {
        throw StateError('Open a shift before paying from till cash');
      }
      shiftId = shifts.first['id'] as int;
    }
    final now = DateTime.now().toIso8601String();
    final eventAtUtc = DateTime.now().toUtc().toIso8601String();
    final expenseId = await txn.insert('expenses', {
      'uuid': uuid,
      'shift_id': shiftId,
      'category_id': categoryId,
      'amount_minor': amount.minorUnits,
      'paid_from': paidFrom,
      'note': note,
      'photo_path': photoPath,
      'staff_id': staffId,
      'approved_by': approvedBy,
      'staff_name': staffName,
      'created_at': now,
    });
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'expense',
      sourceType: 'expense',
      sourceId: expenseId,
      occurredAtUtc: eventAtUtc,
      cashOutMinor: paidFrom == 'till_cash' ? amount.minorUnits : 0,
      operatingExpenseMinor: amount.minorUnits,
      payableDeltaMinor: paidFrom == 'payable' ? amount.minorUnits : 0,
      metadata: <String, Object?>{
        'paid_from': paidFrom,
        'category_id': categoryId,
      },
    );
    return expenseId;
  }

  Future<int> recordExpensePayment({
    required String uuid,
    required int expenseId,
    required Money amount,
    required String paymentMethod,
    String? reference,
    int? shiftId,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) => recordExpensePaymentInTransaction(
          txn,
          uuid: uuid,
          expenseId: expenseId,
          amount: amount,
          paymentMethod: paymentMethod,
          reference: reference,
          shiftId: shiftId,
        ));
  }

  /// Pays an expense within [txn]. Never opens its own transaction.
  Future<int> recordExpensePaymentInTransaction(
    Transaction txn, {
    required String uuid,
    required int expenseId,
    required Money amount,
    required String paymentMethod,
    String? reference,
    int? shiftId,
  }) async {
    if (uuid.trim().isEmpty) throw ArgumentError.value(uuid, 'uuid');
    if (amount.minorUnits <= 0) {
      throw StateError('An expense payment must be more than zero');
    }
    if (!<String>{'cash', 'mpesa', 'bank_transfer'}.contains(paymentMethod)) {
      throw StateError('Unsupported expense payment method');
    }
    final expenses = await txn.query(
      'expenses',
      columns: <String>['amount_minor', 'paid_from', 'status'],
      where: 'id = ?',
      whereArgs: [expenseId],
      limit: 1,
    );
    if (expenses.isEmpty || expenses.first['status'] != 'posted') {
      throw StateError('Expense not found or already voided');
    }
    if (expenses.first['paid_from'] != 'payable') {
      throw StateError('Only unpaid expenses can receive a payment');
    }
    final paidRows = await txn.rawQuery(
      'SELECT COALESCE(SUM(amount_minor), 0) AS total '
      'FROM expense_payments WHERE expense_id = ?',
      [expenseId],
    );
    final paid = (paidRows.first['total'] as num?)?.toInt() ?? 0;
    final expenseAmount = (expenses.first['amount_minor'] as num).toInt();
    if (paid + amount.minorUnits > expenseAmount) {
      throw StateError('That payment exceeds the expense payable');
    }

    int? resolvedShiftId = shiftId;
    if (paymentMethod == 'cash') {
      if (resolvedShiftId == null) {
        final shifts = await txn.query(
          'shifts',
          where: 'status = ?',
          whereArgs: ['open'],
          orderBy: 'start_time DESC',
          limit: 1,
        );
        if (shifts.isEmpty) {
          throw StateError('Open a shift before paying cash');
        }
        resolvedShiftId = shifts.first['id'] as int;
      } else {
        final shifts = await txn.query(
          'shifts',
          where: 'id = ? AND status = ?',
          whereArgs: [resolvedShiftId, 'open'],
        );
        if (shifts.isEmpty) throw StateError('Shift is not open');
      }
    }

    final now = DateTime.now().toIso8601String();
    final paymentId = await txn.insert('expense_payments', {
      'uuid': uuid,
      'expense_id': expenseId,
      'amount_minor': amount.minorUnits,
      'payment_method': paymentMethod,
      'reference': reference,
      'shift_id': resolvedShiftId,
      'created_at': now,
    });
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'expense_payment',
      sourceType: 'expense_payment',
      sourceId: paymentId,
      occurredAtUtc: DateTime.parse(now).toUtc().toIso8601String(),
      cashOutMinor: amount.minorUnits,
      payableDeltaMinor: -amount.minorUnits,
      metadata: <String, Object?>{
        'expense_id': expenseId,
        'payment_method': paymentMethod,
        'shift_id': resolvedShiftId,
      },
    );
    return paymentId;
  }

  Future<void> voidExpense(int expenseId) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) => voidExpenseInTransaction(txn, expenseId));
  }

  /// Voids an expense within [txn]. Never opens its own transaction.
  Future<void> voidExpenseInTransaction(Transaction txn, int expenseId) async {
    final rows = await txn.query('expenses',
        columns: ['shift_id', 'status', 'amount_minor', 'paid_from'],
        where: 'id = ?',
        whereArgs: [expenseId],
        limit: 1);
    if (rows.isEmpty) throw StateError('Expense not found');
    if (rows.first['status'] != 'posted') {
      throw StateError('Expense is already voided');
    }
    if (rows.first['paid_from'] == 'payable') {
      final payments = await txn.rawQuery(
        'SELECT COUNT(*) AS count FROM expense_payments WHERE expense_id = ?',
        [expenseId],
      );
      if ((payments.first['count'] as num).toInt() > 0) {
        throw StateError('A paid payable expense cannot be voided');
      }
    }
    final shiftId = rows.first['shift_id'] as int?;
    if (shiftId != null) {
      final shifts = await txn.query('shifts',
          columns: ['status'], where: 'id = ?', whereArgs: [shiftId], limit: 1);
      if (shifts.isNotEmpty && shifts.first['status'] != 'open') {
        throw StateError('A closed shift cannot be changed');
      }
    }
    await txn.update('expenses', {'status': 'voided'},
        where: 'id = ?', whereArgs: [expenseId]);
    final amountMinor = (rows.first['amount_minor'] as num).toInt();
    final paidFrom = rows.first['paid_from'] as String;
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'expense_void',
      sourceType: 'expense',
      sourceId: expenseId,
      occurredAtUtc: DateTime.now().toUtc().toIso8601String(),
      cashInMinor: paidFrom == 'till_cash' ? amountMinor : 0,
      operatingExpenseMinor: -amountMinor,
      payableDeltaMinor: paidFrom == 'payable' ? -amountMinor : 0,
      metadata: <String, Object?>{'paid_from': paidFrom},
    );
  }

  /// Creates a cost pool within [txn]. Never opens its own transaction.
  Future<int> createCostPoolInTransaction(
    Transaction txn, {
    required String uuid,
    required String name,
    required String poolType,
    String? note,
    String? units,
    Money? initialCost,
    Money? totalCost,
    Money? cost,
    Money? costAmount,
    double? initialQuantity,
    String paidFrom = 'other',
    String entryType = 'purchase',
    String? description,
  }) async {
    if (uuid.trim().isEmpty || name.trim().isEmpty) {
      throw StateError('A cost pool needs an id and a name');
    }
    if (poolType != 'lot' &&
        poolType != 'rolling_stock' &&
        poolType != 'bale') {
      throw StateError('A cost pool is a lot, rolling stock or bale');
    }
    final resolvedCost = initialCost ?? totalCost ?? cost ?? costAmount;
    final int? initialQuantityMicrounits =
        initialQuantity == null ? null : (initialQuantity * 1000000).round();
    if (initialQuantity != null &&
        (!initialQuantity.isFinite ||
            initialQuantity <= 0 ||
            initialQuantity > 9000000000000 ||
            initialQuantityMicrounits! <= 0)) {
      throw StateError('Starting quantity must be greater than zero');
    }
    if ((resolvedCost?.minorUnits ?? 0) < 0) {
      throw StateError('A pool cost cannot be negative');
    }
    final poolId = await txn.insert('cost_pools', {
      'uuid': uuid,
      'name': name.trim(),
      'pool_type': poolType,
      'note': note,
      'units': units,
      'remaining_quantity_microunits': initialQuantityMicrounits,
      'created_at': DateTime.now().toIso8601String(),
    });
    if (resolvedCost != null && resolvedCost.minorUnits > 0) {
      await addCostPoolEntryInTransaction(
        txn,
        uuid: '$uuid-entry',
        poolId: poolId,
        entryType: entryType,
        amount: resolvedCost,
        paidFrom: paidFrom,
        description: description ?? note,
      );
    }
    return poolId;
  }

  /// Creates a cost pool, opening its own transaction.
  Future<int> createCostPool({
    required String uuid,
    required String name,
    required String poolType,
    String? note,
    String? units,
    Money? initialCost,
    Money? totalCost,
    Money? cost,
    Money? costAmount,
    double? initialQuantity,
    String paidFrom = 'other',
    String entryType = 'purchase',
    String? description,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) => createCostPoolInTransaction(
          txn,
          uuid: uuid,
          name: name,
          poolType: poolType,
          note: note,
          units: units,
          initialCost: initialCost,
          totalCost: totalCost,
          cost: cost,
          costAmount: costAmount,
          initialQuantity: initialQuantity,
          paidFrom: paidFrom,
          entryType: entryType,
          description: description,
        ));
  }

  /// Adds a cost pool entry within [txn]. Never opens its own transaction.
  Future<int> addCostPoolEntryInTransaction(
    Transaction txn, {
    required String uuid,
    required int poolId,
    required String entryType,
    required Money amount,
    String paidFrom = 'other',
    String? description,
  }) async {
    const entryTypes = <String>{
      'purchase',
      'transport',
      'packaging',
      'sorting',
      'other',
    };
    if (!entryTypes.contains(entryType)) {
      throw StateError('Unknown cost-pool entry');
    }
    if (paidFrom != 'till_cash' &&
        paidFrom != 'other' &&
        paidFrom != 'credit') {
      throw StateError('A pool cost is paid from cash, elsewhere or credit');
    }
    if (amount.minorUnits <= 0) {
      throw StateError('A cost-pool entry must be more than zero');
    }
    final pools = await txn.query('cost_pools',
        where: "id = ? AND status = 'open'", whereArgs: [poolId], limit: 1);
    if (pools.isEmpty) throw StateError('Cost pool not found or closed');
    final now = DateTime.now().toIso8601String();
    final entryId = await txn.insert('cost_pool_entries', {
      'uuid': uuid,
      'pool_id': poolId,
      'entry_type': entryType,
      'amount_minor': amount.minorUnits,
      'paid_from': paidFrom,
      'description': description,
      'created_at': now,
    });
    await txn.rawUpdate(
      'UPDATE cost_pools SET invested_minor = invested_minor + ? WHERE id = ?',
      [amount.minorUnits, poolId],
    );
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'cost_pool_entry',
      sourceType: 'cost_pool_entry',
      sourceId: entryId,
      occurredAtUtc: DateTime.now().toUtc().toIso8601String(),
      cashOutMinor: paidFrom == 'till_cash' ? amount.minorUnits : 0,
      payableDeltaMinor: paidFrom == 'credit' ? amount.minorUnits : 0,
      metadata: <String, Object?>{
        'pool_id': poolId,
        'entry_type': entryType,
        'paid_from': paidFrom,
      },
    );
    return entryId;
  }

  /// Adds a cost pool entry, opening its own transaction.
  Future<int> addCostPoolEntry({
    required String uuid,
    required int poolId,
    required String entryType,
    required Money amount,
    String paidFrom = 'other',
    String? description,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) => addCostPoolEntryInTransaction(
          txn,
          uuid: uuid,
          poolId: poolId,
          entryType: entryType,
          amount: amount,
          paidFrom: paidFrom,
          description: description,
        ));
  }

  Future<int> adjustCostPoolInvestmentInTransaction(
    Transaction txn, {
    required String uuid,
    required int poolId,
    required Money amount,
    required bool increase,
    required String paidFrom,
    required String reason,
  }) async {
    if (uuid.trim().isEmpty) throw ArgumentError.value(uuid, 'uuid');
    if (amount.minorUnits <= 0) {
      throw StateError('An adjustment must be more than zero');
    }
    if (!<String>{'till_cash', 'other', 'credit'}.contains(paidFrom)) {
      throw StateError('Choose a valid adjustment source');
    }
    if (reason.trim().isEmpty) {
      throw StateError('Explain the cost adjustment');
    }
    final rows = await txn.query(
      'cost_pools',
      where: "id = ? AND status = 'open'",
      whereArgs: <Object?>[poolId],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Cost pool not found or closed');
    final pool = rows.first;
    final int invested = (pool['invested_minor'] as num?)?.toInt() ?? 0;
    final int recovered = (pool['recovered_minor'] as num?)?.toInt() ?? 0;
    final int writtenOff = (pool['written_off_minor'] as num?)?.toInt() ?? 0;
    final int remainingQuantity =
        (pool['remaining_quantity_microunits'] as num?)?.toInt() ?? 0;
    if (increase && remainingQuantity == 0) {
      throw StateError(
        'Add a remaining quantity basis before increasing pool cost',
      );
    }
    if (!increase && amount.minorUnits > invested - recovered - writtenOff) {
      throw StateError(
        'The adjustment cannot reduce cost already allocated to sales',
      );
    }

    final int direction = increase ? 1 : -1;
    final int amountMinor = amount.minorUnits;
    final int entryId = await txn.insert('cost_pool_entries', <String, Object?>{
      'uuid': uuid,
      'pool_id': poolId,
      'entry_type': increase ? 'adjustment_increase' : 'adjustment_decrease',
      'amount_minor': amountMinor,
      'paid_from': paidFrom,
      'description': reason.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
    await txn.rawUpdate(
      'UPDATE cost_pools SET invested_minor = invested_minor + ? WHERE id = ?',
      <Object?>[direction * amountMinor, poolId],
    );
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'cost_pool_entry',
      sourceType: 'cost_pool_entry',
      sourceId: entryId,
      occurredAtUtc: DateTime.now().toUtc().toIso8601String(),
      cashInMinor: !increase && paidFrom == 'till_cash' ? amountMinor : 0,
      cashOutMinor: increase && paidFrom == 'till_cash' ? amountMinor : 0,
      payableDeltaMinor: paidFrom == 'credit' ? direction * amountMinor : 0,
      metadata: <String, Object?>{
        'pool_id': poolId,
        'entry_type': increase ? 'adjustment_increase' : 'adjustment_decrease',
        'paid_from': paidFrom,
        'reason': reason.trim(),
      },
    );
    return entryId;
  }

  Future<int> adjustCostPoolQuantityInTransaction(
    Transaction txn, {
    required String uuid,
    required int poolId,
    required double quantity,
    required bool increase,
    required String reason,
    required String staffName,
    int? staffId,
  }) async {
    if (uuid.trim().isEmpty) throw ArgumentError.value(uuid, 'uuid');
    if (!quantity.isFinite || quantity <= 0 || quantity > 9000000000000) {
      throw StateError('Quantity adjustment must be more than zero');
    }
    if (reason.trim().isEmpty) {
      throw StateError('Explain the quantity adjustment');
    }
    final int deltaMicrounits = (quantity * 1000000).round();
    if (deltaMicrounits <= 0) {
      throw StateError('Quantity must be at least one millionth of a unit');
    }
    final rows = await txn.query(
      'cost_pools',
      where: "id = ? AND status = 'open'",
      whereArgs: <Object?>[poolId],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Cost pool not found or closed');
    final pool = rows.first;
    final int? current =
        (pool['remaining_quantity_microunits'] as num?)?.toInt();
    final int currentMicrounits = current ?? 0;
    if (!increase && (current == null || deltaMicrounits > current)) {
      throw StateError('Quantity adjustment exceeds the remaining quantity');
    }
    final int nextMicrounits =
        currentMicrounits + (increase ? deltaMicrounits : -deltaMicrounits);
    final int invested = (pool['invested_minor'] as num?)?.toInt() ?? 0;
    final int recovered = (pool['recovered_minor'] as num?)?.toInt() ?? 0;
    final int writtenOff = (pool['written_off_minor'] as num?)?.toInt() ?? 0;
    final int remainingCost = invested - recovered - writtenOff;
    final int writtenOffCost = !increase && currentMicrounits > 0
        ? (deltaMicrounits == currentMicrounits
            ? remainingCost
            : DatabaseHelper.roundHalfUp(
                remainingCost * deltaMicrounits / currentMicrounits,
              ))
        : 0;
    await txn.update(
      'cost_pools',
      <String, Object?>{
        'remaining_quantity_microunits': nextMicrounits,
        if (writtenOffCost > 0)
          'written_off_minor': writtenOff + writtenOffCost,
      },
      where: 'id = ?',
      whereArgs: <Object?>[poolId],
    );
    final adjustmentId =
        await txn.insert('cost_pool_quantity_adjustments', <String, Object?>{
      'uuid': uuid,
      'pool_id': poolId,
      'delta_quantity_microunits':
          increase ? deltaMicrounits : -deltaMicrounits,
      'cost_minor': writtenOffCost,
      'reason': reason.trim(),
      'staff_id': staffId,
      'staff_name': staffName.trim().isEmpty ? 'Owner' : staffName.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'cost_pool_quantity_adjustment',
      sourceType: 'cost_pool_quantity_adjustment',
      sourceId: adjustmentId,
      occurredAtUtc: DateTime.now().toUtc().toIso8601String(),
      cogsMinor: writtenOffCost,
      inventoryDeltaMilliunits:
          ((increase ? deltaMicrounits : -deltaMicrounits) / 1000).round(),
      metadata: <String, Object?>{
        'pool_id': poolId,
        'reason': reason.trim(),
      },
    );
    return adjustmentId;
  }

  Future<List<Map<String, dynamic>>> getCostPools({
    bool includeCancelled = false,
  }) async =>
      (await DatabaseHelper.instance.database).query(
        'cost_pools',
        where: includeCancelled ? null : "status != 'cancelled'",
        orderBy: 'created_at DESC, id DESC',
      );

  Future<List<Map<String, dynamic>>> getCostPoolEntries(int poolId) async =>
      (await DatabaseHelper.instance.database).query('cost_pool_entries',
          where: 'pool_id = ?',
          whereArgs: [poolId],
          orderBy: 'created_at DESC, id DESC');

  Future<List<Map<String, dynamic>>> getExpenses({int? shiftId}) async {
    final db = await DatabaseHelper.instance.database;
    if (shiftId != null) {
      return db.query('expenses',
          where: 'shift_id = ?',
          whereArgs: [shiftId],
          orderBy: 'created_at DESC');
    }
    return db.query('expenses', orderBy: 'created_at DESC');
  }

  /// Records a till movement within [txn]. Never opens its own transaction.
  Future<int> recordTillMovementInTransaction(
    Transaction txn, {
    required String uuid,
    required int shiftId,
    required String movementType,
    required Money amount,
    required String staffName,
    int? staffId,
    String? note,
  }) async {
    if (uuid.trim().isEmpty) throw ArgumentError.value(uuid, 'uuid');
    if (!<String>{'cash_in', 'cash_drop', 'float_adjustment'}
        .contains(movementType)) {
      throw StateError('Unknown till movement');
    }
    if (amount.minorUnits == 0) {
      throw StateError('A till movement must be more than zero');
    }
    final shifts = await txn.query('shifts',
        where: 'id = ? AND status = ?', whereArgs: [shiftId, 'open']);
    if (shifts.isEmpty) throw StateError('Shift is not open');
    final now = DateTime.now().toIso8601String();
    final movementId = await txn.insert('till_movements', {
      'uuid': uuid,
      'shift_id': shiftId,
      'movement_type': movementType,
      'amount_minor': amount.minorUnits,
      'note': note,
      'staff_id': staffId,
      'staff_name': staffName,
      'created_at': now,
    });
    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'till_movement',
      sourceType: 'till_movement',
      sourceId: movementId,
      occurredAtUtc: DateTime.now().toUtc().toIso8601String(),
      cashInMinor: amount.minorUnits > 0 ? amount.minorUnits : 0,
      cashOutMinor: amount.minorUnits < 0 ? -amount.minorUnits : 0,
      metadata: <String, Object?>{'movement_type': movementType},
    );
    return movementId;
  }

  /// Records a till movement, opening its own transaction.
  Future<int> recordTillMovement({
    required String uuid,
    required int shiftId,
    required String movementType,
    required Money amount,
    required String staffName,
    int? staffId,
    String? note,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) => recordTillMovementInTransaction(
          txn,
          uuid: uuid,
          shiftId: shiftId,
          movementType: movementType,
          amount: amount,
          staffName: staffName,
          staffId: staffId,
          note: note,
        ));
  }

  /// Posts a stock receipt within [txn]. Never opens its own transaction.
  Future<int> postStockReceiptInTransaction(
    Transaction txn, {
    required List<StockReceiptLine> lines,
    int? supplierId,
    String? supplierRef,
    String? supplierPin,
    String? etimsInvoiceRef,
    int? inputVatMinor,
    String taxEvidenceStatus = 'needs_review',
    String? note,
    required String staffName,
    int? staffId,
    DateTime? receivedAt,
    String costingMode = 'weighted_average',
    int? purchaseOrderId,
    String paidFrom = 'till_cash',
    String? supplierDueDate,
  }) async {
    if (costingMode != 'weighted_average' && costingMode != 'last_cost') {
      throw ArgumentError.value(
          costingMode, 'costingMode', 'must be weighted_average or last_cost');
    }
    if (lines.isEmpty) {
      throw StateError('A delivery must contain at least one line');
    }
    if (paidFrom != 'till_cash' &&
        paidFrom != 'credit' &&
        paidFrom != 'other') {
      throw StateError('Invalid paid_from value');
    }
    final String now = (receivedAt ?? DateTime.now()).toIso8601String();
    int totalCost = 0;
    final List<
            ({StockReceiptLine line, int oldCost, int newCost, int? poLineId})>
        costs =
        <({StockReceiptLine line, int oldCost, int newCost, int? poLineId})>[];
    final int receiptId = await txn.insert('stock_receipts', {
      'supplier_id': supplierId,
      'supplier_ref': supplierRef,
      'supplier_pin': supplierPin,
      'etims_invoice_ref': etimsInvoiceRef,
      'input_vat_minor': inputVatMinor,
      'tax_evidence_status': taxEvidenceStatus,
      'received_at': now,
      'staff_id': staffId,
      'staff_name': staffName,
      'total_cost_minor': 0,
      'paid_from': paidFrom,
      'supplier_due_date': supplierDueDate,
      'status': 'posted',
      'note': note,
      'purchase_order_id': purchaseOrderId,
      'synced_to_backend': 0,
    });

    final poLines = purchaseOrderId == null
        ? const <Map<String, Object?>>[]
        : await txn.query('purchase_order_lines',
            where: 'purchase_order_id = ?', whereArgs: [purchaseOrderId]);
    if (purchaseOrderId != null && poLines.isEmpty) {
      throw StateError('Purchase order not found');
    }
    final poRemaining = <int, double>{
      for (final row in poLines)
        (row['id'] as num).toInt(): (row['qty'] as num).toDouble() -
            ((row['received_qty'] as num?)?.toDouble() ?? 0),
    };

    for (final StockReceiptLine line in lines) {
      if (line.qty <= 0) {
        throw StateError('A received quantity must be more than zero');
      }
      final List<Map<String, Object?>> product = await txn.query(
        'products',
        columns: <String>[
          'id',
          'cost_price',
          'stock_qty',
          'track_variants',
          'track_expiry',
        ],
        where: 'id = ?',
        whereArgs: [line.productId],
        limit: 1,
      );
      if (product.isEmpty) {
        throw StateError('That product is not in the catalogue');
      }
      final tracksExpiry =
          (product.first['track_expiry'] as num?)?.toInt() == 1;
      if (tracksExpiry && line.expiryDate == null) {
        throw StateError('An expiry date is required for ${line.productName}');
      }
      if (tracksExpiry &&
          !line.expiryDate!.isAfter(receivedAt ?? DateTime.now())) {
        throw StateError('The expiry date must be after the received date');
      }
      int? matchedPoLineId;
      if (purchaseOrderId != null) {
        final matches = poLines.where((row) =>
            (row['product_id'] as num).toInt() == line.productId &&
            (line.purchaseOrderLineId == null ||
                (row['id'] as num).toInt() == line.purchaseOrderLineId) &&
            (poRemaining[(row['id'] as num).toInt()] ?? 0) >
                DatabaseHelper.qtyEpsilon);
        if (matches.isEmpty) {
          throw StateError('Product is not on the purchase order');
        }
        final poLine = matches.first;
        matchedPoLineId = (poLine['id'] as num).toInt();
        final remaining = poRemaining[matchedPoLineId] ?? 0;
        if (line.qty > remaining + DatabaseHelper.qtyEpsilon) {
          throw StateError('Received quantity exceeds the purchase order');
        }
        poRemaining[matchedPoLineId] = remaining - line.qty;
      }
      final int oldCost = (product.first['cost_price'] as num?)?.toInt() ?? 0;
      final int newCost;
      if (costingMode == 'weighted_average') {
        newCost = DatabaseHelper.weightedAverageCost(
          onHandMinor: oldCost,
          onHandQty: (product.first['stock_qty'] as num?)?.toDouble() ?? 0,
          incomingQty: line.qty,
          incomingMinor: line.unitCost.minorUnits,
        );
      } else {
        newCost = line.unitCost.minorUnits;
      }
      final int lineCost = (line.unitCost.minorUnits * line.qty).round();
      totalCost += lineCost;
      costs.add((
        line: line,
        oldCost: oldCost,
        newCost: newCost,
        poLineId: matchedPoLineId
      ));

      final double balance = await DatabaseHelper.instance
          .productBalanceAfter(txn, line.productId);
      await DatabaseHelper.instance.writeStockMovement(
        txn: txn,
        productId: line.productId,
        variantId: line.variantId,
        type: StockMovementType.receipt,
        qtyDelta: line.qty,
        unitCostMinor: newCost,
        referenceType: 'stock_receipt',
        referenceId: receiptId,
        staffId: staffId,
        staffName: staffName,
        note: 'Received',
        balanceAfter: balance,
        createdAt: now,
      );
      await CustomerRepository.instance.restoreStockCount(
        txn,
        productId: line.productId,
        variantId: line.variantId,
        units: line.qty,
      );
    }

    await txn.update('stock_receipts', {'total_cost_minor': totalCost},
        where: 'id = ?', whereArgs: [receiptId]);
    if (paidFrom == 'credit' && supplierId != null && totalCost > 0) {
      await txn.insert('supplier_payables', <String, Object?>{
        'uuid': DatabaseHelper.newUuid(),
        'supplier_id': supplierId,
        'receipt_id': receiptId,
        'amount_minor': totalCost,
        'due_date': supplierDueDate,
        'created_at': now,
      });
    }

    for (final ({
      StockReceiptLine line,
      int oldCost,
      int newCost,
      int? poLineId
    }) cost in costs) {
      await txn.insert('stock_receipt_items', {
        'receipt_id': receiptId,
        'product_id': cost.line.productId,
        'variant_id': cost.line.variantId,
        'product_name': cost.line.productName,
        'qty': cost.line.qty,
        'unit_cost_minor': cost.line.unitCost.minorUnits,
        'line_cost_minor':
            (cost.line.unitCost.minorUnits * cost.line.qty).round(),
        'old_cost_minor': cost.oldCost,
        'new_cost_minor': cost.newCost,
        'expiry_date': cost.line.expiryDate?.toIso8601String(),
        'batch_code': cost.line.batchCode,
        'purchase_order_line_id': cost.poLineId,
      });
      if (cost.line.expiryDate != null) {
        final expiry = cost.line.expiryDate!;
        final endOfDay =
            DateTime(expiry.year, expiry.month, expiry.day, 23, 59, 59, 999);
        await txn.insert('stock_batches', {
          'uuid': DatabaseHelper.newUuid(),
          'product_id': cost.line.productId,
          'variant_id': cost.line.variantId,
          'batch_code': cost.line.batchCode,
          'receipt_id': receiptId,
          'received_at': now,
          'expires_at': endOfDay.toIso8601String(),
          'qty_remaining': cost.line.qty,
          'unit_cost_minor': cost.line.unitCost.minorUnits,
          'status': 'active',
        });
      }
      await txn.insert('product_cost_history', {
        'product_id': cost.line.productId,
        'variant_id': cost.line.variantId,
        'effective_at': now,
        'old_cost_minor': cost.oldCost,
        'new_cost_minor': cost.newCost,
        'reason': 'receipt',
        'receipt_id': receiptId,
      });
      await txn.rawUpdate(
        'UPDATE products SET cost_price = ?, updated_at = ? WHERE id = ?',
        <Object?>[cost.newCost, now, cost.line.productId],
      );
    }

    if (purchaseOrderId != null) {
      for (final line in lines) {
        final allocation = costs.firstWhere((c) => identical(c.line, line));
        final lineId = allocation.poLineId;
        if (lineId == null) continue;
        await txn.rawUpdate(
          'UPDATE purchase_order_lines SET received_qty = received_qty + ? '
          'WHERE id = ? AND purchase_order_id = ?',
          [line.qty, lineId, purchaseOrderId],
        );
      }
      final remaining = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM purchase_order_lines '
        'WHERE purchase_order_id = ? AND received_qty < qty',
        [purchaseOrderId],
      );
      await txn.update(
        'purchase_orders',
        {
          'status': ((remaining.first['c'] as num?)?.toInt() ?? 0) == 0
              ? 'received'
              : 'partial',
          'synced_to_backend': 0,
        },
        where: 'id = ?',
        whereArgs: [purchaseOrderId],
      );
    }

    await appendFinancialEventInTransaction(
      txn: txn,
      eventType: 'purchase',
      sourceType: 'stock_receipt',
      sourceId: receiptId,
      occurredAtUtc: DateTime.parse(now).toUtc().toIso8601String(),
      cashOutMinor: paidFrom == 'till_cash' ? totalCost : 0,
      payableDeltaMinor: paidFrom == 'credit' ? totalCost : 0,
      inventoryDeltaMilliunits: lines.fold<int>(
        0,
        (sum, line) => sum + (line.qty * 1000).round(),
      ),
      metadata: <String, Object?>{
        'supplier_id': supplierId,
        'purchase_order_id': purchaseOrderId,
        'line_count': lines.length,
        'costing_mode': costingMode,
      },
    );

    return receiptId;
  }

  /// Posts a stock receipt, opening its own transaction.
  Future<int> postStockReceipt({
    required List<StockReceiptLine> lines,
    int? supplierId,
    String? supplierRef,
    String? supplierPin,
    String? etimsInvoiceRef,
    int? inputVatMinor,
    String taxEvidenceStatus = 'needs_review',
    String? note,
    required String staffName,
    int? staffId,
    DateTime? receivedAt,
    String costingMode = 'weighted_average',
    int? purchaseOrderId,
    String paidFrom = 'till_cash',
    String? supplierDueDate,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) => postStockReceiptInTransaction(
          txn,
          lines: lines,
          supplierId: supplierId,
          supplierRef: supplierRef,
          supplierPin: supplierPin,
          etimsInvoiceRef: etimsInvoiceRef,
          inputVatMinor: inputVatMinor,
          taxEvidenceStatus: taxEvidenceStatus,
          note: note,
          staffName: staffName,
          staffId: staffId,
          receivedAt: receivedAt,
          costingMode: costingMode,
          purchaseOrderId: purchaseOrderId,
          paidFrom: paidFrom,
          supplierDueDate: supplierDueDate,
        ));
  }

  Future<int> recordSupplierPayment({
    required int payableId,
    required Money amount,
    required String paymentMethod,
    required String staffName,
    int? staffId,
    int? shiftId,
    String? reference,
  }) async {
    if (amount.minorUnits <= 0) {
      throw StateError('A supplier payment must be more than zero');
    }
    if (!<String>{'cash', 'mpesa', 'bank_transfer'}.contains(paymentMethod)) {
      throw StateError('Unsupported supplier payment method');
    }
    final db = await DatabaseHelper.instance.database;
    return db.transaction<int>((txn) async {
      final rows = await txn.rawQuery('''
        SELECT p.id, p.uuid, p.supplier_id, p.amount_minor, r.status,
               COALESCE(SUM(a.amount_minor), 0) AS paid_minor
        FROM supplier_payables p
        JOIN stock_receipts r ON r.id = p.receipt_id
        LEFT JOIN supplier_payment_allocations a ON a.payable_id = p.id
        WHERE p.id = ?
        GROUP BY p.id
      ''', <Object?>[payableId]);
      if (rows.isEmpty || rows.first['status'] != 'posted') {
        throw StateError('That supplier payable is not open');
      }
      final payable = rows.first;
      final amountMinor = (payable['amount_minor'] as num).toInt();
      final paidMinor = (payable['paid_minor'] as num?)?.toInt() ?? 0;
      if (paidMinor + amount.minorUnits > amountMinor) {
        throw StateError('That payment exceeds the supplier payable');
      }

      int? resolvedShiftId = shiftId;
      if (paymentMethod == 'cash') {
        if (resolvedShiftId == null) {
          final shifts = await txn.query(
            'shifts',
            where: 'status = ?',
            whereArgs: <Object?>['open'],
            orderBy: 'start_time DESC',
            limit: 1,
          );
          if (shifts.isEmpty) {
            throw StateError('Open a shift before paying cash');
          }
          resolvedShiftId = (shifts.first['id'] as num).toInt();
        } else {
          final shifts = await txn.query(
            'shifts',
            where: 'id = ? AND status = ?',
            whereArgs: <Object?>[resolvedShiftId, 'open'],
          );
          if (shifts.isEmpty) throw StateError('Shift is not open');
        }
      }

      final now = DateTime.now().toIso8601String();
      final paymentId = await txn.insert('supplier_payments', {
        'uuid': DatabaseHelper.newUuid(),
        'supplier_id': payable['supplier_id'],
        'amount_minor': amount.minorUnits,
        'payment_method': paymentMethod,
        'reference': reference,
        'shift_id': resolvedShiftId,
        'staff_id': staffId,
        'staff_name': staffName,
        'created_at': now,
        'synced_to_backend': 0,
      });
      await txn.insert('supplier_payment_allocations', {
        'payment_id': paymentId,
        'payable_id': payableId,
        'amount_minor': amount.minorUnits,
      });
      await appendFinancialEventInTransaction(
        txn: txn,
        eventType: 'supplier_payment',
        sourceType: 'supplier_payment',
        sourceId: paymentId,
        occurredAtUtc: DateTime.parse(now).toUtc().toIso8601String(),
        cashOutMinor: amount.minorUnits,
        payableDeltaMinor: -amount.minorUnits,
        metadata: <String, Object?>{
          'supplier_id': payable['supplier_id'],
          'payable_id': payableId,
          'payment_method': paymentMethod,
          'shift_id': resolvedShiftId,
        },
      );
      return paymentId;
    });
  }
}
