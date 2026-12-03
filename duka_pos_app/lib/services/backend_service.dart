import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter/foundation.dart'
    show debugPrint, kDebugMode, kReleaseMode, visibleForTesting;
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/local/synchronization/outbox_repository.dart';
import '../db/database_helper.dart';
import '../models/models.dart';
import '../models/stock_movement.dart';
import '../models/session_renewal.dart';
import 'etims/etims_service.dart';
import 'encrypted_backup_service.dart';
import 'identity_service.dart';
import 'row_scope.dart';
import 'account_access_revocation_service.dart';
import 'workspace_service.dart';
import 'staff_credential_cache.dart';
import 'auth_service.dart';
import 'product_image_store.dart';
import 'portfolio_kpis.dart';
import 'cross_shop_activity.dart';
import 'analytics.dart';
import '../models/incoming_payment.dart';
import '../models/merchant_data_share.dart';
import '../models/tax_entity.dart';
import '../utils/money.dart';
import '../utils/crypto_utils.dart';
import '../profile/shop_profile.dart';
import '../profile/business_context.dart';
import '../profile/commercial_consent.dart';

/// Why a verification step failed.
///
/// One enum rather than strings in the exceptions, because the message a shop
/// sees is a translation decision and the cause is a fact: "the code is wrong,
/// three attempts left" and "the code expired, ask for a new one" are different
/// situations with different next steps, and translating at the throw site
/// would put the locale in the wrong layer.
enum VerificationFailure {
  /// The backend has no realm credentials or no EmailJS keys.
  notConfigured,

  /// The identity server could not be reached.
  identityUnavailable,

  /// The code was created but the email never went out.
  emailUnavailable,

  /// The code ran out of time.
  expired,

  /// The code, or the PIN, was wrong.
  invalidCode,

  /// Five wrong attempts burnt the code.
  tooManyAttempts,

  /// Three codes in fifteen minutes; the mailbox is being protected.
  tooManyCodes,

  /// The supplied access voucher is invalid, expired, or already redeemed.
  invalidVoucher,

  /// The account has no shop and none was supplied to create one.
  shopSetupRequired,

  /// No signal, DNS failure, or the server is down.
  network,

  /// Anything else. Rendered as the generic link failure.
  unknown,
}

/// A failed verification step, carrying the cause and the state the UI needs
/// to say something useful.
class VerificationException implements Exception {
  const VerificationException(this.failure, {this.attemptsRemaining});

  final VerificationFailure failure;
  final int? attemptsRemaining;

  @override
  String toString() => 'VerificationException($failure)';
}

/// Why a Forgot-PIN step could not complete.
enum PinResetFailure {
  /// No network: the reset cannot be attempted offline, by design.
  offline,

  /// The server did not answer in time.
  timeout,

  /// Too many attempts: the rate limit is running.
  tooManyAttempts,

  /// The code was wrong or has expired.
  codeRejected,

  /// The email is not on any account on this backend.
  emailUnknown,

  /// The request step did not return a challenge to confirm against.
  challengeMissing,

  /// Anything else the server said.
  server,
}

/// Thrown by the Forgot-PIN steps so the dialog can name the cause.
class PinResetException implements Exception {
  const PinResetException(this.failure);

  final PinResetFailure failure;

  @override
  String toString() => 'PinResetException($failure)';
}

/// Where the code was sent, and for how long it is still good.
class VerificationChallenge {
  const VerificationChallenge({
    required this.challengeId,
    required this.maskedEmail,
    required this.expiresInSeconds,
  });

  factory VerificationChallenge.fromJson(Map<String, dynamic> json) =>
      VerificationChallenge(
        challengeId: json['challenge_id'] as String? ?? '',
        maskedEmail: json['email'] as String? ?? '',
        expiresInSeconds: (json['expires_in_seconds'] as num?)?.toInt() ?? 0,
      );

  final String challengeId;
  final String maskedEmail;
  final int expiresInSeconds;
}

/// What a verified identity means to the till: which shop, and the session to
/// call the backend with.
class VerifiedIdentity {
  const VerifiedIdentity({
    required this.tenantId,
    required this.shopName,
  });

  factory VerifiedIdentity.fromJson(Map<String, dynamic> json) =>
      VerifiedIdentity(
        tenantId: json['tenant_id'] as String? ?? '',
        shopName: json['shop_name'] as String? ?? '',
      );

  /// The shop the account runs.
  final String tenantId;

  /// What the shop is called.
  final String shopName;
}

class SubscriptionEntitlement {
  const SubscriptionEntitlement(
      {required this.allowed,
      required this.status,
      this.reason,
      this.priceMinor,
      this.discountPercent = 0,
      this.currency = 'KES',
      this.billingInterval = 'monthly',
      this.currentPeriodEnd,
      this.whatsappUrl,
      this.discountVoucherDurationMonths,
      this.availableVoucherType,
      this.availableVoucherDurationMonths,
      this.availableVoucherDiscountPercent,
      this.claimedVoucherType,
      this.claimedVoucherDurationMonths,
      this.claimedVoucherDiscountPercent,
      this.paymentMethod,
      this.checkout});
  factory SubscriptionEntitlement.fromJson(Map<String, dynamic> json) =>
      SubscriptionEntitlement(
        allowed: json['allowed'] == true,
        status: json['status'] as String? ?? 'pending',
        reason: json['reason'] as String?,
        priceMinor: (json['priceMinor'] as num?)?.toInt(),
        discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
        currency: json['currency'] as String? ?? 'KES',
        billingInterval: json['billingInterval'] as String? ?? 'monthly',
        currentPeriodEnd: json['currentPeriodEnd'] as String?,
        whatsappUrl: json['whatsappUrl'] as String?,
        discountVoucherDurationMonths:
            (json['discountVoucherDurationMonths'] as num?)?.toInt(),
        availableVoucherDurationMonths:
            (json['availableVoucherDurationMonths'] as num?)?.toInt(),
      );
  SubscriptionEntitlement copyWith({
    String? whatsappUrl,
    SubscriptionPaymentMethod? paymentMethod,
    SubscriptionCheckoutPreview? checkout,
    String? availableVoucherType,
    int? availableVoucherDurationMonths,
    int? availableVoucherDiscountPercent,
    String? claimedVoucherType,
    int? claimedVoucherDurationMonths,
    int? claimedVoucherDiscountPercent,
  }) =>
      SubscriptionEntitlement(
        allowed: allowed,
        status: status,
        reason: reason,
        priceMinor: priceMinor,
        discountPercent: discountPercent,
        currency: currency,
        billingInterval: billingInterval,
        currentPeriodEnd: currentPeriodEnd,
        whatsappUrl: whatsappUrl ?? this.whatsappUrl,
        paymentMethod: paymentMethod ?? this.paymentMethod,
        checkout: checkout ?? this.checkout,
        discountVoucherDurationMonths: discountVoucherDurationMonths,
        availableVoucherType: availableVoucherType ?? this.availableVoucherType,
        availableVoucherDurationMonths: availableVoucherDurationMonths ??
            this.availableVoucherDurationMonths,
        availableVoucherDiscountPercent: availableVoucherDiscountPercent ??
            this.availableVoucherDiscountPercent,
        claimedVoucherType: claimedVoucherType ?? this.claimedVoucherType,
        claimedVoucherDurationMonths:
            claimedVoucherDurationMonths ?? this.claimedVoucherDurationMonths,
        claimedVoucherDiscountPercent:
            claimedVoucherDiscountPercent ?? this.claimedVoucherDiscountPercent,
      );
  final bool allowed;
  final String status;
  final String? reason;
  final int? priceMinor;
  final int discountPercent;
  final String currency;
  final String billingInterval;
  final String? currentPeriodEnd;
  final String? whatsappUrl;
  final SubscriptionPaymentMethod? paymentMethod;
  final SubscriptionCheckoutPreview? checkout;
  final int? discountVoucherDurationMonths;
  final String? availableVoucherType;
  final int? availableVoucherDurationMonths;
  final int? availableVoucherDiscountPercent;
  final String? claimedVoucherType;
  final int? claimedVoucherDurationMonths;
  final int? claimedVoucherDiscountPercent;
}

class SubscriptionPaymentMethod {
  const SubscriptionPaymentMethod({
    required this.method,
    required this.channelType,
    required this.shortCode,
    this.accountNumber,
  });

  factory SubscriptionPaymentMethod.fromJson(Map<String, dynamic> json) =>
      SubscriptionPaymentMethod(
        method: json['method'] as String? ?? '',
        channelType: json['channelType'] as String? ?? '',
        shortCode: json['shortCode'] as String? ?? '',
        accountNumber: json['accountNumber'] as String?,
      );

  final String method;
  final String channelType;
  final String shortCode;
  final String? accountNumber;
}

class SubscriptionCheckoutPreview {
  const SubscriptionCheckoutPreview({
    required this.amountMinor,
    required this.baseAmountMinor,
    required this.discountAmountMinor,
    required this.discountPercent,
    required this.durationMonths,
    this.agreementId,
  });

  factory SubscriptionCheckoutPreview.fromJson(Map<String, dynamic> json) =>
      SubscriptionCheckoutPreview(
        amountMinor: (json['amountMinor'] as num).toInt(),
        baseAmountMinor: (json['baseAmountMinor'] as num).toInt(),
        discountAmountMinor: (json['discountAmountMinor'] as num).toInt(),
        discountPercent: (json['discountPercent'] as num).toInt(),
        durationMonths: (json['durationMonths'] as num).toInt(),
        agreementId: json['agreementId'] as String?,
      );

  final int amountMinor;
  final int baseAmountMinor;
  final int discountAmountMinor;
  final int discountPercent;
  final int durationMonths;
  final String? agreementId;
}

class SubscriptionPaymentQuote {
  const SubscriptionPaymentQuote({
    required this.reference,
    required this.amountMinor,
    required this.baseAmountMinor,
    required this.discountAmountMinor,
    required this.discountPercent,
    required this.durationMonths,
    required this.status,
    this.agreementId,
    this.paymentMethod,
  });

  factory SubscriptionPaymentQuote.fromJson(Map<String, dynamic> json) =>
      SubscriptionPaymentQuote(
        reference: json['reference'] as String,
        amountMinor: (json['amountMinor'] as num).toInt(),
        baseAmountMinor: (json['baseAmountMinor'] as num).toInt(),
        discountAmountMinor: (json['discountAmountMinor'] as num).toInt(),
        discountPercent: (json['discountPercent'] as num).toInt(),
        durationMonths: (json['durationMonths'] as num).toInt(),
        status: json['status'] as String? ?? 'PENDING',
        agreementId: json['agreementId'] as String?,
        paymentMethod: json['paymentMethod'] is Map
            ? SubscriptionPaymentMethod.fromJson(
                Map<String, dynamic>.from(json['paymentMethod'] as Map))
            : null,
      );

  final String reference;
  final int amountMinor;
  final int baseAmountMinor;
  final int discountAmountMinor;
  final int discountPercent;
  final int durationMonths;
  final String status;
  final String? agreementId;
  final SubscriptionPaymentMethod? paymentMethod;
}

class MembershipMessage {
  const MembershipMessage({
    required this.id,
    required this.senderType,
    required this.body,
    required this.createdAt,
  });

  factory MembershipMessage.fromJson(Map<String, dynamic> json) =>
      MembershipMessage(
        id: json['id'] as String,
        senderType: json['senderType'] as String? ?? 'customer',
        body: json['body'] as String? ?? '',
        createdAt: json['createdAt'] as String? ?? '',
      );

  final String id;
  final String senderType;
  final String body;
  final String createdAt;
}

class MembershipOffer {
  const MembershipOffer({
    required this.id,
    required this.revision,
    required this.status,
    required this.amountMinor,
    required this.currency,
    required this.termMonths,
    required this.paymentArrangement,
    required this.renewalTerms,
    required this.includedFeatures,
    required this.additionalConditions,
    required this.expiresAt,
  });

  factory MembershipOffer.fromJson(Map<String, dynamic> json) =>
      MembershipOffer(
        id: json['id'] as String,
        revision: (json['revision'] as num).toInt(),
        status: json['status'] as String? ?? 'offered',
        amountMinor: (json['amountMinor'] as num).toInt(),
        currency: json['currency'] as String? ?? 'KES',
        termMonths: (json['termMonths'] as num?)?.toInt(),
        paymentArrangement: json['paymentArrangement'] as String? ?? '',
        renewalTerms: json['renewalTerms'] as String? ?? '',
        includedFeatures: (json['includedFeatures'] as List? ?? const [])
            .whereType<String>()
            .toList(),
        additionalConditions: json['additionalConditions'] as String?,
        expiresAt: json['expiresAt'] as String?,
      );

  final String id;
  final int revision;
  final String status;
  final int amountMinor;
  final String currency;
  final int? termMonths;
  final String paymentArrangement;
  final String renewalTerms;
  final List<String> includedFeatures;
  final String? additionalConditions;
  final String? expiresAt;
}

class MembershipAgreement {
  const MembershipAgreement({
    required this.id,
    required this.reference,
    required this.acceptedAt,
    required this.snapshot,
  });

  factory MembershipAgreement.fromJson(Map<String, dynamic> json) =>
      MembershipAgreement(
        id: json['id'] as String,
        reference: json['reference'] as String,
        acceptedAt: json['acceptedAt'] as String? ?? '',
        snapshot: json['snapshot'] is Map
            ? Map<String, dynamic>.from(json['snapshot'] as Map)
            : const <String, dynamic>{},
      );

  final String id;
  final String reference;
  final String acceptedAt;
  final Map<String, dynamic> snapshot;
}

class MembershipRequest {
  const MembershipRequest({
    required this.id,
    required this.status,
    required this.features,
    required this.requirements,
    required this.offers,
    required this.messages,
    required this.agreement,
  });

  factory MembershipRequest.fromJson(Map<String, dynamic> json) =>
      MembershipRequest(
        id: json['id'] as String,
        status: json['status'] as String? ?? 'pending',
        features: (json['features'] as List? ?? const [])
            .whereType<String>()
            .toList(),
        requirements: json['requirements'] as String? ?? '',
        offers: (json['offers'] as List? ?? const [])
            .whereType<Map>()
            .map((item) =>
                MembershipOffer.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
        messages: (json['messages'] as List? ?? const [])
            .whereType<Map>()
            .map((item) =>
                MembershipMessage.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
        agreement: json['agreement'] is Map
            ? MembershipAgreement.fromJson(
                Map<String, dynamic>.from(json['agreement'] as Map))
            : null,
      );

  final String id;
  final String status;
  final List<String> features;
  final String requirements;
  final List<MembershipOffer> offers;
  final List<MembershipMessage> messages;
  final MembershipAgreement? agreement;
}

class MembershipOfferPreview {
  const MembershipOfferPreview({
    required this.offer,
    required this.amountMinor,
    required this.baseAmountMinor,
    required this.discountPercent,
    required this.discountAmountMinor,
    required this.voucherApplied,
    required this.voucherNotApplicable,
  });

  factory MembershipOfferPreview.fromJson(Map<String, dynamic> json) {
    final offer = MembershipOffer.fromJson(
        Map<String, dynamic>.from(json['offer'] as Map));
    final pricing = Map<String, dynamic>.from(json['pricing'] as Map);
    return MembershipOfferPreview(
      offer: offer,
      amountMinor: (pricing['amountMinor'] as num).toInt(),
      baseAmountMinor: (pricing['baseAmountMinor'] as num).toInt(),
      discountPercent: (pricing['discountPercent'] as num).toInt(),
      discountAmountMinor: (pricing['discountAmountMinor'] as num).toInt(),
      voucherApplied: pricing['voucherApplied'] as bool? ?? false,
      voucherNotApplicable: pricing['voucherNotApplicable'] as bool? ?? false,
    );
  }

  final MembershipOffer offer;
  final int amountMinor;
  final int baseAmountMinor;
  final int discountPercent;
  final int discountAmountMinor;
  final bool voucherApplied;
  final bool voucherNotApplicable;
}

class MembershipVoucher {
  const MembershipVoucher({
    required this.codePrefix,
    required this.voucherType,
    required this.durationMonths,
    required this.discountPercent,
    required this.expiresAt,
    required this.redeemedAt,
  });

  factory MembershipVoucher.fromJson(Map<String, dynamic> json) =>
      MembershipVoucher(
        codePrefix: json['codePrefix'] as String? ?? '',
        voucherType: json['voucherType'] as String? ?? 'access',
        durationMonths: (json['durationMonths'] as num?)?.toInt() ?? 1,
        discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
        expiresAt: json['expiresAt'] as String?,
        redeemedAt: json['redeemedAt'] as String?,
      );

  final String codePrefix;
  final String voucherType;
  final int durationMonths;
  final int discountPercent;
  final String? expiresAt;
  final String? redeemedAt;
}

class MembershipPayment {
  const MembershipPayment({
    required this.reference,
    required this.amountMinor,
    required this.durationMonths,
    required this.status,
    required this.agreementId,
    required this.createdAt,
  });

  factory MembershipPayment.fromJson(Map<String, dynamic> json) =>
      MembershipPayment(
        reference: json['reference'] as String,
        amountMinor: (json['amountMinor'] as num).toInt(),
        durationMonths: (json['durationMonths'] as num?)?.toInt() ?? 0,
        status: json['status'] as String? ?? 'PENDING',
        agreementId: json['agreementId'] as String?,
        createdAt: json['createdAt'] as String? ?? '',
      );

  final String reference;
  final int amountMinor;
  final int durationMonths;
  final String status;
  final String? agreementId;
  final String createdAt;
}

/// The email code and setup details accepted for the next signup step.
///
/// The payload stays in memory between email-code verification and remote
/// account creation; it is never persisted as a password or verification code.
class PendingRegistration {
  const PendingRegistration({
    required this.email,
    required this.pin,
    required this.code,
    required this.shopName,
    required this.ownerName,
  });

  final String email;
  final String pin;
  final String code;
  final String shopName;
  final String ownerName;
}

/// A verified signup accepted by the server, with the session it issued, held
/// back until the shop exists on this device.
///
/// Setup proves the address BEFORE the shop is created. At that point there is
/// no workspace to record the tenant against, and switching to a new workspace
/// clears the online session, so nothing from the verification is written until
/// [BackendService.adoptPendingVerification] runs for the finished shop.
class PendingVerification {
  const PendingVerification({required this.identity, required this.session});

  final VerifiedIdentity identity;

  /// The server's answer, tokens included, exactly as received.
  final Map<String, dynamic> session;
}

/// The deployment mode this build was compiled with.
///
/// `local_only` — no backend expected; connected features are disabled at the
/// point of use. `connected` — a valid HTTPS backend URL is required; a
/// connected release without one is a configuration error CI must reject.
enum DeploymentMode {
  localOnly,
  connected,
}

/// Backend API service for authenticated sync and payment operations.
class BackendService {
  static Future<void>? _livePullInFlight;

  /// Pull the remote business snapshot after a live-channel signal.
  ///
  /// WebSocket frames are invalidation signals only. This coalesced pull keeps
  /// the HTTP endpoints as the source of truth while preventing every visible
  /// screen from starting its own pull when one till records a sale.
  static Future<void> pullLiveSnapshot() {
    final existing = _livePullInFlight;
    if (existing != null) return existing;

    final run = () async {
      if (!await isIdentityVerified) return;
      final pulls = <Future<void> Function()>[
        pullProductsFromBackend,
        pullVariantsFromBackend,
        pullStaffFromBackend,
        pullCustomersAndCreditFromBackend,
        pullShotCupsFromBackend,
        pullOperationalRecordsFromBackend,
        pullCostPoolsFromBackend,
        pullOwnerTransactionsFromBackend,
        pullIncomingMpesaToLocal,
      ];
      for (final pull in pulls) {
        try {
          await pull();
        } catch (error) {
          // Live refresh is an acceleration path. Normal sync/retry mechanisms
          // retain pending work when one optional domain is unavailable.
          debugPrint('Live refresh pull failed: $error');
        }
      }
    }();
    _livePullInFlight = run;
    run.whenComplete(() {
      if (identical(_livePullInFlight, run)) _livePullInFlight = null;
    });
    return run;
  }

  /// Post a churn snapshot for the active tenant. Never throws.
  static Future<void> postChurnSnapshot({
    required String token,
    required String tenantId,
    required String deviceId,
    required DateTime date,
    required int streakDays,
    required int daysSinceLastActive,
    required int totalSessions,
    required String risk,
    required double score,
  }) async {
    await ensureInitialized();
    try {
      await _dio.post(
        '$backendUrl/telemetry/churn',
        data: <String, dynamic>{
          'deviceId': deviceId,
          'date': date.toIso8601String(),
          'streakDays': streakDays,
          'daysSinceLastActive': daysSinceLastActive,
          'totalSessions': totalSessions,
          'risk': risk,
          'score': score,
        },
        options: Options(headers: <String, String>{
          'Authorization': 'Bearer $token',
          'x-tenant-id': tenantId,
        }),
      );
    } catch (e) {
      debugPrint('Churn snapshot post failed: $e');
    }
  }

  static bool _initialized = false;
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(minutes: 1),
    sendTimeout: const Duration(minutes: 1),
    receiveTimeout: const Duration(minutes: 1),
  ));

  @visibleForTesting
  static void setHttpClientAdapterForTesting(HttpClientAdapter? adapter) {
    _dio.httpClientAdapter = adapter ?? IOHttpClientAdapter();
  }

