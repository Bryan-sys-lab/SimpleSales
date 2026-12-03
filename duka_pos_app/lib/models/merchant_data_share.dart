class MerchantDataShareNotice {
  static const version = 'merchant-evidence-share-v1';
  static const text =
      'You choose a specific contracted institution, purpose, data scopes, reporting period, and expiry. '
      'The recipient can read a minimized business evidence pack for this shop only. It may contain '
      'owner-confirmed business classification and period totals from records synced to SimpleSales. '
      'It does not include customer, staff, supplier, receipt, phone, or free-text details and does not '
      'create a credit score or lending or insurance decision. Synced records may be incomplete; source '
      'coverage is shown. You may revoke access before expiry. The institution must use the data only '
      'for the selected purpose.';
  static const scopes = <String>[
    'business_profile',
    'financial_activity',
    'financing_history',
    'liabilities_summary',
    'operational_readiness',
  ];
}

class MerchantDataShareInstitution {
  const MerchantDataShareInstitution({
    required this.id,
    required this.name,
    required this.purposes,
  });

  final String id;
  final String name;
  final List<String> purposes;

  factory MerchantDataShareInstitution.fromJson(Map<String, dynamic> json) {
    final purposes = json['purposes'];
    return MerchantDataShareInstitution(
      id: json['id'] as String,
      name: json['name'] as String,
      purposes: purposes is List
          ? purposes.whereType<String>().toList(growable: false)
          : const [],
    );
  }
}

class MerchantDataShareGrant {
  const MerchantDataShareGrant({
    required this.id,
    required this.institutionName,
    required this.purpose,
    required this.scopes,
    required this.periodStart,
    required this.periodEnd,
    required this.expiresAt,
    required this.status,
    this.evidencePackHash,
    this.verificationToken,
  });

  final String id;
  final String institutionName;
  final String purpose;
  final List<String> scopes;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime expiresAt;
  final String status;
  final String? evidencePackHash;
  final String? verificationToken;

  factory MerchantDataShareGrant.fromJson(Map<String, dynamic> json) {
    final scopes = json['scopes'];
    return MerchantDataShareGrant(
      id: json['id'] as String,
      institutionName: json['institutionName'] as String,
      purpose: json['purpose'] as String,
      scopes: scopes is List
          ? scopes.whereType<String>().toList(growable: false)
          : const [],
      periodStart: DateTime.parse(json['periodStart'] as String),
      periodEnd: DateTime.parse(json['periodEnd'] as String),
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      status: json['status'] as String,
      evidencePackHash: json['evidencePackHash'] as String?,
      verificationToken: json['verificationToken'] as String?,
    );
  }
}
