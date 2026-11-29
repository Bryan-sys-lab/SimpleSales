import 'package:workmanager/workmanager.dart';

/// Completes legacy WorkManager jobs without touching SQLite.
///
/// Older releases ran backups and syncs from this headless isolate. The app
/// now resumes overdue work on its main isolate when it next opens.
@pragma('vm:entry-point')
void autoBackupDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    return true;
  });
}
