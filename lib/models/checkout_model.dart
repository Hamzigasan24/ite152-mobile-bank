class CheckoutModel {
  const CheckoutModel({
    required this.checkoutSessionId,
    required this.checkoutUrl,
    required this.referenceNumber,
    required this.amount,
    required this.currency,
    required this.providerStatus,
    required this.paid,
    this.accountId,
    this.paymentId,
  });

  factory CheckoutModel.fromJson(Map<String, dynamic> json) {
    return CheckoutModel(
      checkoutSessionId: _asString(json['checkout_session_id']),
      checkoutUrl: _asString(json['checkout_url']),
      referenceNumber: _asString(json['reference_number']),
      amount: _asString(json['amount']),
      currency: _asString(json['currency']).toUpperCase(),
      providerStatus: _asString(
        json['provider_status'],
        fallback: 'PENDING',
      ).toUpperCase(),
      paid: json['paid'] == true,
      accountId: _asNullableString(json['account_id']),
      paymentId: _asNullableString(json['payment_id']),
    );
  }

  final String checkoutSessionId;
  final String checkoutUrl;
  final String referenceNumber;
  final String amount;
  final String currency;
  final String providerStatus;
  final bool paid;
  final String? accountId;
  final String? paymentId;

  bool get isPaid => paid;

  bool get isPending => providerStatus == 'PENDING';

  bool get isFailed =>
      providerStatus == 'FAILED' ||
      providerStatus == 'EXPIRED' ||
      providerStatus == 'CANCELLED';

  CheckoutModel copyWith({
    String? checkoutUrl,
    String? amount,
    String? currency,
    String? providerStatus,
    bool? paid,
    String? paymentId,
  }) {
    return CheckoutModel(
      checkoutSessionId: checkoutSessionId,
      checkoutUrl: checkoutUrl ?? this.checkoutUrl,
      referenceNumber: referenceNumber,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      providerStatus: providerStatus ?? this.providerStatus,
      paid: paid ?? this.paid,
      accountId: accountId,
      paymentId: paymentId ?? this.paymentId,
    );
  }
}

String? _asNullableString(dynamic value) {
  if (value == null) {
    return null;
  }
  final text = value.toString();
  return text.isEmpty ? null : text;
}

String _asString(dynamic value, {String fallback = ''}) {
  if (value == null) {
    return fallback;
  }
  final text = value.toString();
  return text.isEmpty ? fallback : text;
}
