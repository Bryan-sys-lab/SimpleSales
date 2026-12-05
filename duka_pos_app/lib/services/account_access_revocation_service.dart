import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'identity_service.dart';
import 'workspace_service.dart';

class AccountAccessRevocation {
  const AccountAccessRevocation({
    required this.tenantId,
    this.staffId,
  });

  final String? tenantId;
  final int? staffId;
}

class AccountAccessRevocationService {
  static const _revokedTenantsKey = 'account_access_revoked_tenants_v1';
  static const _revokedAccountKey = 'account_access_revoked_v1';
  static const _revokedStaffKey = 'staff_access_revoked_profiles_v1';
  static const _lastRevalidatedKey = 'account_access_last_revalidated_v1';
  static const _offlineGrace = Duration(hours: 12);

  static final StreamController<AccountAccessRevocation> _events =
      StreamController<AccountAccessRevocation>.broadcast();
  static final Set<String> _revokedTenantIdsInMemory = <String>{};
  static final Set<String> _revokedStaffProfilesInMemory = <String>{};
  static bool _accountRevokedInMemory = false;

  static Stream<AccountAccessRevocation> get changes => _events.stream;

  static Future<void> recordRevocation({required String? tenantId}) async {
    final normalizedTenantId = tenantId?.trim();
    final tenant = normalizedTenantId == null || normalizedTenantId.isEmpty
        ? null
        : normalizedTenantId;
    if (tenant == null) {
      _accountRevokedInMemory = true;
    } else {
      _revokedTenantIdsInMemory.add(tenant);
    }
    _events.add(AccountAccessRevocation(tenantId: tenant));

    final prefs = await SharedPreferences.getInstance();
    if (tenant == null) {
      await prefs.setBool(_revokedAccountKey, true);
      return;
    }
    final revokedTenants =
        prefs.getStringList(_revokedTenantsKey) ?? <String>[];
    if (!revokedTenants.contains(tenant)) {
      revokedTenants.add(tenant);
      await prefs.setStringList(_revokedTenantsKey, revokedTenants);
    }
  }

  static Future<void> recordStaffRevocation({
    required String tenantId,
    required int staffId,
  }) async {
    final key = _staffProfileKey(tenantId, staffId);
    _revokedStaffProfilesInMemory.add(key);
    _events.add(
      AccountAccessRevocation(tenantId: tenantId, staffId: staffId),
    );
    final prefs = await SharedPreferences.getInstance();
    final revokedProfiles = prefs.getStringList(_revokedStaffKey) ?? <String>[];
    if (!revokedProfiles.contains(key)) {
      revokedProfiles.add(key);
      await prefs.setStringList(_revokedStaffKey, revokedProfiles);
    }
  }

  static Future<bool> isStaffRevoked({
    required String tenantId,
    required int staffId,
  }) async {
    final key = _staffProfileKey(tenantId, staffId);
    if (_revokedStaffProfilesInMemory.contains(key)) return true;
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_revokedStaffKey) ?? <String>[]).contains(key);
  }

  static Future<void> clearStaffRevocation({
    required String tenantId,
    required int staffId,
  }) async {
    final key = _staffProfileKey(tenantId, staffId);
    final prefs = await SharedPreferences.getInstance();
    final revokedProfiles = prefs.getStringList(_revokedStaffKey) ?? <String>[];
    revokedProfiles.remove(key);
    await prefs.setStringList(_revokedStaffKey, revokedProfiles);
    _revokedStaffProfilesInMemory.remove(key);
  }

  static Future<bool> maySignInToWorkspace({
    required String workspaceKey,
    String? tenantIdOverride,
  }) async {
    try {
      final tenantId = tenantIdOverride ?? await _tenantIdFor(workspaceKey);
      final prefs = await SharedPreferences.getInstance();
      final revokedTenants =
          prefs.getStringList(_revokedTenantsKey) ?? <String>[];
      final accountRevoked = _accountRevokedInMemory ||
          (prefs.getBool(_revokedAccountKey) ?? false);
      final tenantRevoked = tenantId != null &&
          (_revokedTenantIdsInMemory.contains(tenantId) ||
              revokedTenants.contains(tenantId));
      if (accountRevoked || tenantRevoked) {
        if (tenantId == null || tenantId.isEmpty) return false;

        final account = await IdentityService.me(tenantId: tenantId);
        final activeTenants = account?['tenants'];
        final isActive = activeTenants is List &&
            activeTenants.any(
              (tenant) => tenant is Map && tenant['id'] == tenantId,
            );
        if (!isActive) return false;

        revokedTenants.remove(tenantId);
        await prefs.setStringList(_revokedTenantsKey, revokedTenants);
        await prefs.remove(_revokedAccountKey);
        _revokedTenantIdsInMemory.remove(tenantId);
        _accountRevokedInMemory = false;
        await prefs.setString(
            _lastRevalidatedKey, DateTime.now().toIso8601String());
        return true;
      }

      final now = DateTime.now();
      final lastRaw = prefs.getString(_lastRevalidatedKey);
      final last = lastRaw == null ? null : DateTime.tryParse(lastRaw);
      final needsRevalidation =
          last == null || now.difference(last) > _offlineGrace;
      if (needsRevalidation && await IdentityService.isOnline()) {
        final account = await IdentityService.me(tenantId: tenantId);
        if (tenantId != null && tenantId.isNotEmpty) {
          final activeTenants = account?['tenants'];
          final isActive = account != null &&
              activeTenants is List &&
              activeTenants.any(
                (tenant) => tenant is Map && tenant['id'] == tenantId,
              );
          if (!isActive) {
            await recordRevocation(tenantId: tenantId);
            return false;
          }
        } else if (account == null) {
          await recordRevocation(tenantId: null);
          return false;
        }
        await prefs.setString(_lastRevalidatedKey, now.toIso8601String());
      }
      return true;
    } catch (error, stackTrace) {
      debugPrint(
          'Could not revalidate account access: $error\n$stackTrace');
      // Offline-first: keep cached access when the backend cannot be reached.
      return true;
    }
  }

  static Future<String?> _tenantIdFor(String workspaceKey) async {
    final registry = await WorkspaceService.registry();
    final tenantId = registry[workspaceKey]?['tenantId'];
    if (tenantId != null && tenantId.isNotEmpty) return tenantId;
    if (workspaceKey == WorkspaceService.legacyKey &&
        await WorkspaceService.activeWorkspaceKey() == workspaceKey) {
      return WorkspaceService.activeTenantId();
    }
    return null;
  }

  static String _staffProfileKey(String tenantId, int staffId) =>
      '$tenantId#$staffId';
}
