class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.reference,
    required this.accountId,
    required this.transactionType,
    required this.status,
    required this.amount,
    required this.amountValue,
    this.balanceAfter,
    this.counterpartyAccountId,
    this.description,
    this.createdAt,
  });

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final type = _asString(json['transaction_type']).toUpperCase();
    final rawAmount = _asString(json['amount'], fallback: '0.00');
    final parsedAmount = double.tryParse(rawAmount) ?? 0;
    final signedAmount = type == 'WITHDRAWAL'
        ? -parsedAmount.abs()
        : parsedAmount;

    return TransactionModel(
      id: _asInt(json['id']),
      reference: _asString(json['reference']),
      accountId: _asString(json['account_id']),
      transactionType: type,
      status: _asString(json['status']).toUpperCase(),
      amount: rawAmount,
      amountValue: signedAmount,
      balanceAfter: _asNullableString(json['balance_after']),
      counterpartyAccountId: _asNullableString(json['counterparty_account_id']),
      description: _asNullableString(json['description']),
      createdAt: _asNullableString(json['created_at']),
    );
  }

  final int id;
  final String reference;
  final String accountId;
  final String transactionType;
  final String status;
  final String amount;
  final double amountValue;
  final String? balanceAfter;
  final String? counterpartyAccountId;
  final String? description;
  final String? createdAt;

  bool get isCredit => amountValue >= 0;

  bool get isCompleted => status == 'COMPLETED';

  String get signedDisplayAmount {
    final absolute = amountValue.abs().toStringAsFixed(2);
    if (amountValue > 0) {
      return '+$absolute';
    }
    if (amountValue < 0) {
      return '-$absolute';
    }
    return absolute;
  }
}

int _asInt(dynamic value) {
  if (value is int) {
    return value;
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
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


class TransactionPage {
  const TransactionPage({required this.items, required this.totalCount, required this.limit, required this.offset, required this.hasMore});
  factory TransactionPage.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List?) ?? (json['transactions'] as List?) ?? const [];
    return TransactionPage(
      items: rawItems.whereType<Map>().map((e) => TransactionModel.fromJson(Map<String,dynamic>.from(e))).toList(),
      totalCount: (json['total_count'] as num?)?.toInt() ?? rawItems.length,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      offset: (json['offset'] as num?)?.toInt() ?? 0,
      hasMore: json['has_more'] == true,
    );
  }
  final List<TransactionModel> items;
  final int totalCount;
  final int limit;
  final int offset;
  final bool hasMore;
}
