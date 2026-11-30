import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:duka_pos/services/account_access_revocation_service.dart';
import 'package:duka_pos/services/app_state.dart';
import 'package:duka_pos/services/workspace_service.dart';

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  test('revocation is persisted and signs out the affected active workspace',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      WorkspaceService.activeKey: 'workspace-1',
      WorkspaceService.registryKey: jsonEncode(<String, Object>{
        'workspace-1': <String, String>{'tenantId': 'tenant-1'},
      }),
    });
    final state = AppState()..currentStaffName = 'Owner';
    final signedOut = Completer<void>();
    state.addListener(() {
      if (!state.isSignedIn && !signedOut.isCompleted) {
        signedOut.complete();
      }
    });

    await AccountAccessRevocationService.recordRevocation(
      tenantId: 'tenant-1',
    );
    await signedOut.future.timeout(const Duration(seconds: 2));

    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList('account_access_revoked_tenants_v1'),
      contains('tenant-1'),
    );
    expect(state.isSignedIn, isFalse);
    state.dispose();
  });
}
