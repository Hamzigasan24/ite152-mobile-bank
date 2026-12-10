import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/idempotency.dart';
import '../models/account_model.dart';
import '../models/statement_format.dart';
import '../models/transaction_model.dart';
import '../services/account_api_service.dart';

class AccountController extends ChangeNotifier {
  AccountController(this._service);

  final AccountApiService _service;

  List<AccountModel> _accounts = <AccountModel>[];
  List<TransactionModel> _transactions = <TransactionModel>[];
  List<RecipientSavedModel> _savedRecipients = <RecipientSavedModel>[];
  AccountModel? _selectedAccount;
  Map<String, dynamic>? _lastTransfer;
  RecipientLookupModel? _lastTransferRecipient;
  RecipientLookupModel? _resolvedRecipient;
  bool _isLoading = false;
  bool _isRefreshing = false;
  bool _isTransferring = false;
  bool _isCreatingAccount = false;
  bool _isLookingUp = false;
  bool _isMutatingAccount = false;
  bool _isLoadingMore = false;
  bool _hasMoreTransactions = false;
  int _txOffset = 0;
  final int _txLimit = 20;
  String? _txTypeFilter;
  String? _txStatusFilter;
  String _txSearch = '';
  List<Map<String, dynamic>> _notifications = <Map<String, dynamic>>[];
  String? _error;
  String? _lookupError;
  String? _activeAccountKey;
  String? _activeTransferKey;

  List<AccountModel> get accounts => List<AccountModel>.unmodifiable(_accounts);

  List<TransactionModel> get transactions =>
      List<TransactionModel>.unmodifiable(_transactions);

  AccountModel? get selectedAccount => _selectedAccount;

  Map<String, dynamic>? get lastTransfer => _lastTransfer;

  RecipientLookupModel? get lastTransferRecipient => _lastTransferRecipient;

  RecipientLookupModel? get resolvedRecipient => _resolvedRecipient;

  List<RecipientSavedModel> get savedRecipients =>
      List<RecipientSavedModel>.unmodifiable(_savedRecipients);
  bool get isMutatingAccount => _isMutatingAccount;

  bool get isLoading => _isLoading;

  bool get isRefreshing => _isRefreshing;

  bool get isTransferring => _isTransferring;

  bool get isCreatingAccount => _isCreatingAccount;

  bool get isLookingUp => _isLookingUp;

  String? get error => _error;

  String? get lookupError => _lookupError;

  bool get hasAccounts => _accounts.isNotEmpty;

  List<AccountModel> get activeAccounts =>
      _accounts.where((account) => account.isActive).toList();

  List<AccountModel> get phpAccounts =>
      _accounts.where((account) => account.isActive && account.isPhp).toList();

  bool get hasMultipleActiveAccounts => activeAccounts.length >= 2;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreTransactions => _hasMoreTransactions;
  String? get txTypeFilter => _txTypeFilter;
  String? get txStatusFilter => _txStatusFilter;
  String get txSearch => _txSearch;
  List<Map<String, dynamic>> get notifications =>
      List.unmodifiable(_notifications);
  int get unreadNotificationCount =>
      _notifications.where((n) => n['is_read'] != true).length;

  double get totalPhpBalance => _accounts
      .where((account) => account.isActive && account.isPhp)
      .fold(0.0, (total, account) => total + account.balanceValue);

