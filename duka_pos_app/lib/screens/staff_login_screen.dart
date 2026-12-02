import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../db/database_helper.dart';
import '../l10n/generated/app_localizations.dart';
import '../models/audit_log.dart';
import '../models/crash_log.dart';
import '../models/models.dart';
import '../routing/routes.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/account_access_revocation_service.dart';
import '../services/backend_service.dart';
import '../services/failure_recorder.dart';
import '../services/security_event_upload_service.dart';
import '../services/staff_credential_cache.dart';
import '../widgets/staff_pin_change_dialog.dart';
import '../services/workspace_service.dart';
import '../theme/app_colors.dart';
import '../utils/pin_rules.dart';
import '../theme/app_spacing.dart';
import '../theme/typography.dart';
import '../ui/components/controls.dart';
import '../ui/components/status.dart';
import '../ui/onboarding_style.dart';

typedef SecurityEventsUploader = Future<void> Function({
  required String tenantId,
  required int staffId,
  required String staffSessionToken,
});

/// The username + password entry point for staff.
///
/// Redesigned to match the product palette: forest primary, electric accent,
/// media window header, and styled actions.
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({
    super.key,
    this.staffLoader,
    this.securityEventRecorder,
    this.securityEventsUploader,
  });

  final Future<List<Staff>> Function()? staffLoader;
  final Future<void> Function(AuditLogEntry event)? securityEventRecorder;
  final SecurityEventsUploader? securityEventsUploader;

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _shopIdController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;
  List<LocalShop> _shops = const <LocalShop>[];
  bool _shopChosen = false;
  bool _askingShop = false;
  bool _shopsLoaded = false;
  String? _activeShopName;

  // The shop ID is always needed for a remote staff login on a device that
  // does not already hold the shop. Show the field whenever there is no active
  // tenant, and also allow entering it manually even when local shops exist.
  bool get _needsShopId =>
      _shopsLoaded && (_shops.isEmpty || _activeShopName == null);

  @override
  void initState() {
    super.initState();
    final AppState appState = context.read<AppState>();
    if (appState.rememberedStaffUsername != null) {
      _usernameController.text = appState.rememberedStaffUsername!;
    }
    _loadShops();
  }

  Future<void> _loadShops() async {
    final shops = await WorkspaceServiceShops.localShops();
    final activeKey = await WorkspaceService.activeWorkspaceKey();
    if (!mounted) return;
    setState(() {
      _shops = shops;
      _shopsLoaded = true;
      _shopChosen = shops.length <= 1;
      final matches = shops.where((shop) => shop.workspaceKey == activeKey);
      _activeShopName = matches.isEmpty ? null : matches.first.shopName;
    });
  }

  Future<LocalShop?> _chooseShop() {
    return showDialog<LocalShop>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).staffLoginChooseShop),
        content: SizedBox(
          width: double.maxFinite,
          height: (_shops.length * 64).clamp(64, 320).toDouble(),
          child: ListView.builder(
            itemCount: _shops.length,
            itemBuilder: (_, index) {
              final shop = _shops[index];
              return ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text(shop.shopName),
                subtitle: Text(
                    shop.isBackendLinked ? 'Connected shop' : 'Offline shop'),
                onTap: () => Navigator.of(dialogContext).pop(shop),
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(context).staffLoginCancel),
          ),
        ],
      ),
    );
  }

  Future<bool> _ensureShopSelected() async {
    if (_shopChosen || _shops.length <= 1) return true;
    if (_askingShop) return false;
    _askingShop = true;
    try {
      final shop = await _chooseShop();
      if (shop == null || !mounted) return false;
      await context.read<AppState>().switchWorkspace(
            shop.workspaceKey,
            signIn: false,
          );
      if (!mounted) return false;
      setState(() {
        _shopChosen = true;
        _activeShopName = shop.shopName;
        _error = null;
      });
      return true;
    } finally {
      _askingShop = false;
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _shopIdController.dispose();
    super.dispose();
  }

  Future<void> _recordSecurityEvent(
    AuditAction action, {
    Staff? staff,
    String? detail,
  }) async {
    final event = AuditLogEntry(
      action: action,
      entity: AuditEntity.staff,
      entityId: staff?.id?.toString(),
      actorId: staff?.id,
      actorName: staff?.name ?? 'Unknown staff',
      detail: detail,
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );
    try {
      final recorder = widget.securityEventRecorder;
      if (recorder != null) {
        await recorder(event);
      } else {
        await DatabaseHelper.instance.recordAudit(event);
      }
    } catch (error, stack) {
      await failureRecorder.record(
        kind: CrashKind.warning,
        message:
            'A staff sign-in event could not be saved (${error.runtimeType}).',
        stack: stack.toString(),
        operation: 'recording a staff sign-in event',
      );
    }
  }

  Future<Staff?> _mergeOnlineStaff(
    Map<String, dynamic>? response,
    Staff? fallback, {
    required String username,
    required String pin,
    String? requestedTenant,
  }) async {
    if (response == null) return fallback;
    if (response['_rejected'] == true) return null;
    final nested = response['staff'];
    final Map<String, dynamic> staffMap =
        nested is Map ? Map<String, dynamic>.from(nested) : response;
    if (staffMap['active'] == false) return null;
    var selectedTenant = await BackendService.tenantId;
    final responseTenant = staffMap['tenant_id'] as String?;
    if (responseTenant == null || responseTenant.isEmpty) return null;
    if (requestedTenant != null &&
        requestedTenant.isNotEmpty &&
        responseTenant != requestedTenant) {
      return null;
    }
    if (selectedTenant == null) {
      final workspaceKey =
          'tenant_${responseTenant.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}';
      await WorkspaceService.register(
        workspaceKey: workspaceKey,
        tenantId: responseTenant,
        shopName: staffMap['shop_name'] as String? ?? 'Shop',
      );
      await WorkspaceService.setActiveWorkspace(workspaceKey);
      selectedTenant = await BackendService.tenantId;
    }
    if (selectedTenant != responseTenant) {
      return null;
    }
    final rawRemoteId = staffMap['remoteId'] ?? staffMap['staff_id'];
    final remoteId = rawRemoteId is String ? rawRemoteId : null;
    if (remoteId == null || remoteId.isEmpty) return null;
    final String fallbackHash = fallback?.pinHash ?? '';
    final bool keepFallbackHash = fallbackHash.startsWith('pbkdf2\$') &&
        !AuthService.needsUpgrade(fallbackHash);
    final String pinHash =
        keepFallbackHash ? fallbackHash : await AuthService.hashPin(pin);
    return DatabaseHelper.instance.mergeAuthenticatedStaff(
      remoteId: remoteId,
      username: username,
      name: staffMap['name'] as String? ?? fallback?.name ?? username,
      role: staffMap['role'] as String? ?? fallback?.role ?? 'cashier',
      pinHash: pinHash,
    );
  }

  Future<void> _requestForgottenPin() async {
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      setState(() => _error = 'Enter your staff username first.');
      return;
    }
    final tenantId = await BackendService.tenantId ??
        (_needsShopId ? _shopIdController.text.trim() : null);
    if (tenantId == null || tenantId.isEmpty) {
      setState(() => _error = 'Select the shop before requesting a PIN reset.');
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Forgot your staff PIN?'),
        content: const Text(
            'Send a private reset request to the shop owner. The owner will give you a temporary PIN, which you should change immediately.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Notify owner')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await BackendService.requestStaffPinReset(
          username: username, tenantId: tenantId);
      if (!mounted) return;
      setState(
          () => _error = 'Request sent. Ask the owner for your temporary PIN.');
    } catch (e, st) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not send the request. Please try again.';
      });
      if (kDebugMode) {
        debugPrint('Staff PIN reset request failed: $e\n$st');
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _loading) return;
    if (!kIsWeb && !await _ensureShopSelected()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final String username = _usernameController.text.trim();
      final String password = _passwordController.text.trim();
      final String shopIdField = _shopIdController.text.trim().toLowerCase();
      String? activeTenant;
      if (!kIsWeb) {
        try {
          activeTenant = await BackendService.tenantId;
        } catch (e) {
          activeTenant = null;
          if (kDebugMode) {
            debugPrint('[StaffLogin] Failed to read active tenant: $e');
          }
        }
      }
      final String? requestedTenant =
          activeTenant ?? (shopIdField.isNotEmpty ? shopIdField : null);
      final accessAllowed =
          await AccountAccessRevocationService.maySignInToWorkspace(
        workspaceKey: await WorkspaceService.activeWorkspaceKey(),
        tenantIdOverride: requestedTenant,
      );
      if (!mounted) return;
      if (!accessAllowed) {
        await _recordSecurityEvent(
          AuditAction.staffLoginDenied,
          detail: 'Client-reported: cached account access denied',
        );
        setState(() =>
            _error = AppLocalizations.of(context).loginAccountAccessRevoked);
        return;
      }
      if (kDebugMode) {
        debugPrint(
          '[StaffLogin] submit mode=${kIsWeb ? 'web' : 'native'}',
        );
      }

      if (kIsWeb) {
        if (requestedTenant == null || requestedTenant.isEmpty) {
          setState(() => _error = 'Enter your Shop ID to continue.');
          return;
        }
        final Map<String, dynamic>? backendResponse =
            await BackendService.authenticateStaff(
          username: username,
          pin: password,
          tenantId: requestedTenant,
        );
        final bool rejected =
            BackendService.isAuthoritativeStaffAuthenticationRejection(
          backendResponse,
        );
        final bool transportFailure =
            backendResponse?['_transportFailure'] == true;
        final bool success = !rejected &&
            !transportFailure &&
            backendResponse != null &&
            backendResponse.isNotEmpty;
        if (!mounted) return;
        setState(() {
          _error = success
              ? 'Staff credentials were verified, but sign-in is unavailable in this browser.'
              : transportFailure
                  ? AppLocalizations.of(context).loginNetworkError
                  : AppLocalizations.of(context).loginWrongCredentials;
        });
        return;
      }

      final String userKey = username;
      if (await AuthService.isTillLockedOut()) {
        final Duration? remaining = await AuthService.tillLockoutRemaining();
        if (!mounted) return;
        setState(
            () => _error = 'Too many wrong PINs on this till. Try again in '
                '${remaining?.inSeconds ?? 0}s.');
        return;
      }
      if (await AuthService.isLockedOut(userKey)) {
        final Duration? remaining = await AuthService.lockoutRemaining(userKey);
        if (!mounted) return;
        setState(() => _error =
            'Too many wrong PINs. Try again in ${remaining?.inSeconds ?? 0}s.');
        return;
      }

      final List<Staff> localStaff = await (widget.staffLoader?.call() ??
          DatabaseHelper.instance.getStaff());
      Map<String, dynamic>? onlineResponse;
      Staff? staff = localStaff.cast<Staff?>().firstWhere(
            (Staff? s) => s?.username?.toLowerCase() == username.toLowerCase(),
            orElse: () => null,
          );
      final Staff? attemptedStaff = staff;
      final bool localPinVerified =
          staff != null && await AuthService.verifyPin(password, staff.pinHash);
      if (requestedTenant == null && (staff == null || !localPinVerified)) {
        setState(() => _error = 'Enter the shop ID supplied by the owner.');
        return;
      }

      if (staff != null && localPinVerified) {
        await AuthService.recordSuccess(userKey);
        if (AuthService.needsUpgrade(staff.pinHash) && staff.id != null) {
          final upgradedHash = await AuthService.hashPin(password);
          await DatabaseHelper.instance.updateStaffPin(staff.id!, upgradedHash);
          staff = Staff(
            id: staff.id,
            name: staff.name,
            username: staff.username,
            pinHash: upgradedHash,
            active: staff.active,
            remoteId: staff.remoteId,
            role: staff.role,
          );
        }
        if (requestedTenant != null) {
          try {
            if (!mounted) return;
            final backendResponse = await BackendService.authenticateStaff(
              username: username,
              pin: password,
              tenantId: requestedTenant,
            );
            onlineResponse = backendResponse;
            if (BackendService.isAuthoritativeStaffAuthenticationRejection(
                backendResponse)) {
              final diagnostics = backendResponse?['_diagnostics'];
              final statusCode =
                  diagnostics is Map ? diagnostics['statusCode'] : null;
              if (staff.id != null &&
                  (statusCode == 401 ||
                      statusCode == 403 ||
                      statusCode == 423)) {
                await StaffCredentialCache.clearSessionAndOfflineLease(
                    staff.id!);
                if (localPinVerified &&
                    (statusCode == 401 || statusCode == 403)) {
                  await AccountAccessRevocationService.recordStaffRevocation(
                    tenantId: requestedTenant,
                    staffId: staff.id!,
                  );
                  onlineResponse?['_accessRevoked'] = true;
                }
              }
              staff = null;
            } else if (backendResponse?['_transportFailure'] == true ||
                backendResponse == null ||
                backendResponse.isEmpty) {
              final lease = staff.id == null
                  ? null
                  : await StaffCredentialCache.readOfflineLease(staff.id!);
              final leaseExpiresAt =
                  DateTime.tryParse((lease?['expiresAt'] as String?) ?? '');
              final staffRevoked = staff.id != null &&
                  await AccountAccessRevocationService.isStaffRevoked(
                    tenantId: requestedTenant,
                    staffId: staff.id!,
                  );
              final leaseValid = !staffRevoked &&
                  lease != null &&
                  leaseExpiresAt != null &&
                  leaseExpiresAt.isAfter(DateTime.now());
              if (!leaseValid) {
                staff = null;
                await AuthService.recordFailure(userKey);
              }
            } else {
              final merged = await _mergeOnlineStaff(backendResponse, staff,
                  username: username,
                  pin: password,
                  requestedTenant: requestedTenant);
              if (merged != null) {
                staff = merged;
                if (staff.id != null) {
                  await AccountAccessRevocationService.clearStaffRevocation(
                    tenantId: requestedTenant,
                    staffId: staff.id!,
                  );
                }
              }
            }
          } catch (error, stack) {
            if (kDebugMode) {
              debugPrint(
                'Remote staff authentication check failed: $error\n$stack',
              );
            }
          }
        }
      } else {
        if (!mounted) return;
        final backendResponse = await BackendService.authenticateStaff(
          username: username,
          pin: password,
          tenantId: requestedTenant,
        );
        onlineResponse = backendResponse;
        if (backendResponse?['_transportFailure'] == true) {
          staff = null;
          await AuthService.recordFailure(userKey);
        } else {
          staff = await _mergeOnlineStaff(backendResponse, null,
              username: username,
              pin: password,
              requestedTenant: requestedTenant);
          if (staff == null) {
            await AuthService.recordFailure(userKey);
          } else {
            await AuthService.recordSuccess(userKey);
            if (requestedTenant != null && staff.id != null) {
              await AccountAccessRevocationService.clearStaffRevocation(
                tenantId: requestedTenant,
                staffId: staff.id!,
              );
            }
          }
        }
      }

      if (staff == null) {
        final diagnostics = onlineResponse?['_diagnostics'];
        final remotelyLockedOut =
            diagnostics is Map && diagnostics['statusCode'] == 423;
        await _recordSecurityEvent(
          AuditAction.staffLoginDenied,
          staff: attemptedStaff,
          detail: onlineResponse?['_transportFailure'] == true
              ? 'Client-reported: backend unavailable during sign-in'
              : null,
        );
        if (remotelyLockedOut ||
            await AuthService.isTillLockedOut() ||
            await AuthService.isLockedOut(userKey)) {
          await _recordSecurityEvent(
            AuditAction.staffLoginLocked,
            staff: attemptedStaff,
            detail: onlineResponse?['_transportFailure'] == true
                ? 'Client-reported: local sign-in lockout'
                : null,
          );
        }
        if (!mounted) return;
        setState(() {
          _error = remotelyLockedOut
              ? 'Too many wrong PINs. Try again later.'
              : onlineResponse?['_accessRevoked'] == true
                  ? AppLocalizations.of(context).loginAccountAccessRevoked
                  : onlineResponse?['_transportFailure'] == true
                      ? AppLocalizations.of(context).loginNetworkError
                      : AppLocalizations.of(context).loginWrongCredentials;
        });
        return;
      }

      if (!mounted) return;
      final int staffId =
          staff.id ?? context.read<AppState>().rememberedStaffId ?? 0;
      final sessionToken = onlineResponse?['session_token'];
      if (sessionToken is String &&
          sessionToken.isNotEmpty &&
          staff.id != null) {
        await StaffCredentialCache.storeSessionToken(staff.id!, sessionToken);
      }
      await _recordSecurityEvent(
        AuditAction.staffLoginSucceeded,
        staff: staff,
        detail: requestedTenant != null &&
                (onlineResponse == null ||
                    onlineResponse['_transportFailure'] == true)
            ? 'Client-reported: offline sign-in lease'
            : null,
      );
      if (requestedTenant != null && staff.id != null) {
        unawaited(_uploadPendingSecurityEvents(
          tenantId: requestedTenant,
          staffId: staff.id!,
          sessionToken: sessionToken,
        ));
      }
      await StaffCredentialCache.cacheStaffCredentials(
        staffId,
        username,
        password,
      );
      if (!mounted) return;
      await context.read<AppState>().rememberStaff(staff);
      if (!mounted) return;
      context.read<AppState>().signInAsStaff(staff);
      if (onlineResponse?['session_token'] is String &&
          staff.id != null &&
          !await StaffCredentialCache.pinPromptSeen(staff.id!)) {
        await StaffCredentialCache.markPinPromptSeen(staff.id!);
        if (!mounted) return;
        final changeNow = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Keep your PIN private'),
            content: const Text(
                'For your security, change the temporary or shared PIN now. Do not share your staff PIN with anyone, including the owner.'),
            actions: <Widget>[
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Later')),
              FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Change PIN')),
            ],
          ),
        );
        if (changeNow == true && mounted) {
          await showStaffPinChangeDialog(context, context.read<AppState>());
        }
      }
    } catch (e, st) {
      if (!mounted) return;
      if (kDebugMode) {
        debugPrint('[StaffLogin] submit exception: ${e.runtimeType}: $e');
        debugPrint(st.toString());
      }
      setState(() {
        _error = AppLocalizations.of(context).loginNetworkError;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _uploadPendingSecurityEvents({
    required String tenantId,
    required int staffId,
    required Object? sessionToken,
  }) async {
    try {
      final token = sessionToken is String && sessionToken.isNotEmpty
          ? sessionToken
          : await StaffCredentialCache.readSessionToken(staffId);
      if (token == null || token.isEmpty) return;
      final uploader = widget.securityEventsUploader;
      if (uploader != null) {
        await uploader(
          tenantId: tenantId,
          staffId: staffId,
          staffSessionToken: token,
        );
      } else {
        await SecurityEventUploadService.instance.uploadPending(
          tenantId: tenantId,
          staffSessionToken: token,
        );
      }
    } catch (error, stack) {
      await failureRecorder.record(
        kind: CrashKind.warning,
        message:
            'Queued sign-in activity could not be uploaded (${error.runtimeType}).',
        stack: stack.toString(),
        operation: 'uploading queued sign-in activity',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppSpacing spacing = AppSpacing.of(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppColors colors = AppColors.of(context);
    final TextTheme type = AppTypography.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.all(spacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    OnboardStyle.header(
                      context: context,
                      onSignIn: () => context.go(Routes.welcome),
                      colors: colors,
                      spacing: spacing,
                      type: type,
                    ),
                    SizedBox(height: spacing.lg),
                    OnboardStyle.window(
                      context: context,
                      image: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              colors.surface,
                              colors.surfaceSunken
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Center(
                          child: Icon(Icons.person_outline,
                              size: 56, color: colors.accent),
                        ),
                      ),
                      badgeIcon: Icons.person_outline,
                      label: 'STAFF',
                      title: l10n.staffLoginTitle,
                      body: _activeShopName != null
                          ? 'Signing in to $_activeShopName'
                          : 'Sign in to your shop',
                      type: type,
                      colors: colors,
                      spacing: spacing,
                    ),
                    SizedBox(height: spacing.lg),
                    if (_shopsLoaded) ...<Widget>[
                      TextFormField(
                        controller: _shopIdController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.none,
                        decoration: const InputDecoration(
                          labelText: 'Shop ID',
                          helperText: 'Ask the owner for the verified shop ID',
                          prefixIcon: Icon(Icons.storefront_outlined),
                        ),
                        validator: (String? value) {
                          final String v = (value ?? '').trim();
                          if (_shops.isEmpty && v.isEmpty) {
                            return 'Shop ID is required on a new device';
                          }
                          return null;
                        },
                      ),
                      SizedBox(height: spacing.md),
                    ],
                    TextFormField(
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.text,
                      textCapitalization: TextCapitalization.none,
                      autofillHints: const <String>[AutofillHints.username],
                      decoration: InputDecoration(
                        labelText: l10n.staffUsernameLabel,
                        prefixIcon: const Icon(Icons.person_outline),
                      ),
                      validator: (String? value) =>
                          (value == null || value.trim().isEmpty)
                              ? l10n.fieldRequired('') as String?
                              : null,
                    ),
                    SizedBox(height: spacing.md),
                    TextFormField(
                      controller: _passwordController,
                      textInputAction: TextInputAction.done,
                      obscureText: _obscurePassword,
                      keyboardType: TextInputType.number,
                      autofillHints: const <String>[AutofillHints.password],
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(
                            PinRules.staffLoginMaxLength),
                      ],
                      decoration: InputDecoration(
                        labelText: l10n.staffPasswordLabel,
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                      ),
                      validator: (String? value) {
                        final String pin = (value ?? '').trim();
                        if (pin.isEmpty) {
                          return l10n.fieldRequired('') as String?;
                        }
                        if (!PinRules.isStaffLoginPin(pin)) {
                          return l10n.validationPinMustBeFourOrSixDigits;
                        }
                        return null;
                      },
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    SizedBox(height: spacing.md),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _loading ? null : _requestForgottenPin,
                        child: Text(l10n.staffForgotPinNotifyOwner),
                      ),
                    ),
                    if (_error != null)
                      PersistentBanner(
                        message: _error!,
                        icon: Icons.error_outline,
                        tone: StatusTone.danger,
                      ),
                    SizedBox(height: spacing.md),
                    OnboardStyle.primaryButton(
                      context: context,
                      onPressed: _loading ? null : _submit,
                      label:
                          _loading ? 'Signing in...' : l10n.loginSignInAction,
                      colors: colors,
                      spacing: spacing,
                    ),
                    SizedBox(height: spacing.md),
                    OnboardStyle.link(
                      context: context,
                      onPressed:
                          _loading ? null : () => context.go(Routes.login),
                      label: l10n.backToPinPadAction,
                      colors: colors,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
