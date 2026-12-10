import '../core/api_client.dart';
import '../models/user_model.dart';

class AuthApiService {
  AuthApiService(this._client);

  final ApiClient _client;

  bool get hasToken => _client.hasToken;
  bool get hasRefreshToken => _client.refreshToken?.isNotEmpty ?? false;

  Future<void> initializeStoredSession() => _client.initialize();

  void suspendSession() => _client.suspendSession();

  Future<void> clearSession() => _client.clearToken();

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/login',
      body: <String, dynamic>{'email': email.trim(), 'password': password},
      retryOnUnauthorized: false,
    );
    final map = _asMap(data);
    final access = _asString(map['access_token']);
    final refresh = _asString(map['refresh_token']);
    if (access.isEmpty || refresh.isEmpty) {
      throw const ApiException(
        'The bank server did not return authentication tokens.',
      );
    }
    final user = map['user'];
    final profile = UserModel.fromJson(
      _asMap(
        user is Map
            ? user
            : await _client.getWithPendingAccessToken('/auth/me', access),
      ),
    );
    await _client.setTokens(accessToken: access, refreshToken: refresh);
    return profile;
  }

  Future<UserModel> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final data = await _client.post(
      '/auth/register',
      body: <String, dynamic>{
        'email': email.trim(),
        'password': password,
        'full_name': fullName.trim(),
      },
      retryOnUnauthorized: false,
    );
    final map = _asMap(data);
    final user = map['user'];
    if (user is Map) {
      return UserModel.fromJson(Map<String, dynamic>.from(user));
    }
    return UserModel.fromJson(map);
  }

  Future<UserModel> loadCurrentUser() async {
    final data = await _client.get('/auth/me');
    return UserModel.fromJson(_asMap(data));
  }

  Future<void> logout() async {
    final refresh = _client.refreshToken;
    try {
      if (refresh != null && refresh.isNotEmpty) {
        await _client.post(
          '/auth/logout',
          body: <String, dynamic>{'refresh_token': refresh},
          retryOnUnauthorized: false,
        );
      }
    } catch (_) {
      // Best-effort server logout; local credentials are still cleared.
    } finally {
      await _client.clearToken();
    }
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

String _asString(dynamic value) {
  if (value == null) {
    return '';
  }
  return value.toString();
}