  Future<void> loadDashboard() async {
    _isLoading = _accounts.isEmpty;
    _isRefreshing = _accounts.isNotEmpty;
    _error = null;
    notifyListeners();

    try {
      final accounts = await _service.fetchAccounts();
      _accounts = accounts;
      final current = _selectedAccount;

      if (current == null ||
          !accounts.any((account) => account.id == current.id)) {
        _selectedAccount = accounts.isEmpty
            ? null
            : _preferredAccount(accounts);
      } else {
        _selectedAccount = accounts.firstWhere(
          (account) => account.id == current.id,
        );
      }

      if (_selectedAccount == null) {
        _transactions = <TransactionModel>[];
      } else {
        await _loadTransactions(_selectedAccount!.id);
      }
    } on ApiException catch (exception) {
      _error = exception.message;
    } catch (_) {
      _error = 'Unable to load your accounts.';
    } finally {
      _isLoading = false;
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> selectAccount(AccountModel account) async {
    _selectedAccount = account;
    _transactions = <TransactionModel>[];
    notifyListeners();
    await refreshTransactions();
  }

  Future<void> refreshTransactions() async {
    final account = _selectedAccount;
    if (account == null) {
      return;
    }
    _isRefreshing = true;
    _error = null;
    _txOffset = 0;
    notifyListeners();
    try {
      await _loadTransactions(account.id, reset: true);
    } on ApiException catch (exception) {
      _error = exception.message;
    } catch (_) {
      _error = 'Unable to load recent activity.';
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreTransactions() async {
    final account = _selectedAccount;
    if (account == null || _isLoadingMore || !_hasMoreTransactions) return;
    _isLoadingMore = true;
    notifyListeners();
    try {
      await _loadTransactions(account.id, reset: false);
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  void setTransactionFilters({String? type, String? status, String? search}) {
    _txTypeFilter = type;
    _txStatusFilter = status;
    _txSearch = search ?? '';
    refreshTransactions();
  }

  Future<void> loadRecipients() async {
    try {
      _savedRecipients = await _service.listRecipients();
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> saveRecipient(String accountNumber, {String? nickname}) async {
    try {
      final rec = await _service.saveRecipient(
        accountNumber: accountNumber,
        nickname: nickname,
      );
      _savedRecipients = [
        rec,
        ..._savedRecipients.where((r) => r.id != rec.id),
      ];
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Unable to save recipient.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteRecipient(String id) async {
    try {
      await _service.deleteRecipient(id);
      _savedRecipients = _savedRecipients.where((r) => r.id != id).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _error = 'Unable to delete recipient.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> withdraw({
    required String accountId,
    required String amount,
    String? description,
  }) async {
    _isMutatingAccount = true;
    _error = null;
    notifyListeners();
    try {
      await _service.withdraw(
        accountId: accountId,
        amount: amount,
        description: description,
        idempotencyKey: generateIdempotencyKey(),
      );
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Unable to complete withdrawal.';
      return false;
    } finally {
      _isMutatingAccount = false;
      notifyListeners();
    }
  }

  Future<bool> refund({
    required String referenceNumber,
    String? amount,
    String? reason,
  }) async {
    _isMutatingAccount = true;
    _error = null;
    notifyListeners();
    try {
      await _service.refund(
        referenceNumber: referenceNumber,
        amount: amount,
        reason: reason,
        idempotencyKey: generateIdempotencyKey(),
      );
      await loadDashboard();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Unable to complete refund.';
      return false;
    } finally {
      _isMutatingAccount = false;
      notifyListeners();
    }
  }

  Future<bool> freezeSelected() async =>
      _accountAction((id) => _service.freezeAccount(id));
  Future<bool> unfreezeSelected() async =>
      _accountAction((id) => _service.unfreezeAccount(id));
  Future<bool> closeSelected() async =>
      _accountAction((id) => _service.closeAccount(id));

  Future<bool> _accountAction(
    Future<AccountModel> Function(String id) fn,
  ) async {
    final account = _selectedAccount;
    if (account == null) return false;
    _isMutatingAccount = true;
    _error = null;
    notifyListeners();
    try {
      final updated = await fn(account.id);
      _accounts = _accounts
          .map((a) => a.id == updated.id ? updated : a)
          .toList();
      _selectedAccount = updated;
      await refreshTransactions();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = 'Unable to update account.';
      return false;
    } finally {
      _isMutatingAccount = false;
      notifyListeners();
    }
  }

  Future<void> loadNotifications() async {
    try {
      _notifications = await _service.fetchNotifications();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> markNotificationRead(int id) async {
    try {
      await _service.markNotificationRead(id);
      await loadNotifications();
    } catch (_) {}
  }

  Future<void> markAllNotificationsRead() async {
    try {
      await _service.markAllNotificationsRead();
      await loadNotifications();
    } catch (_) {}
  }

  Future<Uint8List> exportStatementBytes(
    String accountId, {
    required StatementFormat format,
    DateTime? startDate,
    DateTime? endDate,
  }) => _service.exportStatementBytes(
    accountId,
    format: format,
    startDate: startDate,
    endDate: endDate,
  );

  Future<String?> exportStatement({String format = 'csv'}) async {
    final account = _selectedAccount;
    if (account == null) return null;
    try {
      return await _service.exportTransactions(account.id, format: format);
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return null;
    } catch (_) {
      _error = 'Unable to export transactions.';
      notifyListeners();
      return null;
    }
  }

  Future<bool> createAccount(String currency) async {
    _isCreatingAccount = true;
    _error = null;
    _activeAccountKey ??= generateIdempotencyKey();
    notifyListeners();

    try {
      final account = await _service.createAccount(
        currency,
        idempotencyKey: _activeAccountKey,
      );
      _accounts = <AccountModel>[..._accounts, account];
      _selectedAccount = account;
      _activeAccountKey = null;
      await refreshTransactions();
      return true;
    } on ApiException catch (exception) {
      _error = exception.message;
      final statusCode = exception.statusCode;
      if (statusCode != null && statusCode >= 400 && statusCode < 500) {
        _activeAccountKey = null;
      }
      return false;
    } catch (_) {
      _error = 'Unable to create the account.';
      _activeAccountKey = null;
      return false;
    } finally {
      _isCreatingAccount = false;
      notifyListeners();
    }
  }

  Future<bool> lookupRecipient(String accountNumber) async {
    final normalized = accountNumber.trim();
    if (!RegExp(r'^\d{12}$').hasMatch(normalized)) {
      _resolvedRecipient = null;
      _lookupError = 'Enter a 12-digit account number.';
      notifyListeners();
      return false;
    }

    _isLookingUp = true;
    _lookupError = null;
    _resolvedRecipient = null;
    notifyListeners();

    try {
      _resolvedRecipient = await _service.lookupAccount(normalized);
      return true;
    } on ApiException catch (exception) {
      _lookupError = exception.message;
      return false;
    } catch (_) {
      _lookupError = 'Unable to look up that account.';
      return false;
    } finally {
      _isLookingUp = false;
      notifyListeners();
    }
  }

  Future<bool> transfer({
    required AccountModel from,
    required RecipientLookupModel recipient,
    required String amount,
    String? reference,
    String? description,
  }) async {
    if (recipient.isSelf) {
      _lookupError = 'Choose an account that belongs to another user.';
      notifyListeners();
      return false;
    }
    if (!recipient.isActive) {
      _lookupError = 'The recipient account is not active.';
      notifyListeners();
      return false;
    }

    _isTransferring = true;
    _error = null;
    _lookupError = null;
    _lastTransfer = null;
    final trimmedReference = reference?.trim();
    final hasReference =
        trimmedReference != null && trimmedReference.isNotEmpty;
    final idempotencyKey = hasReference
        ? trimmedReference
        : (_activeTransferKey ??= generateIdempotencyKey());
    notifyListeners();

    try {
      final result = await _service.transfer(
        fromAccountId: from.id,
        toAccountNumber: recipient.accountNumber,
        amount: amount,
        reference: hasReference ? trimmedReference : null,
        description: description,
        idempotencyKey: hasReference ? null : idempotencyKey,
      );
      _lastTransfer = result;
      _lastTransferRecipient = recipient;
      _resolvedRecipient = null;
      _activeTransferKey = null;
      await loadDashboard();
      return true;
    } on ApiException catch (exception) {
      _error = exception.message;
      if (exception.statusCode != null && exception.statusCode! < 500) {
        _activeTransferKey = null;
      }
      return false;
    } catch (_) {
      _error = 'Unable to complete the transfer.';
      _activeTransferKey = null;
      return false;
    } finally {
      _isTransferring = false;
      notifyListeners();
    }
  }

  void resetTransferAttempt() {
    _activeTransferKey = null;
  }

  void clearResolvedRecipient() {
    if (_resolvedRecipient == null && _lookupError == null) {
      return;
    }
    _resolvedRecipient = null;
    _lookupError = null;
    notifyListeners();
  }

  void clearError() {
    if (_error == null) {
      return;
    }
    _error = null;
    notifyListeners();
  }

  void clearTransferResult() {
    if (_lastTransfer == null && _lastTransferRecipient == null) {
      return;
    }
    _lastTransfer = null;
    _lastTransferRecipient = null;
    notifyListeners();
  }

  AccountModel _preferredAccount(List<AccountModel> accounts) {
    final activePhp = accounts.where(
      (account) => account.isActive && account.isPhp,
    );
    if (activePhp.isNotEmpty) {
      return activePhp.first;
    }
    final active = accounts.where((account) => account.isActive);
    if (active.isNotEmpty) {
      return active.first;
    }
    return accounts.first;
  }

  Future<void> _loadTransactions(String accountId, {bool reset = true}) async {
    final page = await _service.fetchTransactions(
      accountId,
      limit: _txLimit,
      offset: reset ? 0 : _txOffset,
      txType: _txTypeFilter,
      status: _txStatusFilter,
      search: _txSearch,
    );
    if (reset) {
      _transactions = page.items;
      _txOffset = page.items.length;
    } else {
      _transactions = <TransactionModel>[..._transactions, ...page.items];
      _txOffset += page.items.length;
    }
    _hasMoreTransactions = page.hasMore;
  }
}
