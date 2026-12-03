import 'package:duka_pos/db/database_helper.dart';
import 'package:duka_pos/models/credit.dart';
import 'package:duka_pos/models/notification.dart';
import 'package:duka_pos/services/notification_service.dart';
import 'package:duka_pos/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late DatabaseHelper db;
  late DateTime now;

  setUp(() async {
    DatabaseHelper.resetForTests();
    db = await DatabaseHelper.openInMemoryForTests();
    now = DateTime(2026, 10, 25, 23, 30);
  });

  tearDown(() => DatabaseHelper.resetForTests());

  test('deduplicates and keeps notification text counts-only', () async {
    final service = NotificationService(database: db, clock: () => now);
    const preference = NotificationPreference(
      staffId: 1,
      type: ShopNotificationType.lowStock,
    );
    const candidate = NotificationCandidate(
      type: ShopNotificationType.lowStock,
      dedupeKey: 'low-stock:2026-10-25',
      count: 5,
    );

    final first = await service.schedule(
      staffId: 1,
      role: 'admin',
      preference: preference,
      candidate: candidate,
    );
    final duplicate = await service.schedule(
      staffId: 1,
      role: 'admin',
      preference: preference,
      candidate: candidate,
    );

    expect(first, isNotNull);
    expect(first!.body, '5 low-stock items need attention');
    expect(first.body, isNot(contains('product-name')));
    expect(first.requiresPin, isTrue);
    expect(duplicate, isNull);
  });

  test('quiet hours cross midnight', () async {
    final service = NotificationService(database: db, clock: () => now);
    const preference = NotificationPreference(
      staffId: 1,
      type: ShopNotificationType.shiftOpen,
      quietStartMinutes: 22 * 60,
      quietEndMinutes: 6 * 60,
    );
    final result = await service.schedule(
      staffId: 1,
      role: 'cashier',
      preference: preference,
      candidate: const NotificationCandidate(
        type: ShopNotificationType.shiftOpen,
        dedupeKey: 'shift:1',
        count: 1,
      ),
    );
    expect(result, isNull);
  });

  test('cashiers only receive shift and incoming-payment alerts', () async {
    final service = NotificationService(database: db, clock: () => now);
    const preference = NotificationPreference(
      staffId: 1,
      type: ShopNotificationType.lowStock,
    );
    final result = await service.schedule(
      staffId: 1,
      role: 'cashier',
      preference: preference,
      candidate: const NotificationCandidate(
        type: ShopNotificationType.lowStock,
        dedupeKey: 'low-stock:1',
        count: 2,
      ),
    );
    expect(result, isNull);
  });

  test('local checks are offline-safe and flag a missing off-phone backup',
      () async {
    final service = NotificationService(database: db, clock: () => now);
    final candidates = await service.localCandidates(now: now);
    expect(candidates, hasLength(1));
    expect(candidates.single.type, ShopNotificationType.backupOverdue);
    expect(
      await service.runLocalChecks(staffId: 1, role: 'admin', now: now),
      hasLength(1),
    );
  });

  test('credit follow-up only counts contractually overdue accounts', () async {
    await db.setCreditEnabled(true);
    Future<int> customerId(String uuid) => db.upsertCustomer(Customer(
          uuid: uuid,
          name: uuid,
          creditLimitMinor: 10000,
          createdAt: now.toIso8601String(),
        ));

    final overdueCustomerId = await customerId('overdue');
    final currentCustomerId = await customerId('current');
    final undatedCustomerId = await customerId('undated');
    await db.recordCreditCharge(
      customerId: overdueCustomerId,
      amount: Money.fromMinor(1000),
      dueDate: '2026-10-20',
    );
    await db.recordCreditCharge(
      customerId: overdueCustomerId,
      amount: Money.fromMinor(300),
      dueDate: '2026-10-01',
    );
    await db.recordCreditCharge(
      customerId: currentCustomerId,
      amount: Money.fromMinor(500),
      dueDate: '2026-10-30',
    );
    await db.recordCreditCharge(
      customerId: undatedCustomerId,
      amount: Money.fromMinor(200),
    );
    await (await db.database).update(
      'credit_ledger',
      {'created_at': '2026-07-01T00:00:00.000'},
      where: 'customer_id = ?',
      whereArgs: [undatedCustomerId],
    );

    final candidates = await NotificationService(
      database: db,
      clock: () => now,
    ).localCandidates(now: now);
    final creditCandidate = candidates.singleWhere(
      (candidate) => candidate.type == ShopNotificationType.overdueCredit,
    );
    expect(creditCandidate.count, 1);

    const preference = NotificationPreference(
      staffId: 1,
      type: ShopNotificationType.overdueCredit,
    );
    final notification = await NotificationService(
      database: db,
      clock: () => now,
    ).schedule(
      staffId: 1,
      role: 'admin',
      preference: preference,
      candidate: creditCandidate,
    );
    expect(
      notification!.body,
      '1 account with overdue contractual payment needs attention',
    );
  });
}
