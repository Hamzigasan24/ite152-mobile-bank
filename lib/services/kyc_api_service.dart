import '../core/api_client.dart';
import '../models/kyc_model.dart';

class KycApiService {
  KycApiService(this._client);

  final ApiClient _client;

  Future<KycStatusModel> fetchStatus() async {
    final data = await _client.get('/kyc/status');
    return KycStatusModel.fromJson(_asMap(data));
  }

  Future<KycSessionModel> createSession() async {
    final data = await _client.post('/kyc/session');
    return KycSessionModel.fromJson(_asMap(data));
  }

  Future<KycSessionModel> fetchSession(String sessionId) async {
    final data = await _client.get('/kyc/session/$sessionId');
    return KycSessionModel.fromJson(_asMap(data));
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
