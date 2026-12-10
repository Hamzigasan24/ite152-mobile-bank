class UserModel {
  const UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    required this.kycStatus,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: _asString(json['id']),
      email: _asString(json['email']),
      fullName: _asString(json['full_name']),
      kycStatus: _asString(
        json['kyc_status'],
        fallback: 'UNVERIFIED',
      ).toUpperCase(),
      isActive: json['is_active'] == true,
      createdAt: _asNullableString(json['created_at']),
      updatedAt: _asNullableString(json['updated_at']),
    );
  }

  final String id;
  final String email;
  final String fullName;
  final String kycStatus;
  final bool isActive;
  final String? createdAt;
  final String? updatedAt;

  bool get isVerified => kycStatus == 'VERIFIED';

  bool get isPendingKyc => kycStatus == 'PENDING';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'full_name': fullName,
      'kyc_status': kycStatus,
      'is_active': isActive,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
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
