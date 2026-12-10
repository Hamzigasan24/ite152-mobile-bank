import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStorage {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<void> clearTokens();
  Future<String?> readBiometricUserId();
  Future<void> writeBiometricUserId(String? userId);

  factory TokenStorage({FlutterSecureStorage? storage}) = SecureTokenStorage;
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  static const String _accessTokenKey = 'ite152_access_token';
  static const String _refreshTokenKey = 'ite152_refresh_token';
  static const String _biometricUserIdKey = 'ite152_biometric_user_id';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readAccessToken() async {
    final token = await _storage.read(key: _accessTokenKey);
    if (token == null || token.isEmpty) return null;
    return token;
  }

  @override
  Future<String?> readRefreshToken() async {
    final token = await _storage.read(key: _refreshTokenKey);
    if (token == null || token.isEmpty) return null;
    return token;
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  @override
  Future<void> clearTokens() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  @override
  Future<String?> readBiometricUserId() =>
      _storage.read(key: _biometricUserIdKey);

  @override
  Future<void> writeBiometricUserId(String? userId) => userId == null
      ? _storage.delete(key: _biometricUserIdKey)
      : _storage.write(key: _biometricUserIdKey, value: userId);
}

class InMemoryTokenStorage implements TokenStorage {
  String? _access;
  String? _refresh;
  String? _biometricUserId;

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<void> clearTokens() async {
    _access = null;
    _refresh = null;
  }

  @override
  Future<String?> readBiometricUserId() async => _biometricUserId;

  @override
  Future<void> writeBiometricUserId(String? userId) async {
    _biometricUserId = userId;
  }
}
