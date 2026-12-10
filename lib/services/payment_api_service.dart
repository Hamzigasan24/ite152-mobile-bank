import '../core/api_client.dart';
import '../models/checkout_model.dart';
import '../models/topup_status_model.dart';

class PaymentApiService {
  PaymentApiService(this._client);

  final ApiClient _client;

  Future<CheckoutModel> createCheckout({
    required String accountId,
    required String amount,
    String? description,
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{'account_id': accountId, 'amount': amount};
    final cleanDescription = description?.trim();
    if (cleanDescription != null && cleanDescription.isNotEmpty) {
      body['description'] = cleanDescription;
    }
    final cleanIdempotencyKey = idempotencyKey?.trim();
    if (cleanIdempotencyKey != null && cleanIdempotencyKey.isNotEmpty) {
      body['idempotency_key'] = cleanIdempotencyKey;
    }

    final data = await _client.post(
      '/payments/checkout',
      body: body,
      headers: cleanIdempotencyKey == null
          ? null
          : <String, String>{'Idempotency-Key': cleanIdempotencyKey},
    );
    return CheckoutModel.fromJson(_asMap(data));
  }

  Future<CheckoutModel> fetchCheckout(String sessionId) async {
    final data = await _client.get('/payments/checkout/$sessionId');
    return CheckoutModel.fromJson(_asMap(data));
  }

  Future<TopUpStatusModel> getTopUpStatus(String referenceNumber) async {
    final data = await _client.get('/payments/topup/${Uri.encodeComponent(referenceNumber)}');
    return TopUpStatusModel.fromJson(_asMap(data));
  }
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  throw const ApiException('Unexpected response from the bank server.');
}