  static bool _isRetryable(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return true;
    }
    final status = e.response?.statusCode;
    return status != null &&
        (status == 502 || status == 503 || status == 504 || status >= 500);
  }

  static bool isDeferrableStaffSyncError(Object error) {
    if (error is! DioException) return false;
    return error.response?.statusCode == 401 || _isRetryable(error);
  }

  @visibleForTesting
  static PaymentOutcome? paymentOutcomeFromProviderStatus(Object? status) =>
      switch (status) {
        'SUCCESS' => PaymentOutcome.success,
        'FAILED' => PaymentOutcome.failed,
        'REQUIRES_REVIEW' => PaymentOutcome.reviewRequired,
        _ => null,
      };

  @visibleForTesting
  static PaymentOutcome? paymentOutcomeFromHttpStatus(int? statusCode) =>
      switch (statusCode) {
        401 => PaymentOutcome.sessionExpired,
        403 => PaymentOutcome.accessDenied,
        _ => null,
      };

  static SharedPreferences? _prefs;

  /// Marks a request that has already had one chance to renew its session.
  static const String _authRetriedKey = 'auth_retried';

  static bool _isBackendRequest(Uri uri) {
    final backend = Uri.tryParse(backendUrl);
    if (backend == null) return false;
    return uri.scheme == backend.scheme &&
        uri.host == backend.host &&
        uri.port == backend.port;
  }

  @visibleForTesting
  static bool isBackendOriginForTesting(Uri uri) => _isBackendRequest(uri);

  /// The URL a build falls back to when `--dart-define=BACKEND_URL=...` is
  /// missing.
  ///
  /// Named so a test can recognise it: a RELEASE build that still carries
  /// this URL points every shop's till at a server on the phone's own
  /// machine — no KRA receipt for the money taken, no M-Pesa, no sync, and no
  /// error message to explain any of it.
  static const String defaultBackendUrl = 'https://your-backend/api';

  static const backendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'https://duka-pos-backend.brianbmk332.workers.dev/api',
  );

  /// Why this build may not reach a server, or null when it may.
  ///
  /// Pure, and separate from the rest of the service, because the constant
  /// [backendUrl] is fixed at compile time: a test cannot change it, so the
  /// RULE has to be testable on its own.
  ///
  /// A debug build is never a problem — the
  /// development server lives. A release build with no address is: it is the
  /// build that reaches a shop, and a shop whose till cannot reach the backend
  /// cannot issue a tax receipt for the money it has taken.
  ///
  /// In `local_only` mode no backend is expected and this returns null. In
  /// `connected` mode a missing, placeholder, localhost, or non-HTTPS URL is
  /// a configuration problem that CI must reject before publication.
  ///
  /// It is a NOTICE, not a gate. The build still starts and the till still
  /// sells; see [BuildConfiguration] for where the answer is shown.
  static String? releaseConfigurationProblem({
    required String url,
    required bool isRelease,
    required DeploymentMode mode,
  }) {
    // Local-only builds never require a backend.
    if (mode == DeploymentMode.localOnly) return null;

    // Connected builds require a valid backend URL.
    if (url.isEmpty) {
      return 'Connected release compiled with no BACKEND_URL.';
    }
    if (url == defaultBackendUrl) {
      return 'Connected release compiled with the placeholder BACKEND_URL '
          '($defaultBackendUrl). Set a real backend address.';
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.isAbsolute) {
      return 'Connected release BACKEND_URL is not a valid absolute URL: $url';
    }
    if (uri.scheme != 'https') {
      return 'Connected release BACKEND_URL must use https://: $url';
    }
    if (uri.host.isEmpty ||
        uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host.endsWith('.local')) {
      return 'Connected release BACKEND_URL points at a local-dev host: $url';
    }
    return null;
  }

  static Future<SharedPreferences> get _prefsInstance async =>
      _prefs ??= await SharedPreferences.getInstance();

  /// Sends a device report through the same authenticated, tenant scoped
  /// transport used by the rest of the app API.
  static Future<Map<String, dynamic>> postDeviceDiagnostic(
      Map<String, dynamic> payload) async {
    await ensureInitialized();
    final response = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/admin/diagnostics',
      data: payload,
    );
    return response.data ?? <String, dynamic>{};
  }

  /// Uploads privacy-minimized session activity for administrator replay.
  /// The auth interceptor supplies the current user token and tenant scope.
  static Future<void> postTelemetryEvents(
      List<Map<String, dynamic>> events) async {
    if (events.isEmpty) return;
    await ensureInitialized();
    await _dio.post<Map<String, dynamic>>(
      '$backendUrl/telemetry/events',
      data: <String, dynamic>{'events': events},
    );
  }

  /// Uploads support items explicitly submitted by a shop user.
  ///
  /// The client IDs make retries idempotent; the backend derives tenant scope
  /// from the authenticated session and returns the IDs it accepted.
  static Future<Set<String>> postSupportItems(
      List<Map<String, dynamic>> items) async {
    if (items.isEmpty) return <String>{};
    await ensureInitialized();
    final response = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/telemetry/support',
      data: <String, dynamic>{'items': items},
    );
    final acceptedIds = response.data?['acceptedIds'];
    if (acceptedIds is! List) {
      throw StateError('Support upload response omitted accepted item IDs');
    }
    return acceptedIds.whereType<String>().toSet();
  }

  /// Uploads locally queued sign-in events through the staff session that
  /// authenticated this till. The backend derives the tenant from that session.
  static Future<Set<String>> postClientSecurityEvents({
    required String tenantId,
    required String staffSessionToken,
    required String deviceId,
    required List<Map<String, dynamic>> events,
  }) async {
    if (events.isEmpty) return <String>{};
    await ensureInitialized();
    final response = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/tenant/security-events',
      data: <String, dynamic>{
        'deviceId': deviceId,
        'events': events,
      },
      options: Options(extra: <String, dynamic>{
        'staffSessionToken': staffSessionToken,
        'staffTenantOverride': tenantId,
        'suppressRevocationTracking': true,
      }),
    );
    final acceptedIds = response.data?['acceptedClientEventIds'];
    if (acceptedIds is! List || acceptedIds.any((id) => id is! String)) {
      throw StateError(
          'Security event upload response omitted accepted client event IDs');
    }
    return acceptedIds.cast<String>().toSet();
  }

  static Future<void> ensureInitialized() async {
    if (_initialized) return;

    // Refuse plaintext transport: the backend carries staff PINs, OIDC bearer
    // tokens, and KRA tax-compliance data. A non-HTTPS URL would send all of
    // that in cleartext.
    if (backendUrl.startsWith('http://')) {
      if (kReleaseMode) {
        throw StateError(
            'Insecure BACKEND_URL ($backendUrl): use https:// to protect '
            'staff credentials and OIDC tokens in transit.');
      }
      debugPrint('WARNING: BACKEND_URL is http:// — staff PINs, usernames, '
          'and OIDC tokens will transit in plaintext. Set BACKEND_URL to '
          'https:// for any non-local deployment.');
    }

    // Retry transient failures (cold starts, 5xx) with exponential backoff.
    _dio.interceptors.add(InterceptorsWrapper(
      onError: (error, handler) async {
        final opts = error.requestOptions;
        final retries = (opts.extra['coldRetry'] as int?) ?? 0;
        if (retries < 3 && _isRetryable(error)) {
          opts.extra['coldRetry'] = retries + 1;
          await Future.delayed(Duration(seconds: (1 << retries) * 5));
          try {
            final response = await _dio.fetch(opts);
            return handler.resolve(response);
          } catch (e) {
            return handler.next(e is DioException
                ? e
                : DioException(requestOptions: opts, error: e));
          }
        }
        return handler.next(error);
      },
    ));
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Presigned R2 uploads are external to the API origin. They must not
        // receive the app bearer token or active-shop header: those headers
        // are unrelated to the signed object request and can invalidate a
        // signature or disclose tenant context to another host.
        if (!_isBackendRequest(options.uri)) {
          options.headers.remove('Authorization');
          options.headers.remove('x-tenant-id');
          return handler.next(options);
        }
        // The normal mobile credential is the Keycloak access token. The
        // backend also accepts its short-lived email-code session for API
        // clients that complete verification without Keycloak.
        final staffToken = options.extra['staffSessionToken'];
        final token = staffToken is String && staffToken.isNotEmpty
            ? staffToken
            : await IdentityService.accessToken;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        // The tenant this shop on this device maps to, NOT a global preference.
        //
        // A device can hold several shops, and each has its own tenant: reading
        // the active tenant from the registry means the second shop's requests
        // are sent under the second shop's tenant instead of whichever shop
        // verified most recently. An unlinked shop sends no tenant header at all
        // rather than borrowing a neighbour's.
        final explicitTenant = options.extra['staffTenantOverride'];
        final selectedTenant =
            explicitTenant is String && explicitTenant.isNotEmpty
                ? explicitTenant
                : await WorkspaceService.activeTenantId();
        if (selectedTenant != null) {
          options.headers['x-tenant-id'] = selectedTenant;
        }
        if (options.extra['binaryUpload'] != true) {
          options.headers['Content-Type'] = 'application/json';
        }
        return handler.next(options);
      },
      onError: (error, handler) async {
        // A presigned storage failure is not an expired app session. Do not
        // rotate credentials or retry an external upload through API auth.
        if (!_isBackendRequest(error.requestOptions.uri)) {
          return handler.next(error);
        }
        if (error.requestOptions.extra['suppressRevocationTracking'] != true) {
          await _recordRevokedAccountAccess(error);
        }
        if (error.response?.statusCode == 401 &&
            error.requestOptions.extra['staffSessionToken'] == null &&
            error.requestOptions.extra[_authRetriedKey] != true) {
          final requestOptions = error.requestOptions;
          // Marked BEFORE the retry, because the retry goes back through this
          // same interceptor: without the flag, a request that is refused
          // twice would renew, retry, be refused, renew again — a loop that
          // ends only when the phone runs out of battery.
          requestOptions.extra[_authRetriedKey] = true;

          // The Keycloak session, if there is one.
          final SessionRenewal browser = await IdentityService.renew();
          if (browser is SessionRenewed) {
            final renewed = await IdentityService.accessToken;
            if (renewed != null) {
              requestOptions.headers['Authorization'] = 'Bearer $renewed';
              try {
                return handler.resolve(await _dio.fetch(requestOptions));
              } on DioException catch (_) {
                return handler.next(error);
              }
            }
          }
          if (browser is SessionRejected) {
            // The provider refused the refresh token. The session is over.
            await IdentityService.logout();
            return handler.next(error);
          }
          // Unreachable or absent: nothing is known to be wrong with the
          // session, so nothing is cleared. The request fails; the till keeps
          // selling and the next request tries again.
        }
        return handler.next(error);
      },
    ));

    _initialized = true;
    // Warm up the backend (Neon cold start) so the first real request is fast.
    unawaited(_dio.get('$backendUrl/ready').then((_) {}, onError: (_) {}));
  }

  static Future<void> _recordRevokedAccountAccess(DioException error) async {
    final responseData = error.response?.data;
    final responseCode = responseData is Map ? responseData['code'] : null;
    final statusCode = error.response?.statusCode;
    final isProfileRevocation = statusCode == 403 &&
        (responseCode == 'ACCOUNT_ACCESS_REVOKED' ||
            responseCode == 'PROFILE_ACCESS_REVOKED');
    final isRevokedStaffSession = statusCode == 401 &&
        error.requestOptions.extra['staffSessionToken'] is String &&
        responseCode != 'INVALID_CREDENTIALS';
    if (!isProfileRevocation && !isRevokedStaffSession) return;

    final overrideTenant = error.requestOptions.extra['staffTenantOverride'];
    final headerTenant = error.requestOptions.headers['x-tenant-id'] ??
        error.requestOptions.headers['X-Tenant-Id'];
    final tenantId = overrideTenant is String && overrideTenant.isNotEmpty
        ? overrideTenant
        : headerTenant is String && headerTenant.isNotEmpty
            ? headerTenant
            : await WorkspaceService.activeTenantId();
    try {
      final staffId = error.requestOptions.extra['staffLocalId'];
      if (isRevokedStaffSession &&
          staffId is int &&
          tenantId != null &&
          tenantId.isNotEmpty) {
        await AccountAccessRevocationService.recordStaffRevocation(
          tenantId: tenantId,
          staffId: staffId,
        );
      } else {
        await AccountAccessRevocationService.recordRevocation(
            tenantId: tenantId);
      }
    } catch (recordError, stackTrace) {
      debugPrint(
        'Could not persist revoked account access: $recordError\n$stackTrace',
      );
    }
  }

  /// Points the till at the shop the verify flow just linked.
  ///
  /// ## WHY NO TOKEN IS STORED HERE
  ///
  /// The verification response identifies the shop and the till then signs in
  /// to Keycloak for its normal API credential. The backend's opaque
  /// verification session remains available to non-Keycloak clients.
  ///
  /// So there is nothing to store but the SHOP: which workspace it is, which
  /// tenant it maps to, and what it is called. The credential that opens it
  /// comes from the identity server, and it is refreshed there.
  static Future<void> _adoptVerifiedIdentity(VerifiedIdentity identity) async {
    if (identity.tenantId.isNotEmpty) {
      // Recorded against the ACTIVE workspace, and read back from there — see
      // [WorkspaceService.activeTenantId] for why a global key is wrong here.
      await (await _prefsInstance).remove(_legacyTenantKey);
      await WorkspaceService.register(
          workspaceKey: await WorkspaceService.activeWorkspaceKey(),
          tenantId: identity.tenantId,
          shopName: (await WorkspaceService.activeShopName()) ?? 'Shop');
    }
  }

  // ---------------------------------------------------------------- verification

  /// Step one of Verify: create the online account for this shop and post a
  /// 6-digit code to its email address.
  ///
  /// The [pin] is the shop's own 6-digit admin PIN, and it is verified against
  /// the local hash on the device before this method is ever reached — the
  /// caller refuses a wrong one rather than sending it over the wire. The
  /// backend cannot verify it (the hash lives in this phone's database), so the
  /// server treats it as an opaque value bound into the challenge, which is
  /// what ties the two halves of the flow to the same person.
  ///
  /// The PIN is still a password for the owner session, so transmitting it
  /// puts it somewhere this phone does not control. That is the server contract
  /// as it stands; the form that does not is a server-issued nonce the till
  /// signs with a key derived from the PIN. Until the backend accepts that, the
  /// mitigations live on this side: local verification with a till-wide
  /// lockout before the PIN is sent, and a value that is only ever sent to the
  /// one endpoint that needs it.
  static Future<VerificationChallenge> requestVerificationCode({
    required String email,
    required String pin,
    required String shopName,
    required String ownerName,
  }) async {
    await ensureInitialized();
    try {
      final response = await _dio.post('$backendUrl/auth/link', data: {
        'email': email,
        'password': pin,
        'shopName': shopName,
        'ownerName': ownerName,
      });
      return VerificationChallenge.fromJson(
          response.data as Map<String, dynamic>? ?? const {});
    } on DioException catch (error) {
      throw verificationFailure(error);
    }
  }

  /// Step two of Verify: hand back the code from the email.
  ///
  /// On success this points the till at the shop the account runs, and then
  /// signs in to Keycloak for the normal mobile credential. The backend's
  /// opaque verification session remains available to non-Keycloak clients.
  ///
  /// The shop is recorded first, so that a sign-in which is interrupted still
  /// leaves the till pointing at the right shop.
  static Future<VerifiedIdentity> confirmVerificationCode({
    required String email,
    required String pin,
    required String code,
    String? shopName,
    String? ownerName,
  }) async {
    await ensureInitialized();
    try {
      final response = await _dio.post('$backendUrl/auth/verify', data: {
        'email': email,
        'password': pin,
        'code': code,
        if (shopName != null && shopName.isNotEmpty) 'shopName': shopName,
        if (ownerName != null && ownerName.isNotEmpty) 'ownerName': ownerName,
      });
      final data = response.data as Map<String, dynamic>? ?? const {};
      final identity = VerifiedIdentity.fromJson(data);
      // Persist the session the backend just issued so every later request
      // carries the bearer token. Without this the till is verified on paper
      // but unauthenticated on the wire.
      await IdentityService.storeVerificationTokens(data);
      await _adoptVerifiedIdentity(identity);
      // The credential, from the authority that issues them.
      // Tokens already issued by /auth/verify; nothing further to sign in to.
      if (identity.shopName.isNotEmpty) {
        await WorkspaceService.register(
          workspaceKey: await WorkspaceService.activeWorkspaceKey(),
          tenantId: identity.tenantId,
          shopName: identity.shopName,
        );
      }
      return identity;
    } on DioException catch (error) {
      throw verificationFailure(error);
    }
  }

  /// Step two of Verify, for a shop that does not exist yet.
  ///
  /// Confirms only the email code. No account, shop, token, or voucher is
  /// created here; the follow-up voucher step completes registration.
  static Future<PendingRegistration> confirmVerificationCodeDeferred({
    required String email,
    required String pin,
    required String code,
    required String shopName,
    required String ownerName,
  }) async {
    await ensureInitialized();
    try {
      await _dio.post('$backendUrl/auth/verify-code', data: {
        'email': email,
        'password': pin,
        'code': code,
      });
      return PendingRegistration(
        email: email,
        pin: pin,
        code: code,
        shopName: shopName,
        ownerName: ownerName,
      );
    } on DioException catch (error) {
      throw verificationFailure(error);
    }
  }

  /// Completes registration after the owner confirms the emailed code.
  ///
  /// A voucher is optional here: an administrator may issue one later, and
  /// the authenticated paywall offers a one-tap claim plus manual entry.
  static Future<PendingVerification> completePendingVerification({
    required PendingRegistration registration,
    String? voucherCode,
    bool claimVoucher = false,
  }) async {
    await ensureInitialized();
    try {
      final response = await _dio.post('$backendUrl/auth/verify', data: {
        'email': registration.email,
        'password': registration.pin,
        'code': registration.code,
        if (voucherCode != null && voucherCode.trim().isNotEmpty)
          'voucherCode': voucherCode.trim(),
        if (claimVoucher) 'claimVoucher': true,
        if (registration.shopName.isNotEmpty) 'shopName': registration.shopName,
        if (registration.ownerName.isNotEmpty)
          'ownerName': registration.ownerName,
      });
      final data = response.data as Map<String, dynamic>? ?? const {};
      return PendingVerification(
        identity: VerifiedIdentity.fromJson(data),
        session: Map<String, dynamic>.from(data),
      );
    } on DioException catch (error) {
      throw verificationFailure(error);
    }
  }

  /// Applies an accepted code to the shop that has now been created: stores the
  /// session the server issued and records which tenant [workspaceKey] is.
  ///
  /// Written against the workspace NAMED here, never the active one, so a shop
  /// created in the background of another cannot overwrite that other shop's
  /// registry entry.
  static Future<void> adoptPendingVerification(
    PendingVerification pending, {
    required String workspaceKey,
    required String shopName,
  }) async {
    await IdentityService.storeVerificationTokens(pending.session);
    final VerifiedIdentity identity = pending.identity;
    if (identity.tenantId.isEmpty) return;
    await (await _prefsInstance).remove(_legacyTenantKey);
    await WorkspaceService.register(
      workspaceKey: workspaceKey,
      tenantId: identity.tenantId,
      shopName: identity.shopName.isNotEmpty ? identity.shopName : shopName,
    );
  }

  /// Maps a backend answer onto the one enum the UI translates from.
  ///
  /// Public because the taxonomy is the contract between the service and the
  /// screen: a new failure the backend can report is a new case here, and a
  /// test that walks the whole list is the only thing that keeps the two in
  /// step.
  ///
  /// The specific codes are matched BEFORE the status codes, because two
  /// failures share a status: a burnt code and a shouted-down mailbox both come
  /// back 429, and an unreachable identity server and an email that never left
  /// both come back 502. Matching the status first would collapse "ask for a
  /// new code" into "we could not reach the server", which is a sentence that
  /// sends the owner off to fix the wrong thing.
  static VerificationException verificationFailure(DioException error) {
    final status = error.response?.statusCode;
    final data = error.response?.data;
    final rawCode = data is Map ? data['code'] : null;
    final String? code = rawCode is String ? rawCode : null;
    switch (code) {
      case 'TOO_MANY_CODES':
        return const VerificationException(VerificationFailure.tooManyCodes);
      case 'TOO_MANY_ATTEMPTS':
        return const VerificationException(VerificationFailure.tooManyAttempts);
      case 'VERIFICATION_EXPIRED':
        return const VerificationException(VerificationFailure.expired);
      case 'VERIFICATION_INVALID':
        final rawRemaining = data is Map ? data['attempts_remaining'] : null;
        final remaining = rawRemaining is num ? rawRemaining : null;
        return VerificationException(VerificationFailure.invalidCode,
            attemptsRemaining: remaining?.toInt());
      case 'SHOP_SETUP_REQUIRED':
        return const VerificationException(
            VerificationFailure.shopSetupRequired);
      case 'VOUCHER_INVALID':
        return const VerificationException(VerificationFailure.invalidVoucher);
      case 'VERIFICATION_NOT_CONFIGURED':
        return const VerificationException(VerificationFailure.notConfigured);
      case 'IDENTITY_UNAVAILABLE':
        return const VerificationException(
            VerificationFailure.identityUnavailable);
      case 'EMAIL_UNAVAILABLE':
        return const VerificationException(
            VerificationFailure.emailUnavailable);
    }
    if (status == 429) {
      return const VerificationException(VerificationFailure.tooManyCodes);
    }
    if (status == 503) {
      return const VerificationException(VerificationFailure.notConfigured);
    }
    if (status == 502) {
      return const VerificationException(
          VerificationFailure.identityUnavailable);
    }
    if (status == null) {
      debugPrint(
        'Verification request failed without a response: '
        '${error.requestOptions.method} ${error.requestOptions.uri.path}; '
        'type=${error.type}',
      );
      return const VerificationException(VerificationFailure.network);
    }
    final rawRequestId = data is Map ? data['requestId'] : null;
    final requestId = rawRequestId is String ? rawRequestId : null;
    debugPrint(
      'Unclassified verification response: '
      '${error.requestOptions.method} ${error.requestOptions.uri.path}; '
      'status=$status code=${code ?? 'none'} '
      'requestId=${requestId ?? 'none'}',
    );
    return const VerificationException(VerificationFailure.unknown);
  }

  static Future<String?> get tenantId async =>
      WorkspaceService.activeTenantId();

  static SubscriptionEntitlement? _voucherEntitlementFromResponse(
      dynamic data) {
    if (data is! Map) return null;
    final rawEntitlement = data['entitlement'];
    if (rawEntitlement is! Map) return null;
    final entitlement = SubscriptionEntitlement.fromJson(
      Map<String, dynamic>.from(rawEntitlement),
    );
    final rawVoucher = data['voucher'];
    if (rawVoucher is! Map) return entitlement;
    return entitlement.copyWith(
      claimedVoucherType: rawVoucher['voucherType'] as String?,
      claimedVoucherDurationMonths:
          (rawVoucher['durationMonths'] as num?)?.toInt(),
      claimedVoucherDiscountPercent:
          (rawVoucher['discountPercent'] as num?)?.toInt(),
    );
  }

  static Future<SubscriptionEntitlement?> redeemVoucher(String code) async {
    final tid = await tenantId;
    if (tid == null || tid.isEmpty) return null;
    final response = await _dio.post(
      '$backendUrl/auth/voucher/redeem',
      data: <String, dynamic>{'code': code.trim()},
      options: Options(extra: <String, Object>{'staffTenantOverride': tid}),
    );
    return _voucherEntitlementFromResponse(response.data);
  }

  static Future<SubscriptionEntitlement?> claimAvailableVoucher() async {
    final response = await _dio.post('$backendUrl/auth/voucher/claim');
    return _voucherEntitlementFromResponse(response.data);
  }

  static Future<SubscriptionEntitlement?> fetchSubscriptionEntitlement() async {
    final response = await _dio.get('$backendUrl/tenant/subscription');
    final raw = response.data is Map ? response.data['entitlement'] : null;
    if (raw is! Map) return null;
    final entitlement =
        SubscriptionEntitlement.fromJson(Map<String, dynamic>.from(raw));
    final support = response.data is Map ? response.data['support'] : null;
    final whatsappUrl =
        support is Map ? support['whatsappUrl'] as String? : null;
    final availableVoucher =
        support is Map ? support['availableVoucher'] : null;
    final paymentMethod = support is Map ? support['paymentMethod'] : null;
    final checkout = support is Map ? support['checkout'] : null;
    return SubscriptionEntitlement(
      allowed: entitlement.allowed,
      status: entitlement.status,
      reason: entitlement.reason,
      priceMinor: entitlement.priceMinor,
      discountPercent: entitlement.discountPercent,
      currency: entitlement.currency,
      billingInterval: entitlement.billingInterval,
      currentPeriodEnd: entitlement.currentPeriodEnd,
      whatsappUrl: whatsappUrl,
      paymentMethod: paymentMethod is Map
          ? SubscriptionPaymentMethod.fromJson(
              Map<String, dynamic>.from(paymentMethod))
          : null,
      checkout: checkout is Map
          ? SubscriptionCheckoutPreview.fromJson(
              Map<String, dynamic>.from(checkout))
          : null,
      discountVoucherDurationMonths: entitlement.discountVoucherDurationMonths,
      availableVoucherType: availableVoucher is Map
          ? availableVoucher['voucherType'] as String?
          : null,
      availableVoucherDurationMonths: availableVoucher is Map
          ? (availableVoucher['durationMonths'] as num?)?.toInt()
          : null,
      availableVoucherDiscountPercent: availableVoucher is Map
          ? (availableVoucher['discountPercent'] as num?)?.toInt()
          : null,
    );
  }

  static Future<List<MembershipRequest>> membershipRequests() async {
    final response = await _dio.get('$backendUrl/tenant/membership/requests');
    final raw = (response.data as Map)['requests'] as List? ?? const [];
    return raw
        .whereType<Map>()
        .map((item) =>
            MembershipRequest.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static Future<MembershipRequest> requestSubscriptionQuote({
    required List<String> features,
    required String requirements,
  }) async {
    final selectedTenantId = await tenantId;
    if (selectedTenantId == null || selectedTenantId.isEmpty) {
      throw StateError('A shop must be selected before requesting an offer.');
    }
    if (features.isEmpty && requirements.trim().isEmpty) {
      throw ArgumentError('Select a feature or describe a requirement.');
    }
    final response =
        await _dio.post('$backendUrl/tenant/membership/requests', data: {
      'features': features,
      'requirements': requirements.trim(),
    });
    return MembershipRequest.fromJson(
        Map<String, dynamic>.from((response.data as Map)['request'] as Map));
  }

  static Future<MembershipMessage> sendMembershipMessage({
    required String requestId,
    required String body,
  }) async {
    final response = await _dio.post(
      '$backendUrl/tenant/membership/requests/${Uri.encodeComponent(requestId)}/messages',
      data: {'body': body},
    );
    return MembershipMessage.fromJson(
        Map<String, dynamic>.from((response.data as Map)['message'] as Map));
  }

  static Future<MembershipOfferPreview> previewMembershipOffer({
    required String requestId,
    required String offerId,
  }) async {
    final response = await _dio.get(
      '$backendUrl/tenant/membership/requests/${Uri.encodeComponent(requestId)}/offers/${Uri.encodeComponent(offerId)}/preview',
    );
    return MembershipOfferPreview.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  static Future<MembershipAgreement> acceptMembershipOffer({
    required String requestId,
    required String offerId,
    required MembershipOfferPreview preview,
  }) async {
    final response = await _dio.post(
      '$backendUrl/tenant/membership/requests/${Uri.encodeComponent(requestId)}/offers/${Uri.encodeComponent(offerId)}/accept',
      data: {
        'expectedAmountMinor': preview.amountMinor,
        'expectedDiscountPercent': preview.discountPercent,
        'expectedVoucherApplied': preview.voucherApplied,
      },
    );
    return MembershipAgreement.fromJson(
        Map<String, dynamic>.from((response.data as Map)['agreement'] as Map));
  }

  static Future<List<MembershipAgreement>> membershipAgreements() async {
    final response = await _dio.get('$backendUrl/tenant/membership/agreements');
    final raw = (response.data as Map)['agreements'] as List? ?? const [];
    return raw
        .whereType<Map>()
        .map((item) =>
            MembershipAgreement.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static Future<List<MembershipVoucher>> membershipVouchers() async {
    final response = await _dio.get('$backendUrl/tenant/membership/vouchers');
    final raw = (response.data as Map)['vouchers'] as List? ?? const [];
    return raw
        .whereType<Map>()
        .map((item) =>
            MembershipVoucher.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static Future<List<MembershipPayment>> membershipPayments() async {
    final response = await _dio.get('$backendUrl/tenant/membership/payments');
    final raw = (response.data as Map)['payments'] as List? ?? const [];
    return raw
        .whereType<Map>()
        .map((item) =>
            MembershipPayment.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static Future<SubscriptionPaymentQuote> startSubscriptionPayment({
    required String phoneNumber,
  }) async {
    final response = await _dio.post('$backendUrl/tenant/subscription/payment',
        data: <String, dynamic>{
          'phoneNumber': phoneNumber,
        });
    return SubscriptionPaymentQuote.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  static Future<String> subscriptionPaymentStatus(String reference) async {
    final response = await _dio.get(
        '$backendUrl/tenant/subscription/payment/${Uri.encodeComponent(reference)}');
    return response.data['status'] as String? ?? 'PENDING';
  }

  static Future<void> confirmSubscriptionPaymentCode(
      {required String reference, required String mpesaCode}) async {
    await _dio.post(
        '$backendUrl/tenant/subscription/payment/${Uri.encodeComponent(reference)}/confirm-code',
        data: <String, dynamic>{'mpesaCode': mpesaCode.trim()});
  }

  static const _syncDeviceIdKey = 'sync_device_id';

  /// Stable per-install identity used to namespace local integer ids on the
  /// backend. It is intentionally not a staff or owner identifier: several
  /// staff members can use one till, and one owner can have several tills.
  static Future<String> _syncDeviceId() async {
    final prefs = await _prefsInstance;
    final existing = prefs.getString(_syncDeviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = generateUuid();
    await prefs.setString(_syncDeviceIdKey, created);
    return created;
  }

  static Future<String> get syncDeviceId => _syncDeviceId();

  /// The single global key the active tenant used to live under.
  ///
  /// Kept only so an older install's value can be cleared, never read: a global
  /// `tenant_id` was the cross-shop leak described on
  /// [WorkspaceService.activeTenantId].
  static const _legacyTenantKey = 'tenant_id';

  /// Binds a tenant to the shop that is active right now.
  static Future<void> _setTenant(String tenantId) async {
    if (tenantId.trim().isEmpty) return;
    await (await _prefsInstance).remove(_legacyTenantKey);
    await WorkspaceService.register(
      workspaceKey: await WorkspaceService.activeWorkspaceKey(),
      tenantId: tenantId,
      shopName: (await WorkspaceService.activeShopName()) ?? 'Shop',
    );
  }

  /// A `DELETE` that returns true only when the server confirms a 2xx.
  ///
  /// A 404 is not success: it can mean the server does not implement the
  /// deletion route, leaving remote access active while the app reports success.
  ///
  /// Takes the PATH ONLY and builds the absolute URL itself. A caller that
  /// could pass its own path slipped through with a relative one —
  /// `'auth/account'` — which Dio resolved against an empty `baseUrl`, so the
  /// request never left the device while the UI reported "the server could not
  /// be reached". The client's `_dio` has no `baseUrl` on purpose (every other
  /// call site is absolute), so a relative path is a silent no-op rather than a
  /// compile error: that is why the URL is built HERE and nowhere else.
  static Future<bool> deleteRequest(
      String path, Map<String, dynamic> data) async {
    await ensureInitialized();
    final String url = path.startsWith('http') ? path : '$backendUrl/$path';
    try {
      final response = await _dio.delete(url, data: data);
      return response.statusCode == null ||
          (response.statusCode! >= 200 && response.statusCode! < 300);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return false;
      rethrow;
    }
  }

  /// Creates a public receipt page from an immutable receipt snapshot.
  /// Returns null when the backend is unavailable; the caller can still share
  /// the same receipt as text while offline.
  static Future<Map<String, dynamic>?> createReceiptLink(
      Map<String, dynamic> snapshot) async {
    await ensureInitialized();
    try {
      final response = await _dio.post('$backendUrl/receipt-links',
          data: <String, dynamic>{'snapshot': snapshot});
      final data = response.data;
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } on DioException catch (_) {
      return null;
    }
  }

  static Future<bool> revokeReceiptLink(String token) async {
    await ensureInitialized();
    try {
      final response = await _dio.delete('$backendUrl/receipt-links/$token');
      return response.statusCode == null ||
          (response.statusCode! >= 200 && response.statusCode! < 300);
    } on DioException catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------- PIN reset

  /// Step one of Forgot PIN: ask for a code at the email on the account.
  ///
  /// The email is the only thing the backend will accept, and the code comes
  /// back the same way a Verify code does. There is deliberately NO local-only
  /// path: a reset that worked offline would let anyone holding an unlocked
  /// phone change the owner PIN and walk into the owner session, which is the
  /// entire reason the PIN exists.
  ///
  /// Returns the challenge id, which the confirm step needs.
  static Future<String> requestPinReset({required String email}) async {
    await ensureInitialized();
    try {
      final response = await _dio.post('$backendUrl/auth/pin-reset/request',
          data: {'email': email.trim()});
      final challenge =
          response.data is Map ? response.data['challengeId'] as String? : null;
      if (challenge == null || challenge.isEmpty) {
        throw const PinResetException(PinResetFailure.challengeMissing);
      }
      return challenge;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw const PinResetException(PinResetFailure.timeout);
      }
      if (e.type == DioExceptionType.connectionError) {
        throw const PinResetException(PinResetFailure.offline);
      }
      final status = e.response?.statusCode;
      if (status == 429) {
        throw const PinResetException(PinResetFailure.tooManyAttempts);
      }
      if (status == 404) {
        // The email is not on any account here.
        throw const PinResetException(PinResetFailure.emailUnknown);
      }
      throw const PinResetException(PinResetFailure.server);
    }
  }

  /// Step two of Forgot PIN: exchange a mailed code for a new owner PIN.
  ///
  /// Returns true when the server accepted the code. The caller writes the new
  /// hash locally, and the NEW PIN goes with the request because the identity
  /// server's password IS the admin PIN: a reset that changed only the phone's
  /// copy would leave the account expecting the PIN the owner had forgotten,
  /// and the next cloud sign-in would fail with the credential this screen had
  /// just handed them.
  static Future<bool> confirmPinReset({
    required String email,
    required String challengeId,
    required String code,
    required String newPin,
  }) async {
    await ensureInitialized();
    try {
      final response =
          await _dio.post('$backendUrl/auth/pin-reset/confirm', data: {
        'email': email.trim(),
        'challengeId': challengeId,
        'code': code.trim(),
        'newPin': newPin,
      });
      return response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 429) {
        throw const PinResetException(PinResetFailure.tooManyAttempts);
      }
      if (status == 400 || status == 401 || status == 403) {
        throw const PinResetException(PinResetFailure.codeRejected);
      }
      if (status == 404) {
        throw const PinResetException(PinResetFailure.emailUnknown);
      }
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout) {
        throw const PinResetException(PinResetFailure.offline);
      }
      throw const PinResetException(PinResetFailure.server);
    }
  }

  static Future<bool> get isBackendLinked async => (await tenantId) != null;

  /// Clears the backend tenant link for the active workspace.
  ///
  /// Called on sign-out so the live channel does not keep trying to reconnect
  /// with no credentials after logout and app restart.
  static Future<void> clearBackendLink() async =>
      WorkspaceService.clearActiveTenantId();

  /// Uploads the already-compressed local avatar to object storage. The
  /// profile row receives only the returned URL; image bytes never enter
  /// PostgreSQL or a backup payload. A presigned URL keeps the binary off the
  /// API request path while the confirm call binds the object to this user.
  static Future<String> uploadProfilePhoto(File file) async {
    await ensureInitialized();
    final String fileName = file.path.split(Platform.pathSeparator).last;
    final uploadResponse = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/profile/photo/upload-url',
      data: <String, dynamic>{
        'fileName': fileName,
        'contentType': 'image/jpeg',
      },
    );
    final uploadData = uploadResponse.data ?? const <String, dynamic>{};
    final String? uploadUrl = uploadData['uploadUrl'] as String?;
    final String? key = uploadData['key'] as String?;
    if (uploadUrl == null || key == null || uploadUrl.isEmpty || key.isEmpty) {
      throw StateError('Profile photo upload was not prepared');
    }
    await _dio.put<void>(
      uploadUrl,
      data: await file.readAsBytes(),
      options: Options(
        contentType: 'image/jpeg',
        extra: <String, dynamic>{'binaryUpload': true},
      ),
    );
    final confirmResponse = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/profile/photo/confirm',
      data: <String, dynamic>{'key': key},
    );
    final String? photoUrl = confirmResponse.data?['photoUrl'] as String?;
    if (photoUrl == null || photoUrl.isEmpty) {
      throw StateError('Profile photo was uploaded without a stored link');
    }
    return photoUrl;
  }

  static Future<Map<String, dynamic>> uploadSaleEvidence({
    required int localSaleId,
    required File file,
  }) async {
    await ensureInitialized();
    final deviceId = await _syncDeviceId();
    final fileName = file.path.split(Platform.pathSeparator).last;
    final prepared = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/sale-evidence/upload-url',
      data: <String, dynamic>{
        'deviceId': deviceId,
        'localId': localSaleId,
        'fileName': fileName,
        'contentType': 'image/jpeg',
      },
    );
    final data = prepared.data ?? const <String, dynamic>{};
    final uploadUrl = data['uploadUrl'] as String?;
    final key = data['key'] as String?;
    if (uploadUrl == null || key == null || uploadUrl.isEmpty || key.isEmpty) {
      throw StateError('Sale evidence upload was not prepared');
    }
    final bytes = await file.readAsBytes();
    await _dio.put<void>(
      uploadUrl,
      data: bytes,
      options: Options(
        contentType: 'image/jpeg',
        extra: <String, dynamic>{'binaryUpload': true},
      ),
    );
    final confirmed = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/sale-evidence/confirm',
      data: <String, dynamic>{
        'deviceId': deviceId,
        'localId': localSaleId,
        'key': key,
        'mimeType': 'image/jpeg',
        'byteSize': bytes.length,
      },
    );
    return confirmed.data ?? const <String, dynamic>{};
  }

  static Future<List<Map<String, dynamic>>> saleEvidence(
      int localSaleId) async {
    await ensureInitialized();
    final deviceId = await _syncDeviceId();
    final response = await _dio.post<Map<String, dynamic>>(
      '$backendUrl/sale-evidence/list',
      data: <String, dynamic>{'deviceId': deviceId, 'localId': localSaleId},
    );
    return (response.data?['evidence'] as List? ?? const [])
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  /// Uploads staged sale evidence during the normal owner sync cycle.
  ///
  /// The local row is the retry ledger: a failed object upload leaves both the
  /// row and the staged file untouched, so a later connection can resume it.
  static Future<void> syncSaleEvidenceToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    final rows = await DatabaseHelper.instance.getPendingSaleEvidence();
    for (final row in rows) {
      final id = (row['id'] as num?)?.toInt();
      final saleId = (row['sale_id'] as num?)?.toInt();
      final localPath = row['local_path'] as String?;
      if (id == null || saleId == null || localPath == null) continue;
      final absolute = await ProductImageStore.resolve(localPath);
      if (absolute == null) continue;
      try {
        final uploaded = await uploadSaleEvidence(
          localSaleId: saleId,
          file: File(absolute),
        );
        final key = uploaded['key'] as String?;
        if (key == null || key.isEmpty) continue;
        await DatabaseHelper.instance.markSaleEvidenceUploaded(
          id: id,
          remoteKey: key,
          remoteUrl: uploaded['publicUrl'] as String?,
        );
        await ProductImageStore.deletePendingEvidence(id);
      } catch (_) {
        // Keep this row pending; one failed photograph must not stop other
        // business domains from syncing.
      }
    }
  }

  /// Cloud features are enabled only after this workspace completed the
  /// email-verification handshake. A stale tenant link must not silently turn
  /// cloud backup back on for a shop that was relinked or restored offline.
  static Future<bool> get isIdentityVerified async {
    final workspace = await WorkspaceService.activeWorkspaceKey();
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('profile_email_verified@$workspace') ?? false;
  }

  static Future<List<Map<String, dynamic>>> listMyShops() async {
    await ensureInitialized();
    final response = await _dio.get('$backendUrl/tenant/shops');
    return (response.data['shops'] as List? ?? const [])
        .whereType<Map>()
        .map((shop) => Map<String, dynamic>.from(shop))
        .toList();
  }

  /// The KPIs of every shop this account runs, in one body.
  ///
  /// A second shop used to mean reading the ledger twice and adding the figures
  /// on the phone — on the device and the moment the owner least has signal. The
  /// backend now aggregates across the caller's own tenants, so the portfolio
  /// view is one request.
  ///
  /// [from] and [to] bound the window, matching the per-shop reports so the two
  /// screens never disagree about "this month".
  ///
  /// Throws when the account links no shop: a caller who is a cashier in every
  /// shop gets an empty portfolio from the server rather than an error, and this
  /// surfaces it as an empty result so the screen can say so.
  static Future<PortfolioKpis> portfolioKpis({
    required DateTime from,
    required DateTime to,
  }) async {
    await ensureInitialized();
    final response = await _dio.get<Map<String, dynamic>>(
      '$backendUrl/tenant/portfolio',
      queryParameters: <String, String>{
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
      },
    );
    return PortfolioKpis.fromJson(response.data ?? const <String, dynamic>{});
  }

  static Future<CrossShopActivityPage> crossShopActivity({
    required DateTime from,
    required DateTime to,
    String? tenantId,
    String? profile,
    String? payment,
    String? type,
    String? status,
    String? cursor,
    int limit = 100,
  }) async {
    await ensureInitialized();
    final response = await _dio.get<Map<String, dynamic>>(
      '$backendUrl/tenant/activity',
      queryParameters: <String, String>{
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
        'limit': '$limit',
        if (tenantId != null) 'tenantId': tenantId,
        if (profile != null) 'profile': profile,
        if (payment != null) 'payment': payment,
        if (type != null) 'type': type,
        if (status != null) 'status': status,
        if (cursor != null) 'cursor': cursor,
      },
    );
    return CrossShopActivityPage.fromJson(response.data ?? const {});
  }

  /// Reads only bounded aggregates for a linked shop whose local ledger is
  /// empty. The app never downloads the full remote sales history just to draw
  /// KPI cards; offline/local analytics remain the normal path.
  static Future<RemoteSalesSummary> remoteSalesSummary({
    required DateTime from,
    required DateTime to,
  }) async {
    await ensureInitialized();
    final response = await _dio.get<Map<String, dynamic>>(
      '$backendUrl/reports/sales',
      queryParameters: <String, String>{
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
        'limit': '1',
      },
    );
    return RemoteSalesSummary.fromJson(
        response.data ?? const <String, dynamic>{});
  }

  static Future<RemoteProductReport> remoteProductReport({
    required DateTime from,
    required DateTime to,
    String? productId,
  }) async {
    await ensureInitialized();
    final response = await _dio.get<Map<String, dynamic>>(
      '$backendUrl/reports/products',
      queryParameters: <String, String>{
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
        if (productId != null) 'productId': productId,
      },
    );
    return RemoteProductReport.fromJson(
        response.data ?? const <String, dynamic>{});
  }

  /// One sale from the backend.
  ///
  /// [tenantId] names the shop the sale belongs to. Without it the request goes
  /// out under the OPEN shop's tenant, and a sale from any other shop of the
  /// same account is not found there.
  static Future<Map<String, dynamic>> remoteSaleDetails(
    String saleId, {
    String? tenantId,
  }) async {
    await ensureInitialized();
    final response = await _dio.get<Map<String, dynamic>>(
      '$backendUrl/reports/sales/${Uri.encodeComponent(saleId)}',
      options: tenantId == null || tenantId.isEmpty
          ? null
          : Options(extra: <String, Object>{'staffTenantOverride': tenantId}),
    );
    return response.data ?? const <String, dynamic>{};
  }

  static Future<void> switchShop(String selectedTenantId) async {
    if (selectedTenantId.trim().isEmpty) {
      throw ArgumentError.value(selectedTenantId, 'selectedTenantId');
    }
    final existing =
        await WorkspaceService.workspaceForTenant(selectedTenantId);
    if (existing == null) {
      throw StateError('This shop is not set up on this device yet');
    }
    // Setting the active workspace is now the whole operation: the tenant is
    // derived from it, so a stale global value can no longer outlive the shop
    // switch that made it wrong.
    await (await _prefsInstance).remove(_legacyTenantKey);
    await WorkspaceService.setActiveWorkspace(existing);
  }

  static Future<Map<String, dynamic>?> authenticateStaff({
    required String username,
    required String pin,
    String? tenantId,
  }) async {
    await ensureInitialized();
    final Uri endpoint = Uri.parse('$backendUrl/tenant/staff/authenticate');
    final Map<String, dynamic> diagnostics = <String, dynamic>{
      'endpoint': endpoint.path,
      'method': 'POST',
      'hasTenantHeader': tenantId != null && tenantId.trim().isNotEmpty,
      'timestamp': DateTime.now().toIso8601String(),
    };
    try {
      if (kDebugMode) {
        debugPrint('[StaffAuth] POST ${endpoint.path}');
      }
      final deviceId = await _syncDeviceId();
      final response = await _dio.post('$backendUrl/tenant/staff/authenticate',
          data: {
            'username': username,
            'pin': pin,
            'device_id': deviceId,
          },
          options: tenantId == null || tenantId.trim().isEmpty
              ? null
              : Options(
                  extra: <String, Object>{'staffTenantOverride': tenantId},
                  headers: <String, String>{'x-tenant-id': tenantId},
                ));
      diagnostics['statusCode'] = response.statusCode;
      final responseCode = _staffAuthDiagnosticCode(response.data);
      if (responseCode != null) diagnostics['responseCode'] = responseCode;
      final data = response.data is Map<String, dynamic>
          ? Map<String, dynamic>.from(response.data as Map<String, dynamic>)
          : response.data is Map
              ? Map<String, dynamic>.from(
                  (response.data as Map).map(
                    (dynamic key, dynamic value) =>
                        MapEntry(key.toString(), value),
                  ),
                )
              : <String, dynamic>{};
      final localId = data['local_id'];
      final sessionToken = data['session_token'];
      if (localId is int && sessionToken is String && sessionToken.isNotEmpty) {
        await StaffCredentialCache.storeSessionToken(localId, sessionToken);
      }
      final leaseToken = data['offline_lease'];
      final leaseExpiresAt = data['offline_lease_expires_at'];
      if (localId is int &&
          leaseToken is String &&
          leaseToken.isNotEmpty &&
          leaseExpiresAt is String &&
          leaseExpiresAt.isNotEmpty) {
        await StaffCredentialCache.storeOfflineLease(
          localId,
          token: leaseToken,
          expiresAt: leaseExpiresAt,
        );
      }
      if (data.isEmpty) {
        diagnostics['classification'] = 'empty_response';
        if (kDebugMode) {
          debugPrint(
              '[StaffAuth] empty response body (status ${response.statusCode})');
        }
        return <String, dynamic>{
          '_emptyResponse': true,
          '_diagnostics': diagnostics,
        };
      }
      diagnostics['classification'] = 'success_payload';
      data['_diagnostics'] = diagnostics;
      if (kDebugMode) {
        debugPrint('[StaffAuth] success/status ${response.statusCode}');
      }
      return data;
    } on DioException catch (error) {
      diagnostics['dioType'] = error.type.name;
      diagnostics['statusCode'] = error.response?.statusCode;
      final responseCode = _staffAuthDiagnosticCode(error.response?.data);
      if (responseCode != null) diagnostics['responseCode'] = responseCode;
      // A reachable backend that rejected the credentials is authoritative:
      // do not silently turn an online deactivation or wrong PIN into an
      // offline login. Only transport failures and 5xx responses may use the
      // local roster as an offline fallback.
      final status = error.response?.statusCode;
      if (status != null && status < 500) {
        diagnostics['classification'] = 'rejected';
        if (kDebugMode) {
          final code = diagnostics['responseCode'];
          debugPrint('[StaffAuth] rejected status=$status '
              'type=${error.type.name}${code is String ? ' code=$code' : ''}');
        }
        return <String, dynamic>{
          '_rejected': true,
          '_diagnostics': diagnostics
        };
      }
      diagnostics['classification'] = 'transport_failure';
      if (kDebugMode) {
        debugPrint('[StaffAuth] transport/server failure status=$status '
            'type=${error.type.name}');
      }
      return <String, dynamic>{
        '_transportFailure': true,
        '_diagnostics': diagnostics,
      };
    } catch (error) {
      diagnostics['classification'] = 'exception';
      diagnostics['exceptionType'] = error.runtimeType.toString();
      if (kDebugMode) {
        debugPrint('[StaffAuth] exception ${error.runtimeType}');
      }
      return <String, dynamic>{
        '_transportFailure': true,
        '_diagnostics': diagnostics,
      };
    }
  }

  /// A non-null `_rejected` response is authoritative: the backend was
  /// reachable and rejected the profile or credentials. Transport/5xx failures
  /// are not authoritative and may allow local/offline fallback.
  static bool isAuthoritativeStaffAuthenticationRejection(
    Map<String, dynamic>? response,
  ) =>
      response?['_rejected'] == true;

  static Map<String, dynamic>? staffAuthenticationDiagnostics(
    Map<String, dynamic>? response,
  ) {
    final raw = response?['_diagnostics'];
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map(
        (dynamic key, dynamic value) => MapEntry(key.toString(), value),
      );
    }
    return null;
  }

  static String? _staffAuthDiagnosticCode(Object? responseData) {
    if (responseData is! Map) return null;
    final code = responseData['code'];
    if (code is! String || !RegExp(r'^[A-Z0-9_]{1,80}$').hasMatch(code)) {
      return null;
    }
    return code;
  }

  static Future<void> changeStaffPin({
    required int staffId,
    required String currentPin,
    required String newPin,
  }) async {
    await ensureInitialized();
    final token = await StaffCredentialCache.readSessionToken(staffId);
    final tenantId = await WorkspaceService.activeTenantId();
    if (token == null ||
        token.isEmpty ||
        tenantId == null ||
        tenantId.isEmpty) {
      throw StateError(
          'Sign in online as this staff member before changing the PIN');
    }
    await _dio.post(
      '$backendUrl/tenant/staff/self-pin',
      data: <String, String>{'currentPin': currentPin, 'newPin': newPin},
      options: Options(
        extra: <String, Object>{
          'staffSessionToken': token,
          'staffTenantOverride': tenantId,
          'staffLocalId': staffId,
        },
        headers: <String, String>{'x-tenant-id': tenantId},
      ),
    );
    await DatabaseHelper.instance
        .updateStaffPin(staffId, await AuthService.hashPin(newPin));
    Staff? staff;
    for (final candidate
        in await DatabaseHelper.instance.getStaff(activeOnly: false)) {
      if (candidate.id == staffId) {
        staff = candidate;
        break;
      }
    }
    if (staff != null && staff.username != null) {
      await StaffCredentialCache.cacheStaffCredentials(
          staffId, staff.username!, newPin);
    }
  }

  /// Sends a forgotten-PIN request without revealing whether the username is
  /// registered. The backend delivers it to the selected shop owner.
  static Future<void> requestStaffPinReset({
    required String username,
    required String tenantId,
  }) async {
    await ensureInitialized();
    await _dio.post(
      '$backendUrl/tenant/staff/pin-reset-request',
      data: <String, String>{'username': username},
      options: Options(
        extra: <String, Object>{'staffTenantOverride': tenantId},
        headers: <String, String>{'x-tenant-id': tenantId},
      ),
    );
  }

  static Future<List<Map<String, dynamic>>> getStaffPinResetRequests() async {
    await ensureInitialized();
    final response =
        await _dio.get('$backendUrl/tenant/staff/pin-reset-requests');
    final raw = response.data is Map<String, dynamic>
        ? (response.data as Map<String, dynamic>)['requests']
        : null;
    if (raw is! List) return const <Map<String, dynamic>>[];
    return raw
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  static Future<void> resetStaffPinFromRequest({
    required String requestId,
    required String temporaryPin,
  }) async {
    await ensureInitialized();
    await _dio.post(
      '$backendUrl/tenant/staff/pin-reset-requests/$requestId/reset',
      data: <String, String>{'temporaryPin': temporaryPin},
    );
  }

  /// Platform backend configuration is restricted to the explicit system
  /// administrator allowlist; shop admins manage only their own shop data.
  static Future<void> requireSystemAdmin() async {
    if (!await IdentityService.isAuthenticated) {
      throw StateError('System administrator authentication required');
    }
    await ensureInitialized();
    await _dio.get('$backendUrl/system/access');
  }

  static Future<List<Map<String, dynamic>>> listManagedDevices() async {
    await ensureInitialized();
    final response = await _dio.get('$backendUrl/tenant/devices');
    final data = response.data;
    if (data is Map && data['devices'] is List) {
      return (data['devices'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(
              e.map((k, v) => MapEntry(k.toString(), v))))
          .toList();
    }
    return const <Map<String, dynamic>>[];
  }

  static Future<void> revokeManagedDevice(String deviceId) async {
    await ensureInitialized();
    await _dio.post(
        '$backendUrl/tenant/devices/${Uri.encodeComponent(deviceId)}/revoke');
  }

  static Future<Map<String, dynamic>?> refreshManagedDeviceLease(
      String deviceId) async {
    await ensureInitialized();
    final response = await _dio.post(
        '$backendUrl/tenant/devices/${Uri.encodeComponent(deviceId)}/lease');
    final data = response.data;
    if (data is Map) {
      return Map<String, dynamic>.from(
          data.map((k, v) => MapEntry(k.toString(), v)));
    }
    return null;
  }

  static Future<void> configureTenantAsSystemAdmin(
      {required String tenantId, required int channelId}) async {
    await requireSystemAdmin();
    await _dio.patch('$backendUrl/system/tenants/$tenantId/settings',
        data: {'mpesaEnabled': true, 'payheroChannelId': channelId});
  }

  /// One-time backend registration after the owner completes OIDC login.
  static Future<void> linkShopToBackend({
    required String shopName,
    required String ownerName,
    String email = '',
    ShopProfile businessProfile = ShopProfile.duka,
  }) async {
    if (!await IdentityService.isAuthenticated) {
      throw StateError('Could not authenticate with backend');
    }
    await ensureInitialized();

    // Provision tenant via API
    try {
      final response = await _dio.post('$backendUrl/tenant/provision', data: {
        'shopName': shopName,
        'ownerName': ownerName,
        'email': email,
        'businessProfile': businessProfile.wireValue,
      });

      final tid = response.data['tenant_id'];
      if (tid != null) {
        await _setTenant(tid);
        await WorkspaceService.register(
            workspaceKey: await WorkspaceService.activeWorkspaceKey(),
            tenantId: tid,
            shopName: shopName);
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        // The OIDC account may already be linked from an earlier attempt.
        //
        // Adopt the server's tenant ONLY if it is already bound to THIS shop's
        // workspace. A 409 means "this account already has a tenant" — it says
        // nothing about WHICH shop that tenant belongs to, and one OIDC account
        // can hold several. Adopting unconditionally bound the wrong shop's
        // tenant here, after which this shop's products, staff and sales were
        // written into the other shop's tenant: a cross-tenant write, and
        // exactly what row-level scoping exists to prevent.
        final existingTenantId =
            e.response?.data is Map ? e.response?.data['tenant_id'] : null;
        if (existingTenantId is String && existingTenantId.isNotEmpty) {
          final bound =
              await WorkspaceService.workspaceForTenant(existingTenantId);
          // Refuse only when ANOTHER shop on THIS device already holds that
          // tenant. That is the cross-shop write the guard exists to stop.
          //
          // Two cases must still be allowed, and the first version of this guard
          // broke both:
          //
          //   * `bound == null` — the tenant is on the server but not in this
          //     device's registry, which is every fresh install, reinstall and
          //     second device. Refusing there left a legitimate shop
          //     permanently unlinked while telling it "another shop on this
          //     device", which was false.
          //   * `bound == active` — a genuine retry of this shop's own link.
          //
          // `workspaceForTenant` scans the LOCAL registry only, so a tenant held
          // by a shop on another device reads as null here; adopting it is what
          // the owner chose when they signed in with that account.
          if (bound == null ||
              bound == await WorkspaceService.activeWorkspaceKey()) {
            await _setTenant(existingTenantId);
            return;
          }
        }
        // The account is linked to a DIFFERENT shop on this device (or on
        // another). Refuse rather than guess: the owner must choose which shop
        // they are linking, and a wrong guess posts this shop's ledger into
        // another shop's tenant.
        throw StateError(
          'This account is already linked to another shop on this device. '
          'Switch to that shop, or use a different account.',
        );
      }
      throw StateError('Could not register shop: ${e.message}');
    }
  }

  // ---------------- Row-level scope ----------------

  /// Where this shop recorded the tenant its `remote_id`s were minted under.
  ///
  /// Lives in the shop's OWN database, so it is per-workspace by construction —
  /// the same property that makes each shop's file its own isolation. A global
  /// preference would let shop B inherit shop A's provenance and pass a check it
  /// should fail.
  static const _remoteScopeKey = 'remote_id_scope_tenant';

  /// Enforces the row-level scope rule for this shop, and drops the rows that
  /// no longer satisfy it.
  ///
  /// Called before any payload that carries a cached `remote_id`. When the
  /// active tenant differs from the one recorded when those ids were minted,
  /// the ids are cleared rather than sent:
  ///
  ///   * a relink under a new tenant starts clean, and the server mints fresh
  ///     ids inside the namespace the shop is actually bound to;
  ///   * a stale id can never be resolved against a foreign row, so there is no
  ///     cross-tenant write and no overwrite of another shop's data.
  ///
  /// Nothing is thrown on a mismatch: the whole point is that this is a normal,
  /// recoverable state a shop reaches by relinking. The exception type exists
  /// for a caller that needs to refuse rather than repair.
  static Future<RowScope> _assertRowsInScope() async {
    final scope = await RowScope.current();
    if (scope == null) {
      throw const RowScopeException(RowScopeFailure.notLinked);
    }
    final recorded = await DatabaseHelper.instance.getSetting(_remoteScopeKey);
    if (recorded == null || recorded == scope.tenantId) {
      // Either first contact or an unchanged binding. Record the scope so a
      // later change is detectable.
      if (recorded != scope.tenantId) {
        await DatabaseHelper.instance
            .setSetting(_remoteScopeKey, scope.tenantId);
      }
      return scope;
    }
    // The binding moved under rows that still carry ids from the old tenant.
    await _invalidateStaleRemoteIds();
    await DatabaseHelper.instance.setSetting(_remoteScopeKey, scope.tenantId);
    return scope;
  }

  /// Clears every cached `remote_id` so the next sync mints fresh ones.
  ///
  /// Only the CACHED ids are dropped. The rows themselves are untouched — a
  /// product the shop still sells is still its product, and the only thing that
  /// changes is which server row it maps to.
  ///
  /// The staff deletion tombstones are cleared as well, which matters more than
  /// it looks: a tombstone holds the `remote_id` of a cashier who was removed,
  /// and replaying that id against a different tenant's namespace would try to
  /// delete a row in another shop.
  static Future<void> _invalidateStaleRemoteIds() async {
    await DatabaseHelper.instance.clearAllRemoteIds();
    await DatabaseHelper.instance.clearAllDeletionTombstones();
  }

  /// The scope the shop's outbound rows are written under.
  ///
  /// Throws [RowScopeException] when the shop is not linked, which a caller
  /// wanting a hard refusal can catch.
  static Future<RowScope> requireRowScope() async {
    final scope = await RowScope.current();
    if (scope == null) {
      throw const RowScopeException(RowScopeFailure.notLinked);
    }
    return scope;
  }

  /// Enable/disable M-Pesa payments
  static Future<void> setMpesaEnabled(bool enabled) async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) throw StateError('Shop is not linked to backend');

    await _dio.patch('$backendUrl/tenant/settings', data: {
      'mpesaEnabled': enabled,
    });
  }

  /// Registers the shop's own Till or Paybill through the platform's
  /// server-side PayHero account. No PayHero credential is accepted by the
  /// mobile app.
  static Future<int> registerMpesaChannel({
    required String channelType,
    required String shortCode,
    String? accountNumber,
  }) async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    final response = await _dio
        .post('$backendUrl/tenant/mpesa/channel', data: <String, dynamic>{
      'channelType': channelType.toLowerCase(),
      'shortCode': shortCode,
      if (accountNumber != null && accountNumber.trim().isNotEmpty)
        'accountNumber': accountNumber.trim(),
    });
    final id = response.data is Map ? response.data['channelId'] : null;
    if (id is! int || id <= 0) {
      throw StateError('PayHero did not return a payment channel');
    }
    return id;
  }

  static Future<MpesaChannelConfiguration?> fetchMpesaChannel() async {
    await ensureInitialized();
    if (await tenantId == null) return null;
    final response = await _dio.get('$backendUrl/tenant/mpesa/channel');
    final data = response.data;
    if (data is! Map) {
      throw StateError('Backend returned an invalid M-Pesa channel response');
    }
    final channelIdValue = data['channelId'];
    final channelType = data['channelType'];
    final shortCode = data['shortCode'];
    final accountNumber = data['accountNumber'];
    final enabled = data['mpesaEnabled'];
    if (enabled is! bool ||
        (channelIdValue != null &&
            (channelIdValue is! num ||
                !channelIdValue.isFinite ||
                channelIdValue <= 0 ||
                channelIdValue.truncateToDouble() != channelIdValue)) ||
        (channelType != null &&
            !const {'till', 'paybill', 'bank'}.contains(channelType)) ||
        (shortCode != null && shortCode is! String) ||
        (accountNumber != null && accountNumber is! String)) {
      throw StateError('Backend returned an invalid M-Pesa channel response');
    }
    return MpesaChannelConfiguration(
      mpesaEnabled: enabled,
      channelId: (channelIdValue as num?)?.toInt(),
      channelType: channelType as String?,
      shortCode: shortCode as String?,
      accountNumber: accountNumber as String?,
    );
  }

  static Future<void> removeMpesaChannel() async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    final response = await _dio.delete('$backendUrl/tenant/mpesa/channel');
    if (response.data is! Map || response.data['removed'] != true) {
      throw StateError('Backend did not confirm M-Pesa channel removal');
    }
  }

  /// Enable/disable eTIMS flag
  static Future<void> setEtimsEnabled(bool enabled) async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) throw StateError('Shop is not linked to backend');

    await _dio.patch('$backendUrl/tenant/settings', data: {
      'etimsEnabled': enabled,
    });
  }

  static Future<TaxEntitySnapshot?> fetchTaxEntity() async {
    await ensureInitialized();
    if (await tenantId == null) return null;
    try {
      final response = await _dio.get('$backendUrl/tenant/tax-entity');
      if (response.data is! Map || response.data['tax_entity'] == null) {
        return null;
      }
      final snapshot = TaxEntitySnapshot.fromResponse(
        Map<String, dynamic>.from(response.data as Map),
      );
      try {
        final returnResponse =
            await _dio.get('$backendUrl/tenant/tax-entity/vat-return');
        final returnJson = returnResponse.data is Map
            ? (returnResponse.data as Map)['vat_return']
            : null;
        if (returnJson is Map) {
          final merged = Map<String, dynamic>.from(response.data as Map);
          merged['vat_return'] = Map<String, dynamic>.from(returnJson);
          final snapshotWithVat = TaxEntitySnapshot.fromResponse(merged);
          try {
            final totResponse =
                await _dio.get('$backendUrl/tenant/tax-entity/tot-return');
            final totJson = totResponse.data is Map
                ? (totResponse.data as Map)['tot_return']
                : null;
            if (totJson is Map) {
              merged['tot_return'] = Map<String, dynamic>.from(totJson);
              return await _cacheTaxRuleAndReturn(
                  TaxEntitySnapshot.fromResponse(merged));
            }
          } on DioException catch (_) {}
          return await _cacheTaxRuleAndReturn(snapshotWithVat);
        }
      } on DioException catch (_) {
        // The tax entity itself remains usable when no period return exists.
      }
      try {
        final totResponse =
            await _dio.get('$backendUrl/tenant/tax-entity/tot-return');
        final totJson = totResponse.data is Map
            ? (totResponse.data as Map)['tot_return']
            : null;
        if (totJson is Map) {
          final merged = Map<String, dynamic>.from(response.data as Map);
          merged['tot_return'] = Map<String, dynamic>.from(totJson);
          return await _cacheTaxRuleAndReturn(
              TaxEntitySnapshot.fromResponse(merged));
        }
      } on DioException catch (_) {}
      return await _cacheTaxRuleAndReturn(snapshot);
    } on DioException catch (_) {
      return null;
    }
  }

  static Future<TaxEntitySnapshot> _cacheTaxRuleAndReturn(
      TaxEntitySnapshot snapshot) async {
    final rule = snapshot.currentVatRule;
    if (rule != null) {
      await DatabaseHelper.instance
          .setSetting(DatabaseHelper.settingTaxRuleId, rule.id);
      await DatabaseHelper.instance
          .setSetting(DatabaseHelper.settingTaxRuleVersion, '${rule.version}');
    } else {
      await DatabaseHelper.instance
          .setSetting(DatabaseHelper.settingTaxRuleId, null);
      await DatabaseHelper.instance
          .setSetting(DatabaseHelper.settingTaxRuleVersion, null);
    }
    return snapshot;
  }

  static Future<TaxEntitySnapshot?> saveTaxEntity({
    required String legalForm,
    required String displayLabel,
    required List<String> obligations,
    required int accountingPeriodStartMonth,
    required String status,
    required DateTime effectiveFrom,
    String etimsOnboardingStatus = 'not_started',
    String? etimsMethod,
    String? outletReference,
    String? kraPin,
  }) async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    await _dio.patch('$backendUrl/tenant/tax-entity', data: {
      'legalForm': legalForm,
      'displayLabel': displayLabel,
      'registeredTaxObligations': obligations,
      'accountingPeriodStartMonth': accountingPeriodStartMonth,
      'status': status,
      'etimsOnboardingStatus': etimsOnboardingStatus,
      if (etimsMethod != null) 'etimsMethod': etimsMethod,
      'effectiveFrom': effectiveFrom.toUtc().toIso8601String(),
      if (outletReference != null) 'outletReference': outletReference,
      if (kraPin != null && kraPin.isNotEmpty) 'kraPin': kraPin,
    });
    return fetchTaxEntity();
  }

  /// Persists an intentional profile change for the currently linked shop.
  /// Offline profile state remains authoritative until the next successful
  /// retry; the caller may safely ignore transport failures.
  static Future<void> setBusinessProfile(ShopProfile profile) async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    await _dio.patch('$backendUrl/tenant/settings', data: {
      'businessProfile': profile.wireValue,
    });
  }

  /// Syncs the owner's separately captured operational business details.
  /// This endpoint is tenant-scoped and is not a commercial contribution path.
  static Future<void> syncBusinessContext(BusinessContext context) async {
    await ensureInitialized();
    if (await tenantId == null) return;
    context.validate();
    await _dio.put('$backendUrl/tenant/business-context', data: {
      'primaryActivityCode': context.primaryActivityCode,
      'primaryActivityStatus': context.primaryActivityStatus,
      'activityScheme': context.primaryActivityCode == null ? null : 'KESIC',
      'activityVersion':
          context.primaryActivityCode == null ? null : context.activityVersion,
      'secondaryActivityCodes': context.secondaryActivityCodes,
      'operatorRoles': context.operatorRoles,
      'salesChannels': context.salesChannels,
      'countyCode': context.countyCode,
      'settlementContext': context.settlementContext,
      'fieldProvenance': context.fieldProvenance,
      'confirmedAt': context.confirmedAtUtc,
      'schemaVersion': context.schemaVersion,
    });
  }

  static Future<void> syncLocalBusinessContextToBackend() async {
    if (await tenantId == null) return;
    await syncBusinessContext(
        await DatabaseHelper.instance.getBusinessContext());
  }

  static Future<void> syncCommercialConsentGrant(
      CommercialConsentGrant grant) async {
    await ensureInitialized();
    if (await tenantId == null) return;
    grant.validate();
    final response =
        await _dio.put('$backendUrl/tenant/commercial-consent', data: {
      'scopes': grant.scopes,
      'noticeVersion': grant.noticeVersion,
      'noticeDigest': grant.noticeDigest,
      'termsVersion': CommercialConsentGrant.currentTermsPrivacyVersion,
      'schemaVersion': grant.schemaVersion,
      'dictionaryVersion': grant.dictionaryVersion,
      'appVersion': grant.appVersion,
      'captureMethod': grant.captureMethod,
      'authorityEvidence': grant.authorityEvidence,
    });
    final responseData = response.data as Map<String, dynamic>? ?? const {};
    final serverGrant = responseData['grant'];
    if (serverGrant is Map<String, dynamic>) {
      final effectiveAt = serverGrant['effectiveAt'] as String?;
      if (effectiveAt != null) {
        await DatabaseHelper.instance.setCommercialConsentGrantEffectiveAt(
          grant.grantUuid,
          DateTime.parse(effectiveAt).toUtc().toIso8601String(),
        );
      }
    }
    await DatabaseHelper.instance
        .markCommercialConsentGrantSynced(grant.grantUuid);
  }

  static Future<
      ({
        bool liveAccessEnabled,
        List<MerchantDataShareInstitution> institutions
      })> fetchMerchantDataShareInstitutions() async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    final response =
        await _dio.get('$backendUrl/tenant/data-sharing/institutions');
    final data = response.data;
    if (data is! Map<String, dynamic> || data['institutions'] is! List) {
      throw const FormatException('Institution list response is invalid');
    }
    return (
      liveAccessEnabled: data['liveAccessEnabled'] == true,
      institutions: (data['institutions'] as List)
          .whereType<Map<String, dynamic>>()
          .map(MerchantDataShareInstitution.fromJson)
          .toList(growable: false),
    );
  }

  static Future<List<MerchantDataShareGrant>>
      fetchMerchantDataShareGrants() async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    final response = await _dio.get('$backendUrl/tenant/data-sharing/grants');
    final data = response.data;
    if (data is! Map<String, dynamic> || data['grants'] is! List) {
      throw const FormatException('Institution grant response is invalid');
    }
    return (data['grants'] as List)
        .whereType<Map<String, dynamic>>()
        .map(MerchantDataShareGrant.fromJson)
        .toList(growable: false);
  }

  static Future<Map<String, dynamic>> createMerchantDataShareGrant({
    required String requestId,
    required String partnerId,
    required String purpose,
    required List<String> scopes,
    required DateTime periodStart,
    required DateTime periodEnd,
    required DateTime expiresAt,
    required bool confirmConsent,
  }) async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    final noticeDigest =
        'sha256:${sha256.convert(utf8.encode(MerchantDataShareNotice.text))}';
    final response =
        await _dio.post('$backendUrl/tenant/data-sharing/grants', data: {
      'requestId': requestId,
      'partnerId': partnerId,
      'purpose': purpose,
      'scopes': scopes,
      'periodStart': periodStart.toUtc().toIso8601String(),
      'periodEnd': periodEnd.toUtc().toIso8601String(),
      'expiresAt': expiresAt.toUtc().toIso8601String(),
      'noticeVersion': MerchantDataShareNotice.version,
      'noticeDigest': noticeDigest,
      'confirmConsent': confirmConsent,
    });
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Institution grant response is invalid');
    }
    return data;
  }

  static Future<void> revokeMerchantDataShareGrant(String grantId) async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError('Shop is not linked to backend');
    }
    await _dio.post('$backendUrl/tenant/data-sharing/grants/$grantId/revoke');
  }

  static Future<bool> retryPendingCommercialConsentGrant() async {
    await ensureInitialized();
    if (await tenantId == null) return false;
    final grant =
        await DatabaseHelper.instance.getPendingCommercialConsentGrant();
    if (grant == null) return false;
    await syncCommercialConsentGrant(grant);
    return true;
  }

  static Future<void> withdrawCommercialConsentGrant() async {
    await ensureInitialized();
    final withdrawnAtUtc =
        await DatabaseHelper.instance.withdrawCommercialConsentGrants();
    if (await tenantId == null) return;
    await _dio.post(
      '$backendUrl/tenant/commercial-consent/withdraw',
      data: {'withdrawnAtUtc': withdrawnAtUtc},
    );
    await DatabaseHelper.instance
        .markCommercialConsentWithdrawalsSynced(withdrawnAtUtc);
  }

  static Future<bool> retryPendingCommercialConsentWithdrawal() async {
    await ensureInitialized();
    if (await tenantId == null) return false;
    final withdrawnAtUtc =
        await DatabaseHelper.instance.getPendingCommercialConsentWithdrawal();
    if (withdrawnAtUtc == null) return false;
    await _dio.post(
      '$backendUrl/tenant/commercial-consent/withdraw',
      data: {'withdrawnAtUtc': withdrawnAtUtc},
    );
    await DatabaseHelper.instance
        .markCommercialConsentWithdrawalsSynced(withdrawnAtUtc);
    return true;
  }

  static Future<void> submitCommercialContributionBatch(
      Map<String, dynamic> batch) async {
    await ensureInitialized();
    if (await tenantId == null) {
      throw StateError(
        'Commercial contribution upload requires an active backend tenant.',
      );
    }
    await _dio.post(
      '$backendUrl/tenant/commercial-contributions/batches',
      data: batch,
    );
  }

  // ---------------- eTIMS ----------------

  /// Asks the backend to issue a KRA receipt for one sale.
  ///
  /// Called from the pending queue rather than from the checkout path, and that
  /// placement is the whole design: the customer has already paid and the sale
  /// is already committed, so a KRA outage here delays an invoice and nothing
  /// else. Issuing inline would mean an unreachable tax authority can stop a
  /// shop taking money.
  ///
  /// Amounts go over the wire as integer minor units, matching how they are
  /// stored. The backend contract predates the move to minor units and speaks
  /// major units for catalogue prices, so every figure here is converted
  /// explicitly rather than relying on the wire shape — sending a `Money`
  /// object would serialise as the text "Money(4050 minor units)".
  static Future<EtimsIssueResult> issueEtimsReceipt(
    Map<String, dynamic> payload, {
    String? deviceId,
    CancelToken? cancelToken,
  }) async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) {
      // Not linked: a configuration problem, but transient — the sale stays
      // queued and retries once the shop links, instead of being rejected.
      throw const EtimsNotLinkedException(
          'This shop is not linked to the backend, so receipts cannot be issued.');
    }

    final receiptNumber = payload['receipt_number'] as String?;
    final response = await _dio.post(
      '$backendUrl/etims/receipts',
      data: {...payload, if (deviceId != null) 'device_id': deviceId},
      options: Options(headers: {
        if (receiptNumber != null && receiptNumber.trim().isNotEmpty)
          'Idempotency-Key': receiptNumber.trim(),
      }),
      cancelToken: cancelToken,
    );
    final data = response.data as Map<String, dynamic>? ?? const {};
    // Respect the backend's own status: a returned number is not enough — KRA
    // may return a number with status "pending" or "rejected", and the till
    // must not treat it as issued.
    final status = data['status'] as String?;
    if (status != null && status != 'issued' && status != 'success') {
      throw EtimsRejectedException(
          'KRA has not issued this receipt (status: $status).');
    }
    final kraReceiptNumber = data['kra_receipt_number'];
    if (kraReceiptNumber is! String || kraReceiptNumber.trim().isEmpty) {
      throw StateError('The backend returned no KRA receipt number');
    }
    return EtimsIssueResult(
      kraReceiptNumber: kraReceiptNumber.trim(),
      verificationUrl: data['verification_url'] as String?,
      qrPayload: data['qr_payload'] as String?,
    );
  }

  /// How many receipts are still waiting to be issued.
  static Future<EtimsQueueStatus> getEtimsQueueStatus() async {
    await ensureInitialized();
    final response = await _dio.get('$backendUrl/etims/status');
    final data = response.data as Map<String, dynamic>? ?? const {};
    return EtimsQueueStatus(
      configured: data['configured'] == true,
      pending: (data['pending_upload'] as num?)?.toInt() ?? 0,
      rejected: (data['rejected'] as num?)?.toInt() ?? 0,
      deviceStatus: data['device_status'] as String?,
      tin: data['tin'] as String?,
    );
  }

  /// The Z-report for a day, as KRA requires it at close of trade.
  ///
  /// Generated server-side because it has to reconcile against the receipts
  /// KRA has actually accepted, which the till cannot know.
  static Future<Map<String, dynamic>> getEtimsZReport({
    DateTime? date,
  }) async {
    await ensureInitialized();
    final response =
        await _dio.get('$backendUrl/etims/z-report', queryParameters: {
      if (date != null) 'date': _isoDate(date),
    });
    return (response.data as Map<String, dynamic>?) ?? const {};
  }

  static String _isoDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// Pushes the till's TIN and device registration to the backend.
  ///
  /// The TIN is legally significant and is never accepted from a client without
  /// the backend confirming it against KRA's registration.
  static Future<void> registerEtimsDevice({
    required String tin,
    required String deviceId,
    String? deviceName,
  }) async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) {
      throw const EtimsNotLinkedException(
          'Link your shop to the backend before registering an eTIMS device.');
    }
    await _dio.post('$backendUrl/etims/device', data: {
      'tin': tin,
      'device_id': deviceId,
      if (deviceName != null && deviceName.isNotEmpty)
        'device_name': deviceName,
    });
  }

  /// Pushes a stock correction to the backend.
  ///
  /// `/products/sync` no longer carries `stockQty` for existing rows because
  /// the server is the authority there, so this is how a break, a delivery or a
  /// count reaches it. Best effort: the local ledger is already updated, and a
  /// failed push is surfaced rather than silently dropped.
  ///
  /// NEVER THROWS. The local adjustment has already been written by the time
  /// this is called, so an exception escaping here would be caught by the
  /// caller's error handler and reported as a failed adjustment — and the
  /// natural response to "the adjustment failed" is to run it again, which
  /// applies the delta twice. A push that did not happen is a "saved on this
  /// phone only" outcome, not a failure of the adjustment.
  static Future<bool> adjustStockOnBackend({
    required Product product,
    required num delta,
    String? reason,
    String? staffProfileId,
  }) async {
    try {
      await ensureInitialized();
      final tid = await tenantId;
      if (tid == null) return false;
      final remoteId = product.remoteId;
      if (remoteId == null) return false;
      // The remote id names a row in one tenant's namespace. If the shop has
      // been relinked since that id was minted, the write would land on a
      // foreign row, so the scope is checked rather than assumed.
      await _assertRowsInScope();
      await _dio.post('$backendUrl/products/stock-adjust', data: {
        'product_id': remoteId,
        'delta': delta,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        if (staffProfileId != null) 'staff_profile_id': staffProfileId,
      });
      return true;
    } on DioException {
      return false;
    } catch (_) {
      // A scope violation, a misconfigured backend, an unreachable tenant —
      // none of them undo the local adjustment, so none of them may be
      // reported as one.
      return false;
    }
  }

  /// Builds the single shared product payload both sync paths send to the
  /// backend. Extracted so the single-row and bulk paths can never drift apart:
  /// a field added to one is added to both.
  ///
  /// Major units on the wire: the backend contract predates the move to
  /// integer cents and is expressed in shillings. Sending a Money object
  /// here would serialise as "Money(4050 minor units)".
  static Map<String, dynamic> _productPayload(Product product,
          {double? openingStockQty, String? syncKey, String? gtin}) =>
      {
        'id': product.id,
        'remoteId': product.remoteId,
        if (syncKey != null) 'syncKey': syncKey,
        'name': product.name,
        'category': product.category,
        'costPrice': product.costPrice.asMajor,
        'sellPrice': product.sellPrice.asMajor,
        'stockQty': product.stockQty,
        if (openingStockQty != null) 'openingStockQty': openingStockQty,
        'reorderLevel': product.reorderLevel,
        'bottleMl': product.bottleMl,
        'unit': product.unit.wire,
        'mlPerKg': product.millilitresPerKilogram,
        'halfPrice': product.halfPrice?.asMajor,
        'quarterPrice': product.quarterPrice?.asMajor,
        'exciseStampBatch': product.exciseStampBatch,
        'active': product.active,
        'productUuid': product.productUuid,
        if (gtin != null) 'gtin': gtin,
        'itemKind': product.itemKind,
        'gpcCode': product.gpcCode,
        'gpcVersion': product.gpcVersion,
        'gpcMappingStatus': product.gpcMappingStatus,
        'merchantSku': product.merchantSku,
        'brandLabelLocal': product.brandLabelLocal,
        'externalUnitCode': product.externalUnitCode,
        'unitScheme': product.unitScheme,
        'unitVersion': product.unitVersion,
        'unitMappingStatus': product.unitMappingStatus,
        'packQuantity': product.packQuantity,
        'packUnitCode': product.packUnitCode,
        'identityProvenance': product.identityProvenance,
      };

  static Map<String, dynamic> _variantPayload(ProductVariant variant,
          {required String remoteProductId}) =>
      {
        'id': variant.id,
        'productId': remoteProductId,
        'name': variant.name,
        'sku': variant.sku,
        'unit': variant.unit.wire,
        'sizeMl': variant.sizeMl,
        'sellPrice': variant.sellPrice.asMajor,
        'costPrice': variant.costPrice.asMajor,
        'stockQty': variant.stockQty,
        'reservedQty': variant.reservedQty,
        'reorderLevel': variant.reorderLevel,
        'position': variant.position,
        'active': variant.active,
      };

  @visibleForTesting
  static List<ProductVariant> variantsReadyForSync(
    List<ProductVariant> variants,
    Map<int, String> remoteProductIds,
  ) =>
      variants
          .where((variant) =>
              remoteProductIds[variant.productId]?.isNotEmpty == true)
          .toList(growable: false);

  @visibleForTesting
  static bool productReferencesReadyForSync(
    Iterable<int> productIds,
    Map<int, String> remoteProductIds,
  ) =>
      productIds.every(
          (productId) => remoteProductIds[productId]?.isNotEmpty == true);

  @visibleForTesting
  static bool reorderRecordReadyForSync(
    Map<String, dynamic> record,
    Map<int, String> remoteProductIds,
  ) {
    final payload = record['payload'];
    if (payload is! Map) return false;
    final kind = record['kind'];
    if (kind == 'product_supplier') {
      final productId = (payload['product_id'] as num?)?.toInt();
      return productId != null &&
          remoteProductIds[productId]?.isNotEmpty == true;
    }
    if (kind == 'purchase_order') {
      final lines = payload['lines'];
      if (lines is! List) return false;
      if (lines.any((line) => line is! Map)) return false;
      return lines.whereType<Map>().every((line) {
        final productId = (line['product_id'] as num?)?.toInt();
        return productId != null &&
            remoteProductIds[productId]?.isNotEmpty == true;
      });
    }
    return true;
  }

  @visibleForTesting
  static String costPoolTypeForSync(String value) => switch (value) {
        'lot' => 'lot',
        'bale' => 'bale',
        'rolling_stock' => 'rolling_stock',
        _ => 'lot',
      };

  @visibleForTesting
  static bool laybyReadyForSync(
    Map<String, dynamic> row,
    Map<int, String> customerUuids,
    Map<int, String> productRemoteIds,
  ) {
    final customerId = (row['customer_id'] as num?)?.toInt();
    final customerUuid = row['customer_uuid'];
    if (customerUuid is! String || customerUuid.trim().isEmpty) {
      if (customerId == null || customerUuids[customerId]?.isNotEmpty != true) {
        return false;
      }
    }
    final items = row['items'];
    if (items is! List || items.isEmpty) return false;
    return items.whereType<Map>().length == items.length &&
        items.whereType<Map>().every((item) {
          final productId = (item['product_id'] as num?)?.toInt();
          return productId != null &&
              productRemoteIds[productId]?.isNotEmpty == true;
        });
  }

  /// Syncs one product to the backend immediately after it is edited.
  ///
  /// The bulk path runs on the auto-sync timer, so a price or name change is
  /// invisible to the backend for up to six hours — long enough for the shop to
  /// sell at a stale price. Pushing the single edited row keeps the catalogue
  /// current without re-sending the whole inventory.
  static Future<void> syncProductToBackend(Product product) async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) return;
    if (product.id == null) return;
    // The same scope check the bulk syncs carry.
    //
    // This single-row path runs after every product save, so it was the busiest
    // unguarded write in the app: a price edited after a relink posted a
    // `remote_id` minted under the previous tenant, and the caller swallowed
    // the result, so the cross-tenant write was silent.
    await _assertRowsInScope();
    final deviceId = await _syncDeviceId();
    final verifiedGtins = await DatabaseHelper.instance
        .getVerifiedGtinsForProducts([product.id!]);
    final openingStockQty = product.remoteId == null
        ? await DatabaseHelper.instance.openingStockQtyForProduct(product.id!)
        : null;
    final response = await _dio.post('$backendUrl/products/sync', data: {
      'products': [
        _productPayload(
          product,
          openingStockQty: openingStockQty,
          syncKey: product.id == null ? null : '$deviceId:${product.id}',
          gtin: verifiedGtins[product.id],
        ),
      ],
    });

    final synced = response.data['synced'] as List?;
    if (synced == null) return;
    for (final item in synced) {
      final remoteId = item['remoteId'];
      // A newly created product has no remote id until the server assigns one.
      if (remoteId is String && remoteId.isNotEmpty) {
        await DatabaseHelper.instance.setProductRemoteId(product.id!, remoteId);
      }
    }
  }

  /// Pushes one locally saved product, and its variants, without blocking the
  /// local save. The row is re-read by its generated local ID so newly-created
  /// products always carry the ID assigned by SQLite.
  static void syncProductToBackendInBackground(int productId) {
    unawaited(_syncProductToBackendBestEffort(productId));
  }

  static Future<void> _syncProductToBackendBestEffort(int productId) async {
    try {
      final product = await DatabaseHelper.instance.getProductById(productId);
      if (product == null) return;
      await syncProductToBackend(product);
      await syncVariantsToBackend(productId: productId);
    } catch (error, stackTrace) {
      debugPrint(
        'Best-effort product sync failed: $error\n$stackTrace',
      );
    }
  }

  /// Starts a full catalogue upload after an import has committed locally.
  static void syncProductsToBackendInBackground() {
    unawaited(_syncProductsToBackendBestEffort());
  }

  static Future<void> _syncProductsToBackendBestEffort() async {
    try {
      await syncProductsToBackend();
    } catch (error, stackTrace) {
      debugPrint(
        'Best-effort catalogue sync failed: $error\n$stackTrace',
      );
    }
  }

  /// Sync local products to backend (bulk upsert)
  static Future<void> syncProductsToBackend() async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) return;

    // Row-level scope, enforced before anything is posted. If the tenant this
    // shop is bound to now is not the one its `remote_id`s were minted under,
    // those ids are cleared rather than sent: they name rows in a namespace this
    // shop no longer belongs to.
    await _assertRowsInScope();

    final products =
        await DatabaseHelper.instance.getProducts(activeOnly: false);

    if (products.isEmpty) return;

    final deviceId = await _syncDeviceId();
    // Keep requests bounded for a catalogue that was edited while a till was
    // offline for months. Earlier batches are committed locally immediately;
    // if a later request fails, the next cycle resumes with only that suffix.
    const batchSize = 200;
    for (var start = 0; start < products.length; start += batchSize) {
      final batch = products.skip(start).take(batchSize).toList();
      final verifiedGtins = await DatabaseHelper.instance
          .getVerifiedGtinsForProducts(
              batch.map((p) => p.id).whereType<int>().toList());
      final openingStockByProduct =
          await DatabaseHelper.instance.openingStockQtyForProducts(
        batch
            .where((p) => p.remoteId == null && p.id != null)
            .map((p) => p.id!)
            .toList(),
      );
      final payloads = <Map<String, dynamic>>[];
      for (final product in batch) {
        final openingStockQty = product.remoteId == null && product.id != null
            ? openingStockByProduct[product.id]
            : null;
        payloads.add(_productPayload(
          product,
          openingStockQty: openingStockQty,
          syncKey: product.id == null ? null : '$deviceId:${product.id}',
          gtin: verifiedGtins[product.id],
        ));
      }
      final response = await _dio.post('$backendUrl/products/sync', data: {
        'products': payloads,
      });

      // Update local DB in one transaction per batch. This keeps each retry
      // idempotent without turning a large catalogue sync into one enormous
      // request or one write transaction.
      final synced = response.data['synced'] as List?;
      if (synced == null) return;
      final pairs = <int, String>{};
      for (final item in synced) {
        final localId = item['localId'];
        final remoteId = item['remoteId'];
        if (localId is int && remoteId is String && remoteId.isNotEmpty) {
          pairs[localId] = remoteId;
        }
      }
      if (pairs.isNotEmpty) {
        await DatabaseHelper.instance.setProductRemoteIds(pairs);
      }
    }
    // Variants are part of the catalogue — sync them alongside products so any
    // till can browse and sell the current Fashion variant catalogue.
    await syncVariantsToBackend();
  }

  /// Sync local product variants to the backend (bulk upsert).
  ///
  /// Variants are the per-size/colour rows under a parent product. Without this
  /// domain, another till cannot browse or sell the current Fashion variant
  /// catalogue even though parent products sync fine.
  static Future<void> syncVariantsToBackend({int? productId}) async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) return;

    final variants = productId == null
        ? await DatabaseHelper.instance.getAllVariants()
        : await DatabaseHelper.instance
            .getVariants(productId, activeOnly: false);
    if (variants.isEmpty) return;

    await _assertRowsInScope();

    final deviceId = await _syncDeviceId();
    final Map<int, String> productRemoteIds;
    if (productId == null) {
      productRemoteIds = await _productRemoteIds();
    } else {
      final product = await DatabaseHelper.instance.getProductById(productId);
      final remoteId = product?.remoteId;
      productRemoteIds = remoteId == null
          ? <int, String>{}
          : <int, String>{productId: remoteId};
    }
    final uploadable = variantsReadyForSync(variants, productRemoteIds);
    // Product sync establishes the parent IDs first. Keep variants pending
    // when that catalogue write has not completed instead of posting a local
    // integer ID that the backend cannot use as a Product foreign key.
    if (uploadable.isEmpty) return;
    const batchSize = 200;
    for (var start = 0; start < uploadable.length; start += batchSize) {
      final batch = uploadable.skip(start).take(batchSize).toList();
      final payloads = batch
          .map((v) => _variantPayload(v,
              remoteProductId: productRemoteIds[v.productId]!)
            ..addAll({'syncKey': '$deviceId:${v.id ?? v.productId}'}))
          .toList();
      final response =
          await _dio.post('$backendUrl/product-variants/sync', data: {
        'variants': payloads,
      });

      final synced = response.data['synced'] as List?;
      if (synced == null) continue;
      final pairs = <int, String>{};
      for (final item in synced) {
        final localId = item['localId'];
        final remoteId = item['remoteId'];
        if (localId is int && remoteId is String && remoteId.isNotEmpty) {
          pairs[localId] = remoteId;
        }
      }
      if (pairs.isNotEmpty) {
        await DatabaseHelper.instance.setVariantRemoteIds(pairs);
      }
    }
  }

  /// Pulls variants created or edited on another till. Parent products are
  /// resolved by their tenant-scoped remote ids before the local merge.
  static Future<void> pullVariantsFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final products =
        await DatabaseHelper.instance.getProducts(activeOnly: false);
    final localProductsByRemoteId = <String, int>{
      for (final product in products)
        if (product.id != null && product.remoteId != null)
          product.remoteId!: product.id!,
    };
    final response = await _dio.get('$backendUrl/product-variants');
    final rows = response.data is Map ? response.data['productVariants'] : null;
    if (rows is! List) return;
    for (final raw in rows.whereType<Map>()) {
      final row = Map<String, dynamic>.from(raw);
      final remoteId = row['remoteId'] ?? row['id'];
      final remoteProductId = row['productId'];
      final productId = remoteProductId is String
          ? localProductsByRemoteId[remoteProductId]
          : null;
      if (remoteId is! String || remoteId.isEmpty || productId == null) {
        // A product may arrive later in the same offline window. Keep the
        // variant on the server and let the next catalogue pull resolve it.
        continue;
      }
      await DatabaseHelper.instance.mergeRemoteVariant(
        remoteId: remoteId,
        productId: productId,
        name: row['name'] as String? ?? 'Variant',
        sku: row['sku'] as String? ?? '',
        unit: row['unit'] as String? ?? 'each',
        sizeMl: (row['sizeMl'] as num?)?.toInt() ?? 0,
        sellPrice: (row['sellPrice'] as num?)?.toDouble() ?? 0,
        costPrice: (row['costPrice'] as num?)?.toDouble() ?? 0,
        stockQty: (row['stockQty'] as num?)?.toDouble() ?? 0,
        reservedQty: (row['reservedQty'] as num?)?.toDouble() ?? 0,
        reorderLevel: (row['reorderLevel'] as num?)?.toInt() ?? 0,
        position: (row['position'] as num?)?.toInt() ?? 0,
        active: row['active'] == true,
      );
    }
  }

  /// Sync Open profile cost pools to the backend (bulk upsert).
  static Future<void> syncCostPoolsToBackend() async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) return;
    await _assertRowsInScope();

    final pools =
        await DatabaseHelper.instance.getCostPools(includeCancelled: true);
    if (pools.isEmpty) return;

    final deviceId = await _syncDeviceId();
    const batchSize = 200;
    for (var start = 0; start < pools.length; start += batchSize) {
      final batch = pools.skip(start).take(batchSize).toList();
      final payloads = batch.map((p) {
        return {
          'uuid': p['uuid'],
          'id': p['id'],
          'name': p['name'],
          'poolType': costPoolTypeForSync(p['pool_type'] as String? ?? 'lot'),
          'investedMinor': p['invested_minor'],
          'recoveredMinor': p['recovered_minor'],
          'profitMinor': p['profit_minor'],
          'writtenOffMinor': p['written_off_minor'],
          'remainingQuantityMicrounits': p['remaining_quantity_microunits'],
          'status': p['status'],
          'createdAt': p['created_at'],
          'syncKey': '$deviceId:pool:${p['id']}',
        };
      }).toList();
      await _dio
          .post('$backendUrl/cost-pools/sync', data: {'costPools': payloads});
    }
  }

  static Future<void> pullCostPoolsFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final response = await _dio.get('$backendUrl/cost-pools');
    final rows = response.data is Map ? response.data['costPools'] : null;
    if (rows is! List) return;
    for (final row in rows.whereType<Map>()) {
      await DatabaseHelper.instance
          .mergeRemoteCostPool(Map<String, dynamic>.from(row));
    }
  }

  /// Sync Open profile owner transactions to the backend (bulk upsert).
  static Future<void> syncOwnerTransactionsToBackend() async {
    await ensureInitialized();
    final tid = await tenantId;
    if (tid == null) return;
    await _assertRowsInScope();

    final transactions = await DatabaseHelper.instance.getOwnerTransactions();
    if (transactions.isEmpty) return;

    final deviceId = await _syncDeviceId();
    final staff = await DatabaseHelper.instance.getStaff(activeOnly: false);
    final staffRemoteIds = <int, String>{
      for (final profile in staff)
        if (profile.id != null && profile.remoteId?.isNotEmpty == true)
          profile.id!: profile.remoteId!,
    };
    const batchSize = 200;
    for (var start = 0; start < transactions.length; start += batchSize) {
      final batch = transactions.skip(start).take(batchSize).toList();
      final payloads = batch.map((t) {
        return {
          'uuid': t['uuid'],
          'id': t['id'],
          'transactionType': t['transaction_type'],
          'amountMinor': t['amount_minor'],
          'shiftId': t['shift_id'],
          // Staff ids are tenant-scoped opaque backend identities. A local
          // SQLite integer is not portable across tills, so omit it until the
          // staff sync has established the remote profile id.
          'staffId': staffRemoteIds[(t['staff_id'] as num?)?.toInt()],
          'staffName': t['staff_name'],
          'note': t['note'],
          'createdAt': t['created_at'],
          'syncKey': '$deviceId:owner:${t['id']}',
        };
      }).toList();
      await _dio.post('$backendUrl/owner-transactions/sync',
          data: {'ownerTransactions': payloads});
    }
  }

  static Future<void> pullOwnerTransactionsFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final response = await _dio.get('$backendUrl/owner-transactions');
    final rows =
        response.data is Map ? response.data['ownerTransactions'] : null;
    if (rows is! List) return;
    for (final row in rows.whereType<Map>()) {
      await DatabaseHelper.instance
          .mergeRemoteOwnerTransaction(Map<String, dynamic>.from(row));
    }
  }

  /// Pulls catalogue and stock changes made by another device in this tenant.
  /// Upload runs first in the automatic cycle, so this cannot overwrite a
  /// local product that has not yet been offered to the server.
  static Future<void> pullProductsFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final localProducts =
        await DatabaseHelper.instance.getProducts(activeOnly: false);
    final localByRemoteId = <String, Product>{
      for (final product in localProducts)
        if (product.remoteId != null) product.remoteId!: product,
    };
    var offset = 0;
    while (true) {
      final response = await _dio.get('$backendUrl/products', queryParameters: {
        'limit': 200,
        'offset': offset,
      });
      final data = response.data;
      // Accept the old list response during a rolling deployment, while new
      // servers return bounded pages with an explicit continuation offset.
      final rows = data is List
          ? data
          : data is Map && data['products'] is List
              ? data['products'] as List
              : const <dynamic>[];
      for (final raw in rows.whereType<Map>()) {
        final remoteId = raw['id'];
        if (remoteId is! String || remoteId.isEmpty) continue;
        final localProduct = localByRemoteId[remoteId];
        final unsyncedStockDelta = localProduct?.id == null
            ? 0.0
            : await DatabaseHelper.instance
                .unsyncedStockDeltaForProduct(localProduct!.id!);
        await DatabaseHelper.instance.mergeRemoteProduct(
          remoteId: remoteId,
          name: raw['name'] as String? ?? 'Unnamed product',
          category: raw['category'] as String? ?? 'General',
          costPriceMinor: Money.fromMajor(raw['costPrice'] ?? 0).minorUnits,
          sellPriceMinor: Money.fromMajor(raw['sellPrice'] ?? 0).minorUnits,
          stockQty: (raw['stockQty'] as num?)?.toDouble() ??
              double.tryParse('${raw['stockQty'] ?? 0}') ??
              0,
          reorderLevel: (raw['reorderLevel'] as num?)?.toInt() ?? 0,
          bottleMl: (raw['bottleMl'] as num?)?.toInt() ?? 750,
          unit: raw['unit'] as String? ?? 'each',
          millilitresPerKilogram: raw['mlPerKg'] is num
              ? (raw['mlPerKg'] as num).toDouble()
              : double.tryParse('${raw['mlPerKg'] ?? 0}') ?? 0,
          halfPriceMinor: raw['halfPrice'] == null
              ? null
              : Money.fromMajor(raw['halfPrice']).minorUnits,
          quarterPriceMinor: raw['quarterPrice'] == null
              ? null
              : Money.fromMajor(raw['quarterPrice']).minorUnits,
          exciseStampBatch: raw['exciseStampBatch'] as String? ?? '',
          active: raw['active'] == true,
          unsyncedStockDelta: unsyncedStockDelta,
        );
      }
      if (data is! Map || data['nextOffset'] is! num) break;
      offset = (data['nextOffset'] as num).toInt();
    }
  }

  /// Pushes the till's ledger to the server.
  ///
  /// ## WHY THIS EXISTS
  ///
  /// The till writes its sales OFFLINE, on the phone, and that is the whole
  /// point of it: a shop with no signal still sells, still takes the money and
  /// still knows what it sold.
  ///
  /// But the server had no way to learn about any of it. The only rows that
  /// ever reached the server were the M-Pesa ones — so CASH SALES, which are
  /// most of a shop's sales, never left the phone. The owner's account, the
  /// reports and the all-shops view were reading a ledger with holes in it.
  ///
  /// ## WHY IT IS SAFE TO PUSH THE SAME SALE TWICE
  ///
  /// A phone that was offline pushes the same sales again the next time it
  /// is online — that is the whole mechanism. The server keys each sale on
  /// the till's own id for it, so a re-push corrects the row it already has
  /// rather than making a second one, and a week's takings cannot become two
  /// weeks of takings.
  ///
  /// The local side keeps the same rule: a sale is marked pushed only when
  /// the server has confirmed it, so a sale the server did not accept is
  /// still pending and is tried again.
  static Future<void> syncSalesToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();

    // The server accepts bounded batches. Drain the backlog in one online
    // session so a shop that was offline for months does not wait another six
    // hours between every 500-sale page. Stop when a page makes no progress;
    // that leaves genuine stock conflicts queued for owner review rather than
    // spinning forever.
    final Map<int, String> remotes = await _productRemoteIds();
    final deviceId = await _syncDeviceId();
    while (true) {
      final List<Sale> sales = await DatabaseHelper.instance.getUnsyncedSales();
      if (sales.isEmpty) return;
      final paymentsBySale =
          await DatabaseHelper.instance.getSalePaymentsForSales(
        sales.where((s) => s.id != null).map((s) => s.id!).toList(),
      );
      final poolAllocationRows =
          await DatabaseHelper.instance.getSalePoolAllocationLinesForSales(
        sales.where((s) => s.id != null).map((s) => s.id!).toList(),
      );
      final poolAllocationRowsBySale = <int, List<Map<String, dynamic>>>{};
      for (final row in poolAllocationRows) {
        final saleId = (row['sale_id'] as num).toInt();
        (poolAllocationRowsBySale[saleId] ??= <Map<String, dynamic>>[])
            .add(row);
      }
      final payloads = <Map<String, dynamic>>[];
      for (final Sale sale in sales) {
        final tenders = sale.id == null
            ? const <SalePayment>[]
            : (paymentsBySale[sale.id!] ?? const <SalePayment>[]);
        final poolAllocations = sale.id == null
            ? const <Map<String, dynamic>>[]
            : _poolAllocationsPayload(
                poolAllocationRowsBySale[sale.id!] ??
                    const <Map<String, dynamic>>[],
              );
        payloads.add(
            _salePayload(sale, remotes, deviceId, tenders, poolAllocations));
      }
      final response = await _dio.post('$backendUrl/sales/sync', data: {
        'sales': payloads,
      });

      final synced = response.data['synced'] as List?;
      if (synced == null) return;
      final List<int> confirmed = <int>[];
      for (final item in synced) {
        final localId = item['localId'];
        if (localId is int) confirmed.add(localId);
      }
      await DatabaseHelper.instance.markSalesSynced(confirmed);
      final conflicts = response.data['conflicts'] as List?;
      if (conflicts != null && conflicts.isNotEmpty) {
        for (final raw in conflicts.whereType<Map>()) {
          final localId = raw['localId'];
          if (localId is! int) continue;
          final payload = payloads.firstWhere(
            (item) => item['localId'] == localId,
            orElse: () => <String, dynamic>{},
          );
          await DatabaseHelper.instance.recordSyncConflict(
            uuid: '$deviceId:$localId',
            kind: 'sale_stock',
            localId: localId,
            deviceId: deviceId,
            reason: raw['reason'] as String? ?? 'Sale needs stock review',
            payloadJson: payload.isEmpty ? null : jsonEncode(payload),
          );
        }
        debugPrint('Sales held for stock review: ${conflicts.length}');
      }
      if (confirmed.isEmpty || sales.length < 500) return;
    }
  }

  /// Starts an upload after a sale has been committed locally.
  ///
  /// The local ledger remains authoritative for checkout; failures leave the
  /// sale queued for the normal sync cycle and are logged for diagnosis.
  static void syncSalesToBackendInBackground() {
    unawaited(_syncSalesToBackendBestEffort());
  }

  static Future<void> _syncSalesToBackendBestEffort() async {
    try {
      await syncSalesToBackend();
    } catch (error, stackTrace) {
      debugPrint(
          'Sales upload deferred until the next sync: $error\n$stackTrace');
    }
  }

  /// Uploads only sanitized financial evidence. Customer, product-display and
  /// free-form fields remain in the owner operational copy or locally.
  static Future<void> syncFinancialEvidenceToBackend() async {
    await ensureInitialized();
    final workspaceUuid = await tenantId;
    if (workspaceUuid == null) return;
    final outbox = OutboxRepository.instance;
    final queuedEvents = await outbox.getUnacknowledgedEvents(
      workspaceUuid: workspaceUuid,
      aggregateType: 'financial_evidence_event',
      limit: 500,
    );
    final queuedPayloads = <Map<String, dynamic>>[];
    final queuedUuids = <String>{};
    for (final row in queuedEvents) {
      final decoded = jsonDecode(row['payload'] as String);
      if (decoded is! Map) {
        throw const FormatException(
            'Financial evidence outbox payload is invalid');
      }
      final payload = Map<String, dynamic>.from(decoded);
      if (payload['localId'] is! int || payload['uuid'] is! String) {
        throw const FormatException(
            'Financial evidence outbox identity is invalid');
      }
      queuedPayloads.add(payload);
      queuedUuids.add(payload['uuid'] as String);
    }
    final events =
        await DatabaseHelper.instance.getUnsyncedFinancialEvents(limit: 500);
    final legacyPayloads = events
        .where((event) => !queuedUuids.contains(event.uuid))
        .where((event) => event.id != null)
        .map((event) => <String, dynamic>{
              'localId': event.id,
              'uuid': event.uuid,
              'eventType': event.eventType,
              'sourceType': event.sourceType,
              'sourceId': event.sourceId,
              'occurredAtUtc': event.occurredAtUtc,
              'revenueMinor': event.revenueMinor,
              'cashInMinor': event.cashInMinor,
              'cashOutMinor': event.cashOutMinor,
              'cogsMinor': event.cogsMinor,
              'operatingExpenseMinor': event.operatingExpenseMinor,
              'taxCollectedMinor': event.taxCollectedMinor,
              'receivableDeltaMinor': event.receivableDeltaMinor,
              'payableDeltaMinor': event.payableDeltaMinor,
              'customerDepositDeltaMinor': event.customerDepositDeltaMinor,
              'inventoryDeltaMilliunits': event.inventoryDeltaMilliunits,
              if (event.syncIntegrityHash != null)
                'hashVersion': 'sanitized-v1',
              'previousHash': event.syncIntegrityHash == null
                  ? event.previousHash
                  : event.syncPreviousHash,
              'integrityHash': event.syncIntegrityHash ?? event.integrityHash,
            });
    final eventsToSync = <Map<String, dynamic>>[
      ...queuedPayloads,
      ...legacyPayloads,
    ]..sort((left, right) =>
        (left['localId'] as int).compareTo(right['localId'] as int));
    if (eventsToSync.length > 500) {
      eventsToSync.removeRange(500, eventsToSync.length);
    }
    if (eventsToSync.isEmpty) return;
    final submittedUuids =
        eventsToSync.map((event) => event['uuid'] as String).toSet();
    final deviceId = await _syncDeviceId();
    late final Response<dynamic> response;
    try {
      response = await _dio.post('$backendUrl/evidence/sync', data: {
        'deviceId': deviceId,
        'events': eventsToSync,
      });
    } on DioException catch (error) {
      for (final row in queuedEvents) {
        final payload = jsonDecode(row['payload'] as String) as Map;
        if (!submittedUuids.contains(payload['uuid'])) continue;
        await outbox.recordAttempt(
          row['operation_uuid'] as String,
          error.message ?? error.type.name,
        );
      }
      rethrow;
    }
    final synced = response.data is Map ? response.data['synced'] : null;
    if (synced is! List) {
      throw const FormatException(
          'Financial evidence sync response is invalid');
    }
    final ids = synced
        .whereType<Map>()
        .map((row) => row['localId'])
        .whereType<int>()
        .toList();
    await DatabaseHelper.instance.markFinancialEventsSynced(ids);
  }

  static Future<void> resolveSaleSyncConflict({
    required Map<String, dynamic> conflict,
    required String resolution,
  }) async {
    await ensureInitialized();
    final localId = conflict['local_id'];
    final deviceId = conflict['device_id'];
    final uuid = conflict['uuid'];
    if (localId is! int || deviceId is! String || uuid is! String) return;
    final response =
        await _dio.post('$backendUrl/sales/sync/conflicts/resolve', data: {
      'device_id': deviceId,
      'local_id': localId,
      'resolution': resolution,
    });
    if (response.data is Map && response.data['resolved'] == true) {
      await DatabaseHelper.instance.resolveSaleSyncConflict(
        uuid: uuid,
        localId: localId,
        resolution: resolution,
      );
    }
  }

  /// Mirrors customer accounts and their append-only credit ledger. This is
  /// intentionally a complete, idempotent batch: customers are small and the
  /// ledger is the audit trail, so retrying is safer than maintaining another
  /// local sync flag that could miss an edited customer.
  static Future<void> syncCustomersAndCreditToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final customers = await DatabaseHelper.instance.getAllCustomersForSync();
    if (customers.isEmpty) return;
    final byId = <int, String>{
      for (final customer in customers)
        if (customer.id != null) customer.id!: customer.uuid,
    };
    final entries = await DatabaseHelper.instance.getAllCreditEntriesForSync();
    final allocations =
        await DatabaseHelper.instance.getAllCreditAllocationsForSync();
    const customerBatchSize = 200;
    const entryBatchSize = 500;
    const allocationBatchSize = 500;
    for (var start = 0; start < customers.length; start += customerBatchSize) {
      final batch = customers.skip(start).take(customerBatchSize);
      await _dio.post('$backendUrl/credit/sync', data: {
        'customers': batch
            .map((customer) => <String, dynamic>{
                  'localUuid': customer.uuid,
                  'name': customer.name,
                  'phone': customer.phone,
                  'tin': customer.tin,
                  'notes': customer.notes,
                  'creditLimitMinor': customer.creditLimitMinor,
                  'balanceMinor': customer.balanceMinor,
                  'active': customer.active,
                  'createdAt': customer.createdAt,
                })
            .toList(),
        'entries': const <Map<String, dynamic>>[],
        'allocations': const <Map<String, dynamic>>[],
      });
    }
    for (var start = 0; start < entries.length; start += entryBatchSize) {
      final batch = entries.skip(start).take(entryBatchSize);
      await _dio.post('$backendUrl/credit/sync', data: {
        'customers': const <Map<String, dynamic>>[],
        'entries': batch
            .where((entry) => byId[entry.customerId] != null)
            .map((entry) => <String, dynamic>{
                  'localUuid': entry.uuid,
                  'customerUuid': byId[entry.customerId],
                  'entryType': entry.entryType.wire,
                  'amountMinor': entry.amountMinor,
                  'saleLocalId': entry.saleId,
                  'returnLocalId': entry.returnId,
                  'paymentMethod': entry.paymentMethod,
                  'reference': entry.reference,
                  'staffName': entry.staffName,
                  'note': entry.note,
                  'dueDate': entry.dueDate,
                  'createdAt': entry.createdAt,
                })
            .toList(),
        'allocations': const <Map<String, dynamic>>[],
      });
    }
    for (var start = 0;
        start < allocations.length;
        start += allocationBatchSize) {
      await _dio.post('$backendUrl/credit/sync', data: {
        'customers': const <Map<String, dynamic>>[],
        'entries': const <Map<String, dynamic>>[],
        'allocations':
            allocations.skip(start).take(allocationBatchSize).toList(),
      });
    }
  }

  /// Pushes complete Fashion lay-by snapshots. The server stores the current
  /// lifecycle state idempotently under the till's local id; item and payment
  /// rows remain embedded snapshots so admin reporting never needs local
  /// integer foreign keys from another device.
  static Future<void> syncLaybysToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final rows = await DatabaseHelper.instance.getUnsyncedLaybys();
    if (rows.isEmpty) return;
    final customers = await DatabaseHelper.instance.getAllCustomersForSync();
    final customerUuidById = <int, String>{
      for (final customer in customers)
        if (customer.id != null) customer.id!: customer.uuid,
    };
    final products =
        await DatabaseHelper.instance.getProducts(activeOnly: false);
    final productRemoteIdById = <int, String>{
      for (final product in products)
        if (product.id != null && product.remoteId != null)
          product.id!: product.remoteId!,
    };
    final uploadableRows = rows
        .where((row) => laybyReadyForSync(
              row,
              customerUuidById,
              productRemoteIdById,
            ))
        .toList(growable: false);
    if (uploadableRows.isEmpty) return;
    final deviceId = await _syncDeviceId();
    final payload = uploadableRows
        .map((row) => <String, dynamic>{
              'localId': row['id'],
              'deviceId': deviceId,
              'uuid': row['uuid'],
              'customerUuid': row['customer_uuid'] ??
                  customerUuidById[(row['customer_id'] as num?)!.toInt()],
              'status': row['status'],
              'totalMinor': row['total_minor'],
              'paidMinor': row['paid_minor'],
              'dueAt': row['due_at'],
              'createdAt': row['created_at'],
              'staffName': row['staff_name'],
              'staffId': row['staff_id'],
              'saleLocalId': row['sale_id'],
              'completedAt': row['completed_at'],
              'cancelledAt': row['cancelled_at'],
              'items': (row['items'] as List)
                  .whereType<Map>()
                  .map((item) => <String, dynamic>{
                        'productId': productRemoteIdById[
                            (item['product_id'] as num?)!.toInt()],
                        'productName': item['product_name'],
                        'variantId': item['variant_id'],
                        'variantName': item['variant_name'],
                        'qty': item['qty'],
                        'unitPriceMinor': item['unit_price_minor'],
                        'unitCostMinor': item['unit_cost_minor'],
                        'discountMinor': item['discount_minor'],
                        'totalMinor': item['total_minor'],
                      })
                  .toList(),
              'payments': (row['payments'] as List)
                  .whereType<Map>()
                  .map((payment) => <String, dynamic>{
                        'localId': payment['id'],
                        'method': payment['method'],
                        'amountMinor': payment['amount_minor'],
                        'direction': payment['direction'] ?? 'in',
                        'reference': payment['reference'],
                        'createdAt': payment['created_at'],
                        'staffName': payment['staff_name'],
                        'staffId': payment['staff_id'],
                      })
                  .toList(),
            })
        .toList();
    final response =
        await _dio.post('$backendUrl/laybys/sync', data: {'laybys': payload});
    final synced = response.data['synced'] as List?;
    final confirmed = <int>[
      for (final item in synced ?? const [])
        if (item is Map && item['localId'] is int) item['localId'] as int,
    ];
    await DatabaseHelper.instance.markLaybysSynced(confirmed);
  }

  static Future<void> syncExchangesToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final rows = await DatabaseHelper.instance.getUnsyncedExchanges();
    if (rows.isEmpty) return;
    final deviceId = await _syncDeviceId();
    final payload = rows
        .map((row) => <String, dynamic>{
              'localId': row['id'],
              'deviceId': deviceId,
              'uuid': row['uuid'],
              'originalSaleLocalId': row['original_sale_id'],
              'returnLocalId': row['return_id'],
              'replacementSaleLocalId': row['replacement_sale_id'],
              'status': row['status'],
              'returnedTotalMinor': row['returned_total_minor'],
              'replacementTotalMinor': row['replacement_total_minor'],
              'differenceMinor': row['difference_minor'],
              'differenceDirection': row['difference_direction'],
              'reason': row['reason'],
              'staffName': row['staff_name'],
              'staffId': row['staff_id'],
              'createdAt': row['created_at'],
            })
        .toList();
    final response = await _dio
        .post('$backendUrl/exchanges/sync', data: {'exchanges': payload});
    final synced = response.data['synced'] as List?;
    await DatabaseHelper.instance.markExchangesSynced([
      for (final item in synced ?? const [])
        if (item is Map && item['localId'] is int) item['localId'] as int,
    ]);
  }

  /// Pulls the tenant credit snapshot after upload. This makes balances and
  /// customer history available on another till without copying PINs or
  /// relying on device-local integer ids.
  static Future<void> pullCustomersAndCreditFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final customers = <Map<String, dynamic>>[];
    final entries = <Map<String, dynamic>>[];
    final allocations = <Map<String, dynamic>>[];
    var customerOffset = 0;
    var entryOffset = 0;
    var allocationOffset = 0;
    var customersDone = false;
    var entriesDone = false;
    var allocationsDone = false;
    while (true) {
      final response = await _dio
          .get('$backendUrl/credit/sync', queryParameters: <String, dynamic>{
        'customerLimit': 200,
        'customerOffset': customerOffset,
        'includeCustomers': !customersDone,
        'entryLimit': 500,
        'entryOffset': entryOffset,
        'includeEntries': !entriesDone,
        'allocationLimit': 500,
        'allocationOffset': allocationOffset,
        'includeAllocations': !allocationsDone,
      });
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : const <String, dynamic>{};
      if (!customersDone) {
        customers.addAll((data['customers'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row)));
      }
      if (!entriesDone) {
        entries.addAll((data['entries'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row)));
      }
      if (!allocationsDone) {
        allocations.addAll((data['allocations'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row)));
      }
      final nextCustomer = data['nextCustomerOffset'];
      final nextEntry = data['nextEntryOffset'];
      final nextAllocation = data['nextAllocationOffset'];
      if (!customersDone) {
        if (nextCustomer is num) {
          customerOffset = nextCustomer.toInt();
        } else {
          customersDone = true;
        }
      }
      if (!entriesDone) {
        if (nextEntry is num) {
          entryOffset = nextEntry.toInt();
        } else {
          entriesDone = true;
        }
      }
      if (!allocationsDone) {
        if (nextAllocation is num) {
          allocationOffset = nextAllocation.toInt();
        } else {
          allocationsDone = true;
        }
      }
      if (customersDone && entriesDone && allocationsDone) break;
    }
    await DatabaseHelper.instance.mergeRemoteCreditSnapshot(
      customers: customers,
      entries: entries,
      allocations: allocations,
    );
  }

  /// This device's product ids, mapped to the server's UUIDs.
  ///
  /// One read per sync, not one per row: a busy day is a few hundred sales and
  /// each one would otherwise walk the catalogue. A product that has never
  /// been synced has no remote id and is simply absent from the map — the
  /// callers send null, and the server keeps the name.
  static Future<Map<int, String>> _productRemoteIds() async {
    final List<Product> products =
        await DatabaseHelper.instance.getProducts(activeOnly: false);
    return <int, String>{
      for (final Product product in products)
        if (product.id != null && product.remoteId != null)
          product.id!: product.remoteId!,
    };
  }

  /// One sale, in the shape the server reads.
  ///
  /// The MONEY IS IN MINOR UNITS — the integer cents the till counts in. The
  /// server's columns are major units and it converts once, on the way in; a
  /// float of shillings would lose a cent on the way and a ledger that is a
  /// cent out is a ledger that does not reconcile against the drawer.
  static Map<String, dynamic> _salePayload(
    Sale sale,
    Map<int, String> productRemoteIds,
    String deviceId,
    List<SalePayment> tenders,
    List<Map<String, dynamic>> poolAllocations,
  ) =>
      {
        'localId': sale.id,
        'deviceId': deviceId,
        'staffName': sale.staffName,
        if (sale.buyerName?.trim().isNotEmpty ?? false)
          'buyerName': sale.buyerName!.trim(),
        if (sale.buyerTin?.trim().isNotEmpty ?? false)
          'buyerTin': sale.buyerTin!.trim(),
        'paymentMethod': sale.paymentMethod,
        'paymentReference': sale.paymentReference,
        'total': sale.total.minorUnits,
        'profit': sale.profit.minorUnits,
        'discountMinor': sale.discount.minorUnits,
        'paymentVerified': sale.paymentVerified,
        'amountTendered': sale.amountTendered.minorUnits,
        'changeGiven': sale.changeGiven.minorUnits,
        'createdAt': sale.createdAt,
        if (poolAllocations.isNotEmpty) 'poolAllocations': poolAllocations,
        if (tenders.isNotEmpty)
          'tenders': tenders
              .map((SalePayment tender) => <String, dynamic>{
                    'localUuid': tender.uuid,
                    'method': tender.method,
                    'amountMinor': tender.amountMinor,
                    'tenderedMinor': tender.tenderedMinor,
                    'changeMinor': tender.changeMinor,
                    'reference': tender.reference,
                    'status': tender.status.wire,
                    'createdAt': tender.createdAt.toIso8601String(),
                  })
              .toList(),
        'items': sale.items
            .map((SaleItem item) => <String, dynamic>{
                  // Null when the product has never been synced: the server
                  // still records the line by name, and linking it is better
                  // done late than a sale refused at the door.
                  'productId': productRemoteIds[item.productId],
                  'productName': item.productName,
                  'qty': item.qty,
                  'unitPrice': item.unitPrice.minorUnits,
                  'listUnitPriceMinor':
                      (item.listUnitPrice ?? item.unitPrice).minorUnits,
                  'discountMinor': item.discount.minorUnits,
                  'unitCost': item.unitCost.minorUnits,
                  'vatMinor': item.vatMinor,
                  'taxableMinor': item.taxableMinor,
                  'taxClass': item.taxClass,
                  'taxRuleId': item.taxRuleId,
                  'taxRuleVersion': item.taxRuleVersion,
                  'vatRateBps': item.vatRateBps,
                  'portion': item.portion,
                  'portionMl': item.portionMl,
                })
            .toList(),
      };

  static List<Map<String, dynamic>> _poolAllocationsPayload(
    List<Map<String, dynamic>> rows,
  ) {
    final byPool = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final poolUuid = row['pool_uuid'] as String;
      (byPool[poolUuid] ??= <Map<String, dynamic>>[]).add(row);
    }

    return byPool.entries.map((entry) {
      final lines = entry.value.map((row) {
        int value(String key) => (row[key] as num?)?.toInt() ?? 0;
        return <String, dynamic>{
          if (row['sale_item_local_id'] is num)
            'saleItemLocalId': value('sale_item_local_id'),
          'amountMinor': value('amount_minor'),
          'proceedsMinor': value('proceeds_minor'),
          'recoveryMinor': value('recovery_minor'),
          'profitMinor': value('profit_minor'),
          'quantityMicrounits': value('quantity_microunits'),
          'poolQuantityMicrounits': value('pool_quantity_microunits'),
        };
      }).toList();
      int total(String key) => lines.fold<int>(
            0,
            (sum, line) => sum + (line[key] as int),
          );
      return <String, dynamic>{
        'poolUuid': entry.key,
        'amountMinor': total('amountMinor'),
        'proceedsMinor': total('proceedsMinor'),
        'recoveryMinor': total('recoveryMinor'),
        'profitMinor': total('profitMinor'),
        'quantityMicrounits': total('quantityMicrounits'),
        'lineAllocations': lines,
      };
    }).toList();
  }

  /// Pushes the till's drawers to the server.
  ///
  /// A shift is opened OFFLINE — a shop with one device and its staff on it
  /// has no signal half the time, and a shift that needs a server is a shift
  /// nobody opens — and the shift is pushed when the phone can reach it.
  static Future<void> syncShiftsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();

    final deviceId = await _syncDeviceId();
    while (true) {
      final shifts = await DatabaseHelper.instance.getUnsyncedShifts();
      if (shifts.isEmpty) return;
      final response = await _dio.post('$backendUrl/shifts/sync', data: {
        'shifts': shifts
            .map((Map<String, dynamic> shift) => <String, dynamic>{
                  'localId': shift['id'],
                  'deviceId': deviceId,
                  'createdAt': shift['start_time'],
                  'staffName': shift['staff_name'],
                  'startTime': shift['start_time'],
                  'endTime': shift['end_time'],
                  'startFloat': shift['start_float'] ?? 0,
                  'endFloat': shift['end_float'] ?? 0,
                  'expectedCash': shift['expected_cash'] ?? 0,
                  'countedCash': shift['counted_cash'] ?? 0,
                  'status': shift['status'] ?? 'open',
                })
            .toList(),
      });
      final synced = response.data['synced'] as List?;
      if (synced == null) return;
      final confirmed = <int>[
        for (final item in synced)
          if (item is Map && item['localId'] is int) item['localId'] as int,
      ];
      await DatabaseHelper.instance.markShiftsSynced(confirmed);
      if (confirmed.isEmpty || shifts.length < 200) return;
    }
  }

  /// Pushes the till's shot cups to the server.
  ///
  /// A shot cup is set up ONCE, on one phone, and it is the whole shop's
  /// shelf after that: a cup the owner set up in the office has to be the cup
  /// the counter sells from.
  @visibleForTesting
  static List<ShotCup> shotCupsReadyForSync(
    List<ShotCup> cups,
    Map<int, String> remoteProductIds,
  ) =>
      cups
          .where((cup) =>
              cup.id != null &&
              remoteProductIds[cup.productId]?.isNotEmpty == true)
          .toList(growable: false);

  static Future<void> syncShotCupsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();

    final deviceId = await _syncDeviceId();

    // A cup belongs to a DRINK, and the server names drinks by an opaque
    // product id. See `_productRemoteIds`.
    final Map<int, String> remotes = await _productRemoteIds();

    while (true) {
      final cups = await DatabaseHelper.instance.getUnsyncedShotCups();
      if (cups.isEmpty) return;
      // Catalogue sync can fail independently (offline, or a temporary
      // conflict). Never send a serving with a null product reference: the
      // operational endpoint intentionally accepts opaque payloads, so such a
      // row would be stored successfully but could never be resolved on a
      // second device. Leave it pending until its product has a remote id.
      final ready = shotCupsReadyForSync(cups, remotes);
      if (ready.isEmpty) return;
      final response = await _dio.post('$backendUrl/shot-cups/sync', data: {
        'shotCups': ready
            .map((ShotCup cup) => <String, dynamic>{
                  'localId': cup.id,
                  'deviceId': deviceId,
                  'createdAt': cup.updatedAt,
                  'productId': remotes[cup.productId],
                  'productName': cup.productName,
                  'label': cup.label,
                  'unit': cup.unit,
                  // Zero means the size is not known, and that is a legal
                  // answer: a cup with a size earns its cost exactly, and a cup
                  // without one is counted at its full price.
                  'capacity': cup.capacity,
                  'price': cup.price.minorUnits,
                  'active': cup.active,
                })
            .toList(),
      });
      final synced = response.data['synced'] as List?;
      if (synced == null) return;
      final confirmed = <int>[
        for (final item in synced)
          if (item is Map && item['localId'] is int) item['localId'] as int,
      ];
      await DatabaseHelper.instance.markShotCupsSynced(confirmed);
      if (confirmed.isEmpty || ready.length < 500) return;
    }
  }

  /// Pulls serving configurations created on another till. The backend keeps
  /// these as operational records, so the remote product UUID is resolved to
  /// this phone's local product id before the row is merged.
  static Future<void> pullShotCupsFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final products =
        await DatabaseHelper.instance.getProducts(activeOnly: false);
    final byRemoteId = <String, int>{
      for (final product in products)
        if (product.id != null && product.remoteId != null)
          product.remoteId!: product.id!,
    };
    final prefs = await _prefsInstance;
    final workspaceKey = await WorkspaceService.activeWorkspaceKey();
    final cursorScope =
        workspaceKey.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
    final cursorKey = 'remote_operational_cursor_${cursorScope}_shot-cups';
    var cursor = prefs.getString(cursorKey);

    // A serving catalogue is small in most shops, but it is still an
    // operational stream and must not lose rows after a long offline period.
    // Keep the same bounded page drain and non-advancing-cursor guard used by
    // the other operational streams.
    for (var page = 0; page < 100; page++) {
      final response = await _dio.get(
        '$backendUrl/shot-cups/sync',
        queryParameters:
            cursor == null ? null : <String, dynamic>{'since': cursor},
      );
      final data = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : const <String, dynamic>{};
      final rows = data['shotCups'];
      if (rows is! List) break;
      for (final raw in rows.whereType<Map>()) {
        final remoteProductId = raw['productId'];
        final localProductId = byRemoteId[remoteProductId];
        if (remoteProductId is! String || localProductId == null) continue;
        await DatabaseHelper.instance.mergeRemoteShotCup(
          productId: localProductId,
          productName: raw['productName'] as String? ?? '',
          capacity: (raw['capacity'] as num?)?.toDouble() ?? 0,
          unit: (raw['unit'] as String?) ?? 'ml',
          priceMinor: (raw['price'] as num?)?.toInt() ?? 0,
          label: raw['label'] as String? ?? 'Small cup',
          active: raw['active'] != false,
        );
      }
      final responseCursor = data['nextCursor'];
      final nextCursor = responseCursor is String && responseCursor.isNotEmpty
          ? responseCursor
          : cursor;
      if (nextCursor == null || nextCursor.isEmpty || nextCursor == cursor) {
        break;
      }
      await prefs.setString(cursorKey, nextCursor);
      cursor = nextCursor;
      if (rows.length < 500) break;
    }
  }

  /// Pulls the operational rows created by other tills into a tenant-scoped
  /// local mirror. They are not inserted into the local financial tables:
  /// integer shift/category/product ids are device-local and guessing a join
  /// would corrupt offline books. The original payload is preserved and can be
  /// used by the owner/sync centre, while the local ledger remains append-only.
  static Future<void> pullOperationalRecordsFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final prefs = await _prefsInstance;
    final workspaceKey = await WorkspaceService.activeWorkspaceKey();
    final cursorScope =
        workspaceKey.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '_');
    const sources = <({String path, String key, String kind})>[
      (path: 'shifts', key: 'shifts', kind: 'shifts'),
      (path: 'returns', key: 'returns', kind: 'returns'),
      (path: 'purchases', key: 'purchases', kind: 'purchases'),
      (path: 'expenses', key: 'expenses', kind: 'expenses'),
      (path: 'till-movements', key: 'tillMovements', kind: 'till-movements'),
      (path: 'stock-movements', key: 'stockMovements', kind: 'stock-movements'),
      (path: 'drawer-events', key: 'drawerEvents', kind: 'drawer-events'),
      (path: 'reorder', key: 'reorder', kind: 'reorder'),
    ];
    for (final source in sources) {
      try {
        final cursorKey =
            'remote_operational_cursor_${cursorScope}_${source.kind}';
        String? cursor = prefs.getString(cursorKey);
        // The backend returns 500 rows at a time. Drain a bounded number of
        // advancing pages now so a till that was offline for months does not
        // wait for a separate six-hour cycle per page. The bound protects a
        // damaged cursor or an unexpectedly large tenant from monopolising
        // the sync session.
        for (var page = 0; page < 100; page++) {
          final response = await _dio.get(
            '$backendUrl/${source.path}/sync',
            queryParameters:
                cursor == null ? null : <String, dynamic>{'since': cursor},
          );
          final rawRows =
              response.data is Map ? response.data[source.key] : null;
          if (rawRows is! List) break;
          String? newest;
          for (final raw in rawRows.whereType<Map>()) {
            final row = Map<String, dynamic>.from(raw);
            final remoteId = row.remove('remoteId');
            final createdAt = row.remove('remoteCreatedAt');
            final updatedAt = row.remove('remoteUpdatedAt');
            if (remoteId is! String || remoteId.isEmpty) continue;
            if (source.kind == 'reorder') {
              await DatabaseHelper.instance
                  .mergeRemoteReorderRecord(<String, dynamic>{
                ...row,
                'remoteId': remoteId,
              });
            }
            await DatabaseHelper.instance.mergeRemoteOperationalRecord(
              remoteId: remoteId,
              kind: source.kind,
              payload: row,
              deviceId: row['deviceId'] as String?,
              localId: (row['localId'] as num?)?.toInt(),
              createdAt: createdAt as String?,
              updatedAt: updatedAt as String?,
            );
            if (updatedAt is String &&
                (newest == null || updatedAt.compareTo(newest) > 0)) {
              newest = updatedAt;
            }
          }

          final responseCursor =
              response.data is Map ? response.data['nextCursor'] : null;
          final nextCursor =
              responseCursor is String && responseCursor.isNotEmpty
                  ? responseCursor
                  : newest;
          if (nextCursor == null || nextCursor.isEmpty) break;
          // Compatibility with older servers that return rows but no cursor.
          // A cursor that does not advance is a hard stop, otherwise a broken
          // server could make this loop replay the same page forever.
          if (nextCursor == cursor) break;
          await prefs.setString(cursorKey, nextCursor);
          cursor = nextCursor;
          if (rawRows.length < 500) break;
        }
      } on DioException catch (error) {
        // One operational stream being unavailable must not block catalogue,
        // sales, or the remaining streams on the next cycle.
        debugPrint('Operational pull failed for ${source.kind}: $error');
      }
    }
  }

  /// Pushes the till's returns to the server.
  ///
  /// A return is the one thing in a till that gives money back, so the server
  /// has to hear about it: a credit note the tax authority never saw is a
  /// credit note that does not exist, and a return the owner cannot see on
  /// another device is a return the books disagree about.
  ///
  /// The push is keyed on the till's own id for the return, so a phone that
  /// was offline pushes the same return again without refunding it twice.
  static Future<void> syncReturnsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();

    final deviceId = await _syncDeviceId();
    final productRemoteIds = await _productRemoteIds();

    // ONE AT A TIME.
    //
    // The server takes a return on its own, and a shop's returns are rare —
    // a handful in a week, on a bad day. One request each keeps the contract
    // simple, and it means one refused return does not hold up the rest: each
    // is sent on its own, and only the ones the server confirmed are marked.
    while (true) {
      final returns = await DatabaseHelper.instance.getUnsyncedReturns();
      if (returns.isEmpty) return;
      final confirmed = <int>[];
      for (final SaleReturn entry in returns) {
        if (!productReferencesReadyForSync(
          entry.items.map((item) => item.productId),
          productRemoteIds,
        )) {
          // The operational endpoint stores historical payloads verbatim. A
          // null product reference would therefore be accepted but could not
          // be reconciled on another till. Leave the return pending until the
          // catalogue write has established every referenced product.
          continue;
        }
        try {
          final poolReversals = entry.id == null
              ? const <Map<String, dynamic>>[]
              : await DatabaseHelper.instance
                  .getCostPoolAllocationReversalsForReturn(entry.id!);
          final response = await _dio.post('$backendUrl/returns', data: {
            'localId': entry.id,
            'deviceId': deviceId,
            'originalSaleLocalId': entry.saleId,
            'kind': entry.kind,
            'reason': entry.reason,
            'total': entry.total.minorUnits,
            'vatTotal': entry.vatTotal,
            'profit': entry.profit.minorUnits,
            'refundMethod': entry.refundMethod,
            'paymentReference': entry.paymentReference,
            'staffName': entry.staffName,
            'createdAt': entry.createdAt,
            'refundAllocations': entry.refundAllocations
                .map((allocation) => <String, dynamic>{
                      'salePaymentId': allocation.salePaymentId,
                      'method': allocation.method,
                      'amount': allocation.amount.minorUnits,
                      'reference': allocation.reference,
                    })
                .toList(),
            if (poolReversals.isNotEmpty)
              'poolReversals': poolReversals
                  .map((reversal) => <String, dynamic>{
                        'poolUuid': reversal['pool_uuid'],
                        'amountMinor':
                            (reversal['amount_minor'] as num).toInt(),
                        'proceedsMinor':
                            (reversal['proceeds_minor'] as num).toInt(),
                        'recoveryMinor':
                            (reversal['recovery_minor'] as num).toInt(),
                        'profitMinor':
                            (reversal['profit_minor'] as num).toInt(),
                        'quantityMicrounits':
                            (reversal['quantity_microunits'] as num).toInt(),
                      })
                  .toList(),
            'items': entry.items
                .map((SaleReturnItem item) => <String, dynamic>{
                      // Product row ids belong to this phone. The server and
                      // other tills identify the same product by its UUID.
                      'productId': productRemoteIds[item.productId],
                      'productName': item.productName,
                      'qty': item.qty,
                      'unitPrice': item.unitPrice.minorUnits,
                      'unitCost': item.unitCost.minorUnits,
                      'portion': item.portion,
                      'portionMl': item.portionMl,
                    })
                .toList(),
          });
          final returned = response.data['localId'];
          if (returned is int) {
            confirmed.add(returned);
          }
        } on DioException catch (error) {
          // One refused return must not hold up the rest, and the return that
          // failed stays pending so the next push tries it again.
          debugPrint('Return push failed for ${entry.id}: $error');
        }
      }
      await DatabaseHelper.instance.markReturnsSynced(confirmed);
      if (confirmed.isEmpty || returns.length < 200) return;
    }
  }

  /// Pushes the till's deliveries to the server.
  ///
  /// A delivery is the shop's record of what it paid for its stock, and the
  /// cost on those goods is what every later sale's profit is measured
  /// against. A delivery the server has not seen is a delivery the other
  /// devices do not know about.
  ///
  /// The push is keyed on the till's own id for the delivery, so a phone that
  /// was offline pushes the same delivery again without doubling the stock.
  static Future<void> syncReceiptsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();

    final deviceId = await _syncDeviceId();
    final productRemoteIds = await _productRemoteIds();

    while (true) {
      final receipts = await DatabaseHelper.instance.getUnsyncedReceipts();
      if (receipts.isEmpty) break;
      final confirmed = <int>[];
      for (final StockReceipt receipt in receipts) {
        if (!productReferencesReadyForSync(
          receipt.items.map((item) => item.productId),
          productRemoteIds,
        )) {
          continue;
        }
        try {
          final response = await _dio.post('$backendUrl/purchases', data: {
            'localId': receipt.id,
            'deviceId': deviceId,
            'supplierUuid': receipt.supplierUuid,
            'supplierName': receipt.supplierName ?? '',
            'invoiceNumber': receipt.supplierRef,
            'supplierPin': receipt.supplierPin,
            'etimsInvoiceRef': receipt.etimsInvoiceRef,
            'inputVatMinor': receipt.inputVat?.minorUnits,
            'taxEvidenceStatus': receipt.taxEvidenceStatus,
            'total': receipt.totalCost.minorUnits,
            'paidFrom': receipt.paidFrom,
            'supplierDueDate': receipt.supplierDueDate,
            'payableUuid': receipt.supplierPayableUuid,
            'staffName': receipt.staffName,
            'createdAt': receipt.receivedAt,
            'purchaseOrderUuid': receipt.purchaseOrderUuid,
            'items': receipt.items
                .map((StockReceiptItem item) => <String, dynamic>{
                      // A receipt may be replayed by another till, so never
                      // send the originating device's integer row id.
                      'productId': productRemoteIds[item.productId],
                      'productName': item.productName,
                      'qty': item.qty,
                      'unitCost': item.unitCost.minorUnits,
                      'variantId': item.variantId,
                      'expiryDate': item.expiryDate?.toIso8601String(),
                      'batchCode': item.batchCode,
                      'purchaseOrderLineUuid': item.purchaseOrderLineUuid,
                    })
                .toList(),
          });
          final returned = response.data['localId'];
          if (returned is int) {
            confirmed.add(returned);
          }
        } on DioException catch (error) {
          // One refused delivery must not hold up the rest, and the one that
          // failed stays pending so the next push tries it again.
          debugPrint('Delivery push failed for ${receipt.id}: $error');
        }
      }
      await DatabaseHelper.instance.markReceiptsSynced(confirmed);
      if (confirmed.isEmpty || receipts.length < 100) break;
    }

    while (true) {
      final payments =
          await DatabaseHelper.instance.getUnsyncedSupplierPayments();
      if (payments.isEmpty) break;
      try {
        final response =
            await _dio.post('$backendUrl/supplier-payments', data: {
          'supplierPayments': payments
              .map((payment) => <String, dynamic>{
                    'localId': payment['local_id'],
                    'deviceId': deviceId,
                    'supplierUuid': payment['supplier_uuid'],
                    'payableUuid': payment['payable_uuid'],
                    'amountMinor': payment['amount_minor'],
                    'paymentMethod': payment['payment_method'],
                    'reference': payment['reference'],
                    'staffName': payment['staff_name'],
                    'createdAt': payment['created_at'],
                  })
              .toList(),
        });
        final synced = (response.data['synced'] as List? ?? const <dynamic>[])
            .whereType<Map>()
            .map((row) => row['localId'])
            .whereType<int>()
            .toList();
        await DatabaseHelper.instance.markSupplierPaymentsSynced(synced);
        if (synced.isEmpty || payments.length < 100) break;
      } on DioException catch (error) {
        debugPrint('Supplier payment sync failed: $error');
        break;
      }
    }

    await _syncSupplierPayablesFromBackend();
  }

  static Future<void> _syncSupplierPayablesFromBackend() async {
    var offset = 0;
    while (true) {
      final response = await _dio.get(
        '$backendUrl/supplier-payments',
        queryParameters: <String, Object?>{'limit': 200, 'offset': offset},
      );
      final data = response.data;
      if (data is! Map || data['supplierPayables'] is! List) {
        throw const FormatException('Invalid supplier payable sync response');
      }
      final rows = (data['supplierPayables'] as List).map((row) {
        if (row is! Map) {
          throw const FormatException('Invalid supplier payable row');
        }
        return Map<String, dynamic>.from(row);
      }).toList(growable: false);
      await DatabaseHelper.instance.mergeRemoteSupplierPayables(
        rows,
        localDeviceId: await _syncDeviceId(),
      );

      final nextOffset = data['nextOffset'];
      if (nextOffset == null) return;
      if (nextOffset is! int || nextOffset <= offset) {
        throw const FormatException('Invalid supplier payable pagination');
      }
      offset = nextOffset;
    }
  }

  /// Pushes supplier terms, product links and purchase-order drafts. This is
  /// deliberately a separate operational stream: syncing a draft never
  /// places an order or enables automatic purchasing.
  static Future<void> syncReorderingToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final deviceId = await _syncDeviceId();
    final productRemoteIds = await _productRemoteIds();
    while (true) {
      final records = await DatabaseHelper.instance.getUnsyncedReorderRecords();
      if (records.isEmpty) return;
      final confirmed = <Map<String, dynamic>>[];
      for (final record in records) {
        if (!reorderRecordReadyForSync(record, productRemoteIds)) {
          // Reorder is an operational stream with permissive storage. Do not
          // acknowledge a supplier link/order whose product references cannot
          // yet be reconciled on another till.
          continue;
        }
        try {
          final payload = Map<String, dynamic>.from(record['payload'] as Map);
          payload['supplier_name'] ??= payload['name'];
          if (record['kind'] == 'product_supplier') {
            payload['product_remote_id'] =
                productRemoteIds[(payload['product_id'] as num?)?.toInt()];
          }
          if (record['kind'] == 'purchase_order' && payload['lines'] is List) {
            payload['supplier_name'] ??= payload['supplier_id']?.toString();
            payload['lines'] = (payload['lines'] as List)
                .whereType<Map>()
                .map((line) => <String, dynamic>{
                      ...Map<String, dynamic>.from(line),
                      'product_remote_id': productRemoteIds[
                          (line['product_id'] as num?)?.toInt()],
                    })
                .toList();
          }
          final response = await _dio.post('$backendUrl/reorder', data: {
            'localId': record['localId'],
            'deviceId': deviceId,
            'createdAt': record['createdAt'],
            'entityKind': record['kind'],
            'payload': payload,
          });
          if (response.data is Map && response.data['localId'] is int) {
            confirmed.add(record);
          }
        } on DioException catch (error) {
          debugPrint('Reorder sync failed for ${record['kind']}: $error');
        }
      }
      await DatabaseHelper.instance.markReorderRecordsSynced(confirmed);
      if (confirmed.isEmpty || records.length < 100) return;
    }
  }

  /// Pushes the append-only stock ledger. Product snapshots are still useful
  /// for catalogue pulls, but they are not a safe multi-device inventory
  /// source: two offline tills can each upload a different cached balance.
  /// Movement rows preserve both changes so the server can reconcile them.
  static Future<void> syncStockMovementsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final deviceId = await _syncDeviceId();
    final remotes = await _productRemoteIds();
    while (true) {
      final movements =
          await DatabaseHelper.instance.getUnsyncedStockMovements();
      if (movements.isEmpty) return;
      // A movement without a remote product id cannot affect the server's
      // inventory. Keep it queued until catalogue sync creates the product.
      final uploadable = movements
          .where((movement) => remotes[movement.productId] != null)
          .toList();
      if (uploadable.isEmpty) return;

      final response =
          await _dio.post('$backendUrl/stock-movements/sync', data: {
        'stockMovements': uploadable
            .map((movement) => <String, dynamic>{
                  'localId': movement.id,
                  'deviceId': deviceId,
                  'uuid': movement.uuid,
                  'productId': remotes[movement.productId],
                  'variantId': movement.variantId,
                  'movementType': movement.type.wire,
                  'qtyDelta': movement.qtyDelta,
                  'unitCostMinor': movement.unitCostMinor,
                  'referenceType': movement.referenceType,
                  'referenceId': movement.referenceId,
                  'batchId': movement.batchId,
                  'staffId': movement.staffId,
                  'staffName': movement.staffName,
                  'note': movement.note,
                  'balanceAfter': movement.balanceAfter,
                  'createdAt': movement.createdAt.toIso8601String(),
                })
            .toList(),
      });
      final synced = response.data['synced'] as List?;
      if (synced == null) return;
      final confirmed = [
        for (final item in synced)
          if (item is Map && item['localId'] is int) item['localId'] as int,
      ];
      await DatabaseHelper.instance.markStockMovementsSynced(confirmed);
      if (confirmed.isEmpty || movements.length < 500) return;
    }
  }

  /// Mirrors offline cash-control rows for online reports and the owner's
  /// other devices. The backend stores the original payload under an
  /// idempotent tenant/kind/local-id key, so retries cannot duplicate a payout
  /// or cash drop.
  static Future<void> syncExpensesAndTillMovementsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();

    final db = DatabaseHelper.instance;
    final deviceId = await _syncDeviceId();
    while (true) {
      final expenses = await db.getUnsyncedExpenses();
      if (expenses.isEmpty) break;
      final response = await _dio.post('$backendUrl/expenses/sync', data: {
        'expenses': expenses
            .map((row) => <String, dynamic>{
                  'localId': row['id'],
                  'deviceId': deviceId,
                  'uuid': row['uuid'],
                  'shiftId': row['shift_id'],
                  'categoryId': row['category_id'],
                  'amountMinor': row['amount_minor'],
                  'paidFrom': row['paid_from'],
                  'note': row['note'],
                  'staffId': row['staff_id'],
                  'staffName': row['staff_name'],
                  'status': row['status'],
                  'createdAt': row['created_at'],
                })
            .toList(),
      });
      final synced = response.data['synced'] as List?;
      final confirmed = [
        for (final item in synced ?? const [])
          if (item is Map && item['localId'] is int) item['localId'] as int,
      ];
      await db.markExpensesSynced(confirmed);
      if (confirmed.isEmpty || expenses.length < 200) break;
    }

    while (true) {
      final movements = await db.getUnsyncedTillMovements();
      if (movements.isEmpty) return;
      final response =
          await _dio.post('$backendUrl/till-movements/sync', data: {
        'tillMovements': movements
            .map((row) => <String, dynamic>{
                  'localId': row['id'],
                  'deviceId': deviceId,
                  'uuid': row['uuid'],
                  'shiftId': row['shift_id'],
                  'movementType': row['movement_type'],
                  'amountMinor': row['amount_minor'],
                  'note': row['note'],
                  'staffId': row['staff_id'],
                  'staffName': row['staff_name'],
                  'status': row['status'],
                  'createdAt': row['created_at'],
                })
            .toList(),
      });
      final synced = response.data['synced'] as List?;
      final confirmed = [
        for (final item in synced ?? const [])
          if (item is Map && item['localId'] is int) item['localId'] as int,
      ];
      await db.markTillMovementsSynced(confirmed);
      if (confirmed.isEmpty || movements.length < 200) return;
    }
  }

  static Future<void> syncDrawerEventsToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final deviceId = await _syncDeviceId();
    while (true) {
      final events = await DatabaseHelper.instance.getUnsyncedDrawerEvents();
      if (events.isEmpty) return;
      final response = await _dio.post('$backendUrl/drawer-events', data: {
        'drawerEvents': events
            .map((row) => <String, dynamic>{
                  'localId': row['id'],
                  'deviceId': deviceId,
                  'uuid': row['uuid'],
                  'shiftId': row['shift_id'],
                  'eventType': row['event_type'],
                  'reason': row['reason'],
                  'staffId': row['staff_id'],
                  'staffName': row['staff_name'],
                  'createdAt': row['created_at'],
                  'status': row['status'],
                })
            .toList(),
      });
      final synced = response.data['synced'] as List?;
      final confirmed = [
        for (final item in synced ?? const [])
          if (item is Map && item['localId'] is int) item['localId'] as int,
      ];
      await DatabaseHelper.instance.markDrawerEventsSynced(confirmed);
      if (confirmed.isEmpty || events.length < 500) return;
    }
  }

  static Future<void> syncStaffToBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    // Same scope rule as the product sync: a tombstoned cashier whose
    // `remote_id` was minted under another tenant must not be replayed.
    await _assertRowsInScope();
    final tombstones =
        await DatabaseHelper.instance.getStaffDeletionTombstones();
    for (final tombstone in tombstones) {
      final remoteId = tombstone['remote_id'];
      final localId = tombstone['staff_id'];
      if (remoteId is String && localId is int) {
        try {
          await _dio.delete('$backendUrl/tenant/staff/$remoteId',
              data: {'reason': 'Cashier deletion requested on till'});
        } on DioException catch (error) {
          if (error.response?.statusCode != 404) {
            // ignore: avoid_print
            print('Staff tombstone deletion failed for $remoteId: $error');
            continue;
          }
        }
        await DatabaseHelper.instance.clearStaffDeletionTombstone(localId);
      } else if (localId is int) {
        await DatabaseHelper.instance.clearStaffDeletionTombstone(localId);
      }
    }
    final deletedIds =
        tombstones.map((row) => row['staff_id']).whereType<int>().toSet();
    final staff = (await DatabaseHelper.instance.getStaff(activeOnly: false))
        .where((s) => s.id == null || !deletedIds.contains(s.id))
        .toList();
    final response = await _dio.post('$backendUrl/tenant/staff/sync', data: {
      'staff': staff
          .map((s) => {
                'localId': s.id,
                'remoteId': s.remoteId,
                'name': s.name,
                'username': s.username,
                'role': s.role,
                'active': s.active,
                'pinHash': s.pinHash.startsWith('pbkdf2\$') ? s.pinHash : null,
              })
          .toList(),
    });
    final synced = response.data['synced'] as List?;
    if (synced == null) return;
    for (final item in synced) {
      final localId = item['localId'];
      final remoteId = item['remoteId'];
      if (localId is int && remoteId is String) {
        await DatabaseHelper.instance.setStaffRemoteId(localId, remoteId);
      }
    }
  }

  /// Pulls staff names, roles and deactivations from another device. The
  /// merge only touches profiles already provisioned locally; PINs remain
  /// device-local and are never downloaded.
  static Future<void> pullStaffFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null) return;
    await _assertRowsInScope();
    final response = await _dio.get('$backendUrl/tenant/staff');
    final rows = response.data is Map ? response.data['staff'] : null;
    for (final raw
        in (rows is List ? rows : const <dynamic>[]).whereType<Map>()) {
      final remoteId = raw['id'];
      if (remoteId is! String || remoteId.isEmpty) continue;
      await DatabaseHelper.instance.mergeRemoteStaff(
        remoteId: remoteId,
        name: raw['name'] as String? ?? 'Staff',
        username: raw['username'] as String?,
        role: raw['role'] as String? ?? 'cashier',
        active: raw['active'] == true,
      );
    }
  }

  /// Uploads an opaque, device-bound encrypted copy of the complete workspace.
  /// The server stores ciphertext only; a passphrase portable export remains
  /// the path for restoring onto a different phone.
  static Future<void> syncFullBackupToBackend() async {
    await ensureInitialized();
    if (await tenantId == null || !await isIdentityVerified) return;
    final snapshot = await DatabaseHelper.instance.exportFullSnapshot();
    final workspaceKey = snapshot['workspaceKey'];
    if (workspaceKey is! String || workspaceKey.isEmpty) return;
    final clearBytes = utf8.encode(jsonEncode(snapshot));
    final payload = await EncryptedBackupService.encryptBytes(
      clearBytes,
    );
    try {
      await _dio.post('$backendUrl/backups/full', data: {
        'workspaceKey': workspaceKey,
        'kind': 'device_bound',
        'payload': payload,
        'snapshotHash': sha256.convert(clearBytes).toString(),
      });
      await DatabaseHelper.instance.recordBackupLog(
        uuid: generateUuid(),
        kind: 'cloud_full_device_bound',
        clearBytes: clearBytes.length,
        manifestJson: jsonEncode(snapshot['manifest']),
        status: 'uploaded',
      );
    } catch (_) {
      // The local encrypted snapshot remains the offline source of truth. A
      // failed attempt is still visible to the owner and is retried by the
      // next verified automatic cycle; never turn a network failure into a
      // checkout failure or discard the snapshot.
      try {
        await DatabaseHelper.instance.recordBackupLog(
          uuid: generateUuid(),
          kind: 'cloud_full_device_bound',
          clearBytes: clearBytes.length,
          manifestJson: jsonEncode(snapshot['manifest']),
          status: 'upload_failed',
        );
      } catch (_) {
        // Observability must not replace the original network error.
      }
      rethrow;
    }
  }

  /// Uploads a passphrase-protected full snapshot that can be restored on a
  /// different phone. Automatic sync deliberately remains device-bound so it
  /// never stores a reusable backup secret without an owner choosing one.
  static Future<void> syncPortableFullBackupToBackend(String passphrase) async {
    await ensureInitialized();
    if (await tenantId == null || !await isIdentityVerified) return;
    final snapshot = await DatabaseHelper.instance.exportFullSnapshot();
    final workspaceKey = snapshot['workspaceKey'];
    if (workspaceKey is! String || workspaceKey.isEmpty) return;
    final clearBytes = utf8.encode(jsonEncode(snapshot));
    final payload = await EncryptedBackupService.buildPortablePayload(
      clearBytes: clearBytes,
      passphrase: passphrase,
    );
    try {
      await _dio.post('$backendUrl/backups/full', data: {
        'workspaceKey': workspaceKey,
        'kind': 'portable',
        'payload': payload,
        'snapshotHash': sha256.convert(clearBytes).toString(),
      });
      await DatabaseHelper.instance.recordBackupLog(
        uuid: generateUuid(),
        kind: 'cloud_full_portable',
        clearBytes: clearBytes.length,
        manifestJson: jsonEncode(snapshot['manifest']),
        status: 'uploaded',
      );
    } catch (_) {
      try {
        await DatabaseHelper.instance.recordBackupLog(
          uuid: generateUuid(),
          kind: 'cloud_full_portable',
          clearBytes: clearBytes.length,
          manifestJson: jsonEncode(snapshot['manifest']),
          status: 'upload_failed',
        );
      } catch (_) {
        // Preserve the upload error if the local log is unavailable too.
      }
      rethrow;
    }
  }

  /// Restores the latest ciphertext snapshot for this workspace on this same
  /// device. A portable passphrase backup is still required for a new phone.
  static Future<bool> restoreFullBackupFromBackend() async {
    await ensureInitialized();
    if (await tenantId == null || !await isIdentityVerified) return false;
    final workspaceKey = await WorkspaceService.activeWorkspaceKey();
    final response = await _dio.get('$backendUrl/backups/full',
        queryParameters: {
          'workspaceKey': workspaceKey,
          'kind': 'device_bound'
        });
    final data = response.data;
    if (data is! Map ||
        data['payload'] is! String ||
        data['workspaceKey'] != workspaceKey ||
        data['kind'] != 'device_bound') {
      return false;
    }
    final clear = await EncryptedBackupService.decryptBytes(
        utf8.encode(data['payload'] as String));
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map) throw const FormatException('Invalid cloud backup');
    await DatabaseHelper.instance
        .restoreFullSnapshot(Map<String, Object?>.from(decoded));
    return true;
  }

  /// Restores an owner-created portable cloud copy on any device. The
  /// passphrase is never sent to the backend.
  static Future<bool> restorePortableFullBackupFromBackend(
      String passphrase) async {
    await ensureInitialized();
    if (await tenantId == null || !await isIdentityVerified) return false;
    final workspaceKey = await WorkspaceService.activeWorkspaceKey();
    final response = await _dio.get('$backendUrl/backups/full',
        queryParameters: {'workspaceKey': workspaceKey, 'kind': 'portable'});
    final data = response.data;
    if (data is! Map ||
        data['payload'] is! String ||
        data['workspaceKey'] != workspaceKey ||
        data['kind'] != 'portable') {
      return false;
    }
    final clear = await EncryptedBackupService.decryptPortableBytes(
      encodedBytes: utf8.encode(data['payload'] as String),
      passphrase: passphrase,
    );
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map) throw const FormatException('Invalid cloud backup');
    await DatabaseHelper.instance.restoreFullSnapshot(
      Map<String, Object?>.from(decoded),
      allowWorkspaceMismatch: true,
    );
    return true;
  }

  /// Initiate M-Pesa STK push payment
  static Future<String> initiatePayment({
    required List<Map<String, dynamic>> items,
    required String phoneNumber,
    required String staffName,
    String? customerName,
    String? staffProfileId,
    String? operationId,
  }) async {
    await ensureInitialized();

    final result = await _dio.post('$backendUrl/payments/initiate', data: {
      'items': items,
      'phone_number': phoneNumber,
      'staff_name': staffName,
      if (staffProfileId != null) 'staff_profile_id': staffProfileId,
      if (customerName != null) 'customer_name': customerName,
      if (operationId != null) 'operation_id': operationId,
    });

    final reference = result.data['reference'];
    if (reference == null) {
      throw StateError('No payment reference returned');
    }

    return reference as String;
  }

  /// Starts a Safaricom Dynamic QR payment. The returned image is only a
  /// payment request; callers must still await the authenticated backend
  /// status before recording the sale.
  static Future<QrPaymentSession> initiateQrPayment({
    required List<Map<String, dynamic>> items,
    required String staffName,
    String? customerName,
    String? staffProfileId,
    String? operationId,
  }) async {
    await ensureInitialized();
    final response = await _dio.post('$backendUrl/payments/qr', data: {
      'items': items,
      'staff_name': staffName,
      if (staffProfileId != null) 'staff_profile_id': staffProfileId,
      if (customerName != null) 'customer_name': customerName,
      if (operationId != null) 'operation_id': operationId,
    });
    final data = response.data;
    if (data is! Map ||
        data['reference'] is! String ||
        data['qr_code'] is! String) {
      throw StateError('No Dynamic QR payment was returned');
    }
    return QrPaymentSession(
      reference: data['reference'] as String,
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      qrCode: data['qr_code'] as String,
    );
  }

  /// Poll payment status until resolved or timeout
  static Future<PaymentOutcome> pollPaymentStatus(
    String reference, {
    Duration timeout = const Duration(seconds: 90),
  }) async {
    await ensureInitialized();
    final deadline = DateTime.now().add(timeout);

    while (DateTime.now().isBefore(deadline)) {
      try {
        final result = await _dio.get(
          '$backendUrl/payments/status',
          queryParameters: {'reference': reference},
        );

        final data = result.data;
        if (data is! Map) return PaymentOutcome.statusUnavailable;
        final outcome = paymentOutcomeFromProviderStatus(data['status']);
        if (outcome != null) return outcome;

        await Future.delayed(const Duration(seconds: 3));
      } on DioException catch (error) {
        final statusCode = error.response?.statusCode;
        final authOutcome = paymentOutcomeFromHttpStatus(statusCode);
        if (authOutcome != null) return authOutcome;
        final retryableStatus =
            statusCode == 429 || (statusCode != null && statusCode >= 500);
        final retryableNetworkFailure = statusCode == null &&
            const {
              DioExceptionType.connectionTimeout,
              DioExceptionType.sendTimeout,
              DioExceptionType.receiveTimeout,
              DioExceptionType.connectionError,
            }.contains(error.type);
        if (!retryableStatus && !retryableNetworkFailure) {
          return PaymentOutcome.statusUnavailable;
        }
        await Future.delayed(const Duration(seconds: 3));
      }
    }

    return PaymentOutcome.timedOut;
  }

  static Future<List<IncomingPayment>> fetchIncomingMpesa({
    String? since,
    String status = 'unclaimed',
  }) async {
    final page = await _fetchIncomingMpesaPage(since: since, status: status);
    return page.payments.reversed.toList(growable: false);
  }

  static Future<({List<IncomingPayment> payments, String? cursor})>
      _fetchIncomingMpesaPage({
    String? since,
    required String status,
  }) async {
    await ensureInitialized();
    final response = await _dio.get<Map<String, dynamic>>(
      '$backendUrl/mpesa/incoming',
      queryParameters: <String, dynamic>{
        'status': status,
        if (since != null && since.isNotEmpty) 'since': since,
      },
    );
    final rows = response.data?['payments'] as List? ?? const [];
    final payments = rows.whereType<Map>().map((raw) {
      final row = Map<String, dynamic>.from(raw);
      return IncomingPayment(
        remoteId: row['remoteId'] as String,
        transactionId: row['transId'] as String,
        amount: Money.fromMajor(num.parse(row['amount'].toString())),
        payerMasked: row['payerLabel'] as String? ?? '',
        receivedAt: DateTime.tryParse(row['receivedAt'].toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0),
        status: row['status'] as String? ?? status,
        claimedAt: DateTime.tryParse(row['claimedAt']?.toString() ?? ''),
        claimedBy: row['claimedByDevice'] as String?,
      );
    }).toList();
    final rawCursor = response.data?['cursor'];
    return (
      payments: payments,
      cursor: rawCursor is String && rawCursor.isNotEmpty ? rawCursor : null,
    );
  }

  /// Caches incoming till payments for offline matching and for the manager's
  /// reconciliation screen. Pull all three states so a claim made on another
  /// till is reflected locally instead of leaving a stale unclaimed badge.
  static Future<void> pullIncomingMpesaToLocal() async {
    await ensureInitialized();
    if (await tenantId == null || !await isIdentityVerified) return;
    final db = DatabaseHelper.instance;
    for (final status in const ['unclaimed', 'claimed', 'ignored']) {
      String? cursor;
      for (var page = 0; page < 100; page++) {
        final result = await _fetchIncomingMpesaPage(
          since: cursor,
          status: status,
        );
        for (final payment in result.payments) {
          await db.upsertIncomingPayment(payment);
        }
        if (result.payments.isEmpty ||
            result.cursor == null ||
            result.cursor == cursor ||
            result.payments.length < 200) {
          break;
        }
        cursor = result.cursor;
      }
    }
  }

  static Future<void> claimIncomingMpesa({
    required String remoteId,
    required String saleUuid,
  }) async {
    await ensureInitialized();
    await _dio.post('$backendUrl/mpesa/incoming/$remoteId/claim', data: {
      'sale_uuid': saleUuid,
      'device': await _syncDeviceId(),
    });
  }

  /// Retries claims that were committed locally while the till was offline.
  /// A 409 is permanent ownership information, not a transport failure, so it
  /// becomes a visible local dispute instead of retrying forever.
  static Future<void> syncIncomingMpesaClaims() async {
    await ensureInitialized();
    if (!await isIdentityVerified) return;
    final db = DatabaseHelper.instance;
    final claims = await db.getPendingIncomingPaymentClaims();
    for (final claim in claims) {
      final remoteId = claim['remote_id'] as String? ?? '';
      if (remoteId.isEmpty) continue;
      try {
        await claimIncomingMpesa(
          remoteId: remoteId,
          saleUuid: claim['sale_uuid'] as String? ?? '',
        );
        await db.resolveIncomingPaymentClaim(remoteId);
        final cached = await db.getIncomingPayments(status: 'unclaimed');
        final payment = cached.where((item) => item.remoteId == remoteId);
        if (payment.isNotEmpty) {
          final item = payment.first;
          await db.upsertIncomingPayment(IncomingPayment(
            remoteId: item.remoteId,
            transactionId: item.transactionId,
            amount: item.amount,
            payerMasked: item.payerMasked,
            receivedAt: item.receivedAt,
            status: 'claimed',
            claimedAt: DateTime.now(),
            claimedBy: await _syncDeviceId(),
          ));
        }
      } on DioException catch (error) {
        if (error.response?.statusCode == 409) {
          await db.markIncomingPaymentClaimDisputed(
            remoteId,
            'This payment was claimed by another till.',
          );
        }
      }
    }
  }

  static Future<void> ignoreIncomingMpesa({
    required String remoteId,
    required String reason,
  }) async {
    await ensureInitialized();
    await _dio.post('$backendUrl/mpesa/incoming/$remoteId/ignore', data: {
      'reason': reason,
    });
  }
}

