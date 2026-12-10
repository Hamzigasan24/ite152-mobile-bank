class RecipientLookupModel {
  const RecipientLookupModel({
    required this.accountNumber,
    required this.recipientName,
    required this.accountStatus,
    required this.isSelf,
  });

  factory RecipientLookupModel.fromJson(Map<String, dynamic> json) {
    return RecipientLookupModel(
      accountNumber: _asString(json['account_number']),
      recipientName: _asString(json['recipient_name']),
      accountStatus: _asString(
        json['account_status'],
        fallback: 'UNKNOWN',
      ).toUpperCase(),
      isSelf: _asBool(json['is_self']),
    );
  }

  final String accountNumber;
  final String recipientName;
  final String accountStatus;
  final bool isSelf;

  bool get isActive => accountStatus == 'ACTIVE';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'account_number': accountNumber,
      'recipient_name': recipientName,
      'account_status': accountStatus,
      'is_self': isSelf,
    };
  }
}

class AccountModel {
  const AccountModel({
    required this.id,
    required this.userId,
    required this.accountNumber,
    required this.currency,
    required this.balance,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  factory AccountModel.fromJson(Map<String, dynamic> json) {
    return AccountModel(
      id: _asString(json['id']),
      userId: _asString(json['user_id']),
      accountNumber: _asString(json['account_number']),
      currency: _asString(json['currency'], fallback: 'PHP').toUpperCase(),
      balance: _asString(json['balance'], fallback: '0.00'),
      status: _asString(json['status'], fallback: 'ACTIVE').toUpperCase(),
      createdAt: _asNullableString(json['created_at']),
      updatedAt: _asNullableString(json['updated_at']),
    );
  }

  final String id;
  final String userId;
  final String accountNumber;
  final String currency;
  final String balance;
  final String status;
  final String? createdAt;
  final String? updatedAt;

  bool get isActive => status == 'ACTIVE';

  bool get isPhp => currency == 'PHP';

  double get balanceValue => double.tryParse(balance) ?? 0;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'user_id': userId,
      'account_number': accountNumber,
      'currency': currency,
      'balance': balance,
      'status': status,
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

bool _asBool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1';
  }
  return false;
}


class RecipientSavedModel {
  const RecipientSavedModel({required this.id, required this.recipientAccountNumber, this.nickname, this.recipientName, this.accountStatus, this.createdAt});
  factory RecipientSavedModel.fromJson(Map<String, dynamic> json) => RecipientSavedModel(
    id: json['id']?.toString() ?? '',
    recipientAccountNumber: json['recipient_account_number']?.toString() ?? '',
    nickname: json['nickname']?.toString(),
    recipientName: json['recipient_name']?.toString(),
    accountStatus: json['account_status']?.toString(),
    createdAt: json['created_at']?.toString(),
  );
  final String id;
  final String recipientAccountNumber;
  final String? nickname;
  final String? recipientName;
  final String? accountStatus;
  final String? createdAt;
  String get displayName => (nickname != null && nickname!.trim().isNotEmpty) ? nickname!.trim() : (recipientName ?? recipientAccountNumber);
}
