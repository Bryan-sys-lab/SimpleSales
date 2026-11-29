import 'backend_service.dart';
import 'telemetry_service.dart';

/// The owner-controlled server copy described by the release-1 sync contract.
///
/// This service is deliberately an allowlist of operational/business records:
/// catalogue, staff, sales, books, stock, customer credit, business context,
/// and encrypted backup. Business context uses its own strict tenant endpoint;
/// it is not added to the backup payload or commercial contribution pipeline.
/// Keeping this boundary named makes a future commercial contributor harder to
/// accidentally wire into the owner backup path.
class OwnerBusinessSyncService {
  const OwnerBusinessSyncService._();

  static const List<String> ownerBusinessDomains = <String>[
    'catalogue',
    'staff',
    'sales',
    'sale_evidence',
    'financial_evidence',
    'customer_credit',
    'laybys',
    'exchanges',
    'shifts',
    'stock_cups',
    'returns',
    'receipts',
    'reordering',
    'stock_movements',
    'expenses_and_till_movements',
    'drawer_events',
    'operational_records',
    'incoming_payments',
    'encrypted_full_backup',
    'cost_pools',
    'owner_transactions',
    'business_context',
  ];

  static Future<OwnerBusinessSyncReport> run() async {
    final completed = <String>[];
    final failed = <OwnerBusinessSyncFailure>[];

    Future<void> attempt(String domain, Future<void> Function() action) async {
      try {
        await action();
        completed.add(domain);
      } catch (error) {
        failed.add(OwnerBusinessSyncFailure(domain, error.toString()));
      }
    }

    await attempt('catalogue', () async {
      await BackendService.syncProductsToBackend();
      await BackendService.pullProductsFromBackend();
      await BackendService.pullVariantsFromBackend();
    });
    await attempt('staff', () async {
      await BackendService.syncStaffToBackend();
      await BackendService.pullStaffFromBackend();
    });
    await attempt('sales', () async {
      await BackendService.syncSalesToBackend();
    });
    await attempt('sale_evidence', BackendService.syncSaleEvidenceToBackend);
    await attempt(
        'financial_evidence', BackendService.syncFinancialEvidenceToBackend);
    await attempt('customer_credit', () async {
      await BackendService.syncCustomersAndCreditToBackend();
      await BackendService.pullCustomersAndCreditFromBackend();
    });
    await attempt('laybys', BackendService.syncLaybysToBackend);
    await attempt('exchanges', BackendService.syncExchangesToBackend);
    await attempt('shifts', BackendService.syncShiftsToBackend);
    await attempt('stock_cups', () async {
      await BackendService.syncShotCupsToBackend();
      await BackendService.pullShotCupsFromBackend();
    });
    await attempt('returns', BackendService.syncReturnsToBackend);
    await attempt('receipts', BackendService.syncReceiptsToBackend);
    await attempt('reordering', BackendService.syncReorderingToBackend);
    await attempt(
        'stock_movements', BackendService.syncStockMovementsToBackend);
    await attempt('expenses_and_till_movements',
        BackendService.syncExpensesAndTillMovementsToBackend);
    await attempt('drawer_events', BackendService.syncDrawerEventsToBackend);
    await attempt('operational_records',
        BackendService.pullOperationalRecordsFromBackend);
    await attempt('incoming_payments', () async {
      await BackendService.syncIncomingMpesaClaims();
      await BackendService.pullIncomingMpesaToLocal();
    });
    await attempt(
        'encrypted_full_backup', BackendService.syncFullBackupToBackend);
    await attempt('cost_pools', () async {
      await BackendService.syncCostPoolsToBackend();
      await BackendService.pullCostPoolsFromBackend();
    });
    await attempt('owner_transactions', () async {
      await BackendService.syncOwnerTransactionsToBackend();
      await BackendService.pullOwnerTransactionsFromBackend();
    });
    await attempt(
        'business_context', BackendService.syncLocalBusinessContextToBackend);

    for (final domain in completed) {
      telemetry.recordOwnerSyncResult(domain, succeeded: true);
    }
    for (final failure in failed) {
      telemetry.recordOwnerSyncResult(failure.domain, succeeded: false);
    }

    return OwnerBusinessSyncReport(
      completed: List<String>.unmodifiable(completed),
      failed: List<OwnerBusinessSyncFailure>.unmodifiable(failed),
    );
  }
}

class OwnerBusinessSyncFailure {
  const OwnerBusinessSyncFailure(this.domain, this.message);

  final String domain;
  final String message;
}

class OwnerBusinessSyncReport {
  const OwnerBusinessSyncReport(
      {required this.completed, required this.failed});

  final List<String> completed;
  final List<OwnerBusinessSyncFailure> failed;

  bool get succeeded => failed.isEmpty;
}