class QrPaymentSession {
  const QrPaymentSession({
    required this.reference,
    required this.amount,
    required this.qrCode,
  });

  final String reference;
  final double amount;
  final String qrCode;
}

enum PaymentOutcome {
  success,
  failed,
  timedOut,
  reviewRequired,
  sessionExpired,
  accessDenied,
  statusUnavailable,
}

class MpesaChannelConfiguration {
  const MpesaChannelConfiguration({
    required this.mpesaEnabled,
    required this.channelId,
    required this.channelType,
    required this.shortCode,
    required this.accountNumber,
  });

  final bool mpesaEnabled;
  final int? channelId;
  final String? channelType;
  final String? shortCode;
  final String? accountNumber;
}

/// What the backend returned for an issued tax receipt.
class EtimsIssueResult {
  const EtimsIssueResult({
    required this.kraReceiptNumber,
    this.verificationUrl,
    this.qrPayload,
  });

  /// KRA's own receipt number. This is the number an auditor asks for, and it
  /// is *not* the till's own `receipt_number` — the two are deliberately
  /// independent so a KRA-side gap cannot renumber what the customer was
  /// already handed.
  final String kraReceiptNumber;

  /// The page a customer scans to verify the receipt against KRA.
  final String? verificationUrl;

  /// The exact string encoded in the receipt's QR code.
  ///
  /// Preferred over [verificationUrl] for the QR because KRA's verification
  /// page expects specific parameters; encoding a URL built locally is how a
  /// receipt ends up with a QR that scans to a 404.
  final String? qrPayload;
}

/// The shop's eTIMS posture, for the settings screen.
class EtimsQueueStatus {
  const EtimsQueueStatus({
    required this.configured,
    required this.pending,
    required this.rejected,
    this.deviceStatus,
    this.tin,
  });

  /// Whether the shop has a TIN and a registered device, without which no
  /// receipt can be issued at all.
  final bool configured;

  final int pending;
  final int rejected;
  final String? deviceStatus;
  final String? tin;
}
