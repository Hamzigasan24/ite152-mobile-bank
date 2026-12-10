import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/biometric_service.dart';
import '../core/token_storage.dart';
import '../models/user_model.dart';
import '../services/auth_api_service.dart';

class AuthController extends ChangeNotifier {
  AuthController(
    this._service, {
    this._tokenStorage,
    BiometricService? biometricService,
  }) : _biometricService = biometricService ?? BiometricService();

  final AuthApiService _service;
  final TokenStorage? _tokenStorage;
  final BiometricService _biometricService;
  static const _unlockReason = 'Unlock your bank session';
  static const _signInAgain = 'Your session has expired. Please sign in again.';

  UserModel? _user;
  bool _isLoading = false;
  String? _error;
  bool _restoreAttempted = false;
  bool _biometricAvailable = false;
  bool _hasLockedSession = false;
  bool _updatingBiometrics = false;
  String? _biometricUserId;

  UserModel? get user => _user;

  bool get isAuthenticated => _user != null;

  bool get isLoading => _isLoading;

  String? get error => _error;

  bool get needsSessionRestore => !_restoreAttempted && !isAuthenticated;

  bool get biometricAvailable => _biometricAvailable;

  bool get biometricEnabled =>
      _biometricUserId != null &&
      (_user?.id == _biometricUserId || _hasLockedSession);

  bool get canUnlockWithBiometrics => _hasLockedSession && biometricAvailable;

  Future<void> restoreSession({String reason = _unlockReason}) async {
    if (!needsSessionRestore || _isLoading) return;
    _restoreAttempted = true;
    _isLoading = true;
    _error = null;
    // Do not hydrate the shared API client before checking the stored opt-in.
    _service.suspendSession();
    notifyListeners();

    try {
      final storage = _tokenStorage;
      _biometricAvailable = await _biometricService.canAuthenticate();
      _biometricUserId = await storage?.readBiometricUserId();
      if (storage != null && _biometricUserId != null) {
        _hasLockedSession =
            await storage.readRefreshToken() != null ||
            await storage.readAccessToken() != null;
        if (_hasLockedSession) {
          await _unlockStoredUser(reason);
        }
        return;
      }
      await _restoreStoredUser();
    } catch (_) {
      _service.suspendSession();
      _error = 'Unable to restore your session. Please sign in again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> unlockWithBiometrics({String reason = _unlockReason}) async {
    if (!canUnlockWithBiometrics || _isLoading || isAuthenticated) return false;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      return await _unlockStoredUser(reason);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _unlockStoredUser(String reason) async {
    if (!_biometricAvailable) {
      _error = 'Biometrics are unavailable. Sign in with your password.';
      return false;
    }
    if (!await _biometricService.authenticate(reason: reason)) {
      _biometricAvailable = await _biometricService.canAuthenticate();
      _error = _biometricAvailable
          ? 'Biometric unlock was not completed. Try again or sign in with your password.'
          : 'Biometrics are unavailable. Sign in with your password.';
      return false;
    }
    return _restoreStoredUser(expectedUserId: _biometricUserId);
  }

  Future<bool> _restoreStoredUser({String? expectedUserId}) async {
    try {
      await _service.initializeStoredSession();
      if (!_service.hasToken && !_service.hasRefreshToken) {
        if (expectedUserId != null) {
          throw const ApiException(_signInAgain, statusCode: 401);
        }
        return false;
      }
      final user = await _service.loadCurrentUser();
      if (expectedUserId != null && user.id != expectedUserId) {
        throw const ApiException(_signInAgain, statusCode: 401);
      }
      _user = user;
      _hasLockedSession = false;
      return true;
    } on ApiException catch (exception) {
      if (exception.isUnauthorized) {
        await _service.clearSession();
        handleSessionExpired();
      } else {
        _error = exception.message;
      }
      return false;
    } catch (_) {
      _error = expectedUserId == null
          ? 'Unable to restore your session. Please sign in again.'
          : 'Unable to restore your session. Try again or sign in with your password.';
      return false;
    } finally {
      // A failed restore must leave the client uncredentialed. Leave the
      // stored tokens alone unless the server actually rejected the session.
      if (!isAuthenticated) _service.suspendSession();
    }
  }

  Future<bool> setBiometricEnabled(
    bool enabled, {
    String reason = 'Confirm biometrics for bank sign-in',
  }) async {
    final user = _user;
    final storage = _tokenStorage;
    if (_isLoading ||
        _updatingBiometrics ||
        user == null ||
        user.id.isEmpty ||
        storage == null) {
      return false;
    }
    if (biometricEnabled == enabled) return true;
    _updatingBiometrics = true;
    try {
      if (enabled) {
        _biometricAvailable = await _biometricService.canAuthenticate();
        if (!_biometricAvailable ||
            !await _biometricService.authenticate(reason: reason)) {
          return false;
        }
        if (_user?.id != user.id || _isLoading) return false;
      }
      final userId = enabled ? user.id : null;
      await storage.writeBiometricUserId(userId);
      _biometricUserId = userId;
      return true;
    } catch (_) {
      return false;
    } finally {
      _updatingBiometrics = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    if (_isLoading || isAuthenticated) return false;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _acceptPasswordUser(
        await _service.login(email: email, password: password),
      );
      return true;
    } on ApiException catch (exception) {
      _error = exception.message;
      return false;
    } catch (_) {
      _error = 'Unable to sign in right now. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    if (_isLoading || isAuthenticated) return false;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _service.register(
        email: email,
        password: password,
        fullName: fullName,
      );
      await _acceptPasswordUser(
        await _service.login(email: email, password: password),
      );
      return true;
    } on ApiException catch (exception) {
      _error = exception.message;
      return false;
    } catch (_) {
      _error = 'Unable to create your account. Please try again.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _acceptPasswordUser(UserModel user) async {
    _restoreAttempted = true;
    _hasLockedSession = false;
    _biometricAvailable = await _biometricService.canAuthenticate();
    try {
      final storage = _tokenStorage;
      _biometricUserId = await storage?.readBiometricUserId();
      if (storage != null &&
          _biometricUserId != null &&
          _biometricUserId != user.id) {
        _biometricUserId = null;
        await storage.writeBiometricUserId(null);
      }
    } catch (_) {
      _biometricUserId = null;
    }
    _user = user;
  }

  Future<void> refreshUser() async {
    final currentUser = _user;
    if (currentUser == null || _isLoading) return;

    try {
      final refreshed = await _service.loadCurrentUser();
      if (_user?.id != currentUser.id || _isLoading) return;
      _user = refreshed;
      _error = null;
      notifyListeners();
    } on ApiException catch (exception) {
      if (exception.isUnauthorized) {
        if (_user?.id != currentUser.id || _isLoading) return;
        await _service.clearSession();
        handleSessionExpired();
      } else if (_user?.id == currentUser.id && !_isLoading) {
        _error = exception.message;
        notifyListeners();
      }
    } catch (_) {
      // A silent refresh failure keeps the last known user profile.
    }
  }

  void handleSessionExpired() {
    _user = null;
    _hasLockedSession = false;
    _error = _signInAgain;
    notifyListeners();
  }

  Future<void> logout() async {
    if (_isLoading) return;
    _isLoading = true;
    notifyListeners();

    try {
      await _service.logout();
    } finally {
      _user = null;
      _hasLockedSession = false;
      _isLoading = false;
      _error = null;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }
}
