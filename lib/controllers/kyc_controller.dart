import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../models/kyc_model.dart';
import '../services/kyc_api_service.dart';

class KycController extends ChangeNotifier {
  KycController(this._service);

  final KycApiService _service;

  KycStatusModel? _status;
  KycSessionModel? _session;
  bool _isLoading = false;
  bool _isStarting = false;
  bool _isRefreshingSession = false;
  String? _error;

  KycStatusModel? get status => _status;

  KycSessionModel? get session => _session;

  String get kycStatus => _status?.kycStatus ?? 'UNVERIFIED';

  bool get isVerified => _status?.isVerified ?? false;

  bool get isPending => _status?.isPending ?? false;

  bool get isRejected => _status?.isRejected ?? false;

  bool get canStart => _status?.canStart ?? true;

  bool get isLoading => _isLoading;

  bool get isStarting => _isStarting;

  bool get isRefreshingSession => _isRefreshingSession;

  String? get error => _error;

  Future<void> loadStatus() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _status = await _service.fetchStatus();
    } on ApiException catch (exception) {
      _error = exception.message;
    } catch (_) {
      _error = 'Unable to load your identity verification status.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> startVerification() async {
    _isStarting = true;
    _error = null;
    notifyListeners();

    try {
      final session = await _service.createSession();
      if (session.sessionUrl.isEmpty) {
        _error = 'The verification link was not returned. Please try again.';
        return false;
      }

      _session = session;
      _status = KycStatusModel(
        kycStatus: session.kycStatus,
        updatedAt: _status?.updatedAt,
      );
      return true;
    } on ApiException catch (exception) {
      _error = exception.message;
      return false;
    } catch (_) {
      _error = 'Unable to start identity verification.';
      return false;
    } finally {
      _isStarting = false;
      notifyListeners();
    }
  }

  Future<KycSessionModel?> refreshSession() async {
    final session = _session;
    if (session == null) {
      return null;
    }

    _isRefreshingSession = true;
    _error = null;
    notifyListeners();

    try {
      final updated = await _service.fetchSession(session.sessionId);
      _session = updated;
      _status = KycStatusModel(
        kycStatus: updated.kycStatus,
        updatedAt: _status?.updatedAt,
      );
      return updated;
    } on ApiException catch (exception) {
      _error = exception.message;
      return null;
    } catch (_) {
      _error = 'Unable to refresh verification status.';
      return null;
    } finally {
      _isRefreshingSession = false;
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
