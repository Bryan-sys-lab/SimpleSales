import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'package:duka_pos/services/auto_sync_service.dart';
import 'package:duka_pos/services/workspace_service.dart';

class _RecordingWorkmanagerPlatform extends WorkmanagerPlatform {
  final List<String> cancelledNames = <String>[];
  final List<String> registeredPeriodicNames = <String>[];

  @override
  Future<void> initialize(
    Function callbackDispatcher, {
    @Deprecated(
        'Use WorkmanagerDebug handlers instead. This parameter has no effect.')
    bool isInDebugMode = false,
  }) async {}

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    cancelledNames.add(uniqueName);
  }

  @override
  Future<void> registerPeriodicTask(
    String uniqueName,
    String taskName, {
    Duration? frequency,
    Duration? flexInterval,
    Map<String, dynamic>? inputData,
    Duration? initialDelay,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    BackoffPolicy? backoffPolicy,
    Duration? backoffPolicyDelay,
    String? tag,
    ForegroundServiceConfig? foregroundServiceConfig,
  }) async {
    registeredPeriodicNames.add(uniqueName);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('automatic backup sync defaults on for a new workspace', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WorkspaceService.activeKey: 'new-shop',
    });

    expect(await AutoSyncService.enabled, isTrue);
  });

  test('automatic backup sync preference belongs to the active shop', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WorkspaceService.activeKey: 'shop-a',
      AutoSyncService.enabledKeyForWorkspace('shop-a'): true,
      AutoSyncService.enabledKeyForWorkspace('shop-b'): false,
    });

    expect(await AutoSyncService.enabled, isTrue);

    await WorkspaceService.setActiveWorkspace('shop-b');
    expect(await AutoSyncService.enabled, isFalse);
  });

  test('the old global preference is adopted once by the active shop',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WorkspaceService.activeKey: 'shop-a',
      'automatic_backup_sync_enabled': true,
    });

    expect(await AutoSyncService.enabled, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('automatic_backup_sync_enabled'), isNull);
    expect(
      prefs.getBool(AutoSyncService.enabledKeyForWorkspace('shop-a')),
      isTrue,
    );
  });

  test('the recovery jitter slot is stable and scoped to each shop', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WorkspaceService.activeKey: 'shop-a',
      AutoSyncService.jitterSeedKeyForWorkspace('shop-a'): 12345,
      AutoSyncService.jitterSeedKeyForWorkspace('shop-b'): 67890,
    });

    final prefs = await SharedPreferences.getInstance();
    expect(
      AutoSyncService.jitterSecondsForSeed(
        prefs.getInt(AutoSyncService.jitterSeedKeyForWorkspace('shop-a'))!,
      ),
      AutoSyncService.jitterSecondsForSeed(12345),
    );

    await WorkspaceService.setActiveWorkspace('shop-b');
    expect(
      prefs.getInt(AutoSyncService.jitterSeedKeyForWorkspace('shop-b')),
      67890,
    );
    expect(
      AutoSyncService.jitterSecondsForSeed(12345),
      isNot(AutoSyncService.jitterSecondsForSeed(67890)),
    );
  });

  test('startup cancels the legacy background backup job even when disabled',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WorkspaceService.activeKey: 'shop-a',
      AutoSyncService.enabledKeyForWorkspace('shop-a'): false,
    });

    Workmanager();
    final WorkmanagerPlatform previousPlatform = WorkmanagerPlatform.instance;
    final _RecordingWorkmanagerPlatform platform =
        _RecordingWorkmanagerPlatform();
    WorkmanagerPlatform.instance = platform;
    addTearDown(() => WorkmanagerPlatform.instance = previousPlatform);

    await AutoSyncService.start();

    expect(platform.cancelledNames, <String>['auto_backup']);
    expect(platform.registeredPeriodicNames, isEmpty);
  });
}
