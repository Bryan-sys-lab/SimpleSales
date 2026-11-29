import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:duka_pos/services/telemetry_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('owner sync outcomes are telemetry but do not change app activity', () async {
    final service = TelemetryService();
    await service.initialized;

    final activityAt = DateTime.utc(2026, 11, 29, 10);
    service.record(name: 'sale_recorded', at: activityAt);
    await Future<void>.delayed(Duration.zero);
    final lastActiveDate = service.lastActiveDate;

    service.recordOwnerSyncResult('sales', succeeded: false);
    await Future<void>.delayed(Duration.zero);

    expect(service.events.first.name, 'owner_sync_failure');
    expect(service.events.first.route, '/sync/sales');
    expect(service.events.first.detail, isNull);
    expect(service.lastUserActivityAt, activityAt);
    expect(service.lastActiveDate, lastActiveDate);
    service.dispose();
  });

  test('owner sync telemetry ignores invalid domain tokens', () async {
    final service = TelemetryService();
    await service.initialized;

    service.recordOwnerSyncResult('sales/with-private-data', succeeded: false);
    await Future<void>.delayed(Duration.zero);

    expect(service.events, isEmpty);
    service.dispose();
  });
}
