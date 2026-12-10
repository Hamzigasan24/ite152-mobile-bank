class KycStatusModel {
  const KycStatusModel({required this.kycStatus, this.updatedAt});

  factory KycStatusModel.fromJson(Map<String, dynamic> json) {
    return KycStatusModel(
      kycStatus: _asString(
        json['kyc_status'],
        fallback: 'UNVERIFIED',
      ).toUpperCase(),
      updatedAt: _asNullableString(json['updated_at']),
    );
  }

  final String kycStatus;
  final String? updatedAt;

  bool get isVerified => kycStatus == 'VERIFIED';

  bool get isPending => kycStatus == 'PENDING';

  bool get isRejected => kycStatus == 'REJECTED';

  bool get canStart => !isVerified && !isPending;
}

class KycSessionModel {
  const KycSessionModel({
    required this.sessionId,
    required this.sessionUrl,
    required this.providerStatus,
    required this.kycStatus,
    this.sessionKind,
    this.expiresAt,
  });

  factory KycSessionModel.fromJson(Map<String, dynamic> json) {
    return KycSessionModel(
      sessionId: _asString(json['session_id']),
      sessionUrl: _asString(json['session_url']),
      providerStatus: _asString(
        json['provider_status'],
        fallback: 'PENDING',
      ).toUpperCase(),
      kycStatus: _asString(
        json['kyc_status'],
        fallback: 'PENDING',
      ).toUpperCase(),
      sessionKind: _asNullableString(json['session_kind']),
      expiresAt: _asNullableString(json['expires_at']),
    );
  }

  final String sessionId;
  final String sessionUrl;
  final String providerStatus;
  final String kycStatus;
  final String? sessionKind;
  final String? expiresAt;

  bool get isVerified => kycStatus == 'VERIFIED';

  bool get isPending => kycStatus == 'PENDING';

  bool get isRejected => kycStatus == 'REJECTED';

  bool get isApproved => providerStatus == 'APPROVED';

  bool get isDeclined =>
      providerStatus == 'DECLINED' || providerStatus == 'REJECTED';
}

String _asString(dynamic value, {String fallback = ''}) {
  if (value == null) {
    return fallback;
  }
  final text = value.toString();
  return text.isEmpty ? fallback : text;
}

String? _asNullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final text = value.toString();
  return text.isEmpty ? null : text;
}
