import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/idempotency.dart';
import '../models/account_model.dart';
import '../models/checkout_model.dart';
import '../services/payment_api_service.dart';

class PaymentController extends ChangeNotifier {
  PaymentController(this._service);

  final PaymentApiService _service;

  CheckoutModel? _checkout;
  bool _isCreatingCheckout = false;
  bool _isRefreshing = false;
  String? _error;
  String? _activeTopUpKey;

  String? _activeDepositReference;
  String? _depositStatus; // PENDING | PAYMENT_CONFIRMED_CREDIT_PENDING | COMPLETED | FAILED
  bool _isPollingDeposit = false;
  Timer? _pollTimer;

  CheckoutModel? get checkout => _checkout;
  bool get hasCheckout => _checkout != null;
  bool get isPaid => _checkout?.isPaid ?? false;
  bool get isCreatingCheckout => _isCreatingCheckout;
  bool get isRefreshing => _isRefreshing;
  String? get error => _error;

  String? get activeDepositReference => _activeDepositReference;
  String? get depositStatus => _depositStatus;
  bool get isPollingDeposit => _isPollingDeposit;
  bool get isCreditPending =>
      _depositStatus == 'PAYMENT_CONFIRMED_CREDIT_PENDING';

  Future<bool> createCheckout({
    required AccountModel account,
    required String amount,
    String? description,
  }) async {
    _isCreatingCheckout = true;
    _error = null;
    _activeTopUpKey ??= generateIdempotencyKey();
    notifyListeners();

    try {
      final checkout = await _service.createCheckout(
        accountId: account.id,
        amount: amount,
        description: description,
        idempotencyKey: _activeTopUpKey,
      );
      if (checkout.checkoutUrl.isEmpty) {
        _error = 'The payment link was not returned. Please try again.';
        _activeTopUpKey = null;
        return false;
      }
      _checkout = checkout;
      _activeTopUpKey = null;
      _activeDepositReference = checkout.referenceNumber;
      _depositStatus = 'AWAITING_RETURN';
      return true;
    } on ApiException catch (exception) {
      _error = exception.message;
      if (exception.statusCode != null && exception.statusCode! < 500) {
        _activeTopUpKey = null;
      }
      return false;
    } catch (_) {
      _error = 'Unable to start the top up.';
      _activeTopUpKey = null;
      return false;
    } finally {
      _isCreatingCheckout = false;
      notifyListeners();
    }
  }

  Future<CheckoutModel?> refreshCheckout() async {
    final current = _checkout;
    if (current == null) {
      return null;
    }

    _isRefreshing = true;
    _error = null;
    notifyListeners();

    try {
      final latest = await _service.fetchCheckout(current.checkoutSessionId);
      _checkout = current.copyWith(
        amount: latest.amount.isEmpty ? null : latest.amount,
        currency: latest.currency.isEmpty ? null : latest.currency,
        providerStatus: latest.providerStatus,
        paid: latest.paid,
        paymentId: latest.paymentId,
      );
      return _checkout;
    } on ApiException catch (exception) {
      _error = exception.message;
      return null;
    } catch (_) {
      _error = 'Unable to refresh the checkout status.';
      return null;
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> pollDepositUntilSettled(
    String referenceNumber, {
    Duration interval = const Duration(seconds: 2),
    int maxAttempts = 12,
    Future<void> Function()? onSettled,
  }) async {
    if (referenceNumber.isEmpty) return;
    cancelPolling(notify: false);
    _activeDepositReference = referenceNumber;
    _isPollingDeposit = true;
    if (_depositStatus == null || _depositStatus == 'AWAITING_RETURN') {
      _depositStatus = isPaid ? 'PAYMENT_CONFIRMED_CREDIT_PENDING' : 'CHECKING';
    }
    notifyListeners();

    var attempts = 0;
    Future<void> tick() async {
      attempts++;
      try {
        final status = await _service.getTopUpStatus(referenceNumber);
        if (status.isCompleted) {
          _depositStatus = 'COMPLETED';
          _isPollingDeposit = false;
          _activeDepositReference = null;
          _error = null;
          cancelPolling(notify: false);
          notifyListeners();
          if (onSettled != null) {
            await onSettled();
          }
          return;
        }
        if (status.isFailed) {
          _depositStatus = 'FAILED';
          _isPollingDeposit = false;
          _error =
              'Top-up failed. Please contact support if funds were deducted.';
          cancelPolling(notify: false);
          notifyListeners();
          return;
        }
        _depositStatus = isPaid
            ? 'PAYMENT_CONFIRMED_CREDIT_PENDING'
            : 'PENDING';
        _error = null;
        if (attempts >= maxAttempts) {
          _isPollingDeposit = false;
          cancelPolling(notify: false);
          notifyListeners();
          return;
        }
        notifyListeners();
      } catch (_) {
        if (attempts >= maxAttempts) {
          _isPollingDeposit = false;
          cancelPolling(notify: false);
          notifyListeners();
          return;
        }
        notifyListeners();
      }
    }

    await tick();
    if (!_isPollingDeposit) return;
    _pollTimer = Timer.periodic(interval, (_) async {
      if (!_isPollingDeposit) return;
      await tick();
    });
  }

  void cancelPolling({bool notify = true}) {
    _pollTimer?.cancel();
    _pollTimer = null;
    _isPollingDeposit = false;
    if (notify) notifyListeners();
  }

  void clearCheckout() {
    if (_checkout == null &&
        _error == null &&
        _activeTopUpKey == null &&
        _activeDepositReference == null) {
      return;
    }
    cancelPolling(notify: false);
    _checkout = null;
    _error = null;
    _activeTopUpKey = null;
    _activeDepositReference = null;
    _depositStatus = null;
    notifyListeners();
  }

  void resetCheckoutAttempt() {
    _activeTopUpKey = null;
  }

  @override
  void dispose() {
    cancelPolling(notify: false);
    super.dispose();
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }
}
