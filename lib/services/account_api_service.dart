import 'dart:convert';
import 'dart:typed_data';

import '../core/api_client.dart';
import '../models/account_model.dart';
import '../models/statement_format.dart';
import '../models/transaction_model.dart';

class AccountApiService {
  AccountApiService(this._client);

  final ApiClient _client;

  Future<List<AccountModel>> fetchAccounts() async {
    final data = await _client.get('/accounts');
    return _asList(data)
        .map((item) => AccountModel.fromJson(_asMap(item)))
        .toList();
  }

  Future<AccountModel> createAccount(
    String currency, {
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{'currency': currency.toUpperCase()};
    if (idempotencyKey != null && idempotencyKey.trim().isNotEmpty) {
      body['idempotency_key'] = idempotencyKey.trim();
    }
    final data = await _client.post(
      '/accounts',
      body: body,
      headers: idempotencyKey == null
          ? null
          : <String, String>{'Idempotency-Key': idempotencyKey},
    );
    return AccountModel.fromJson(_asMap(data));
  }

  Future<RecipientLookupModel> lookupAccount(String accountNumber) async {
    final normalized = accountNumber.trim();
    final data = await _client.get(
      '/api/accounts/lookup/${Uri.encodeComponent(normalized)}',
    );
    return RecipientLookupModel.fromJson(_asMap(data));
  }

  Future<TransactionPage> fetchTransactions(
    String accountId, {
    int limit = 20,
    int offset = 0,
    String? txType,
    String? status,
    String? search,
  }) async {
    final query = <String, dynamic>{'limit': limit, 'offset': offset};
    if ((txType ?? '').isNotEmpty) query['tx_type'] = txType;
    if ((status ?? '').isNotEmpty) query['status'] = status;
    if ((search ?? '').trim().isNotEmpty) query['search'] = search!.trim();
    final data = await _client.get(
      '/accounts/$accountId/transactions',
      query: query,
    );
    if (data is Map) {
      return TransactionPage.fromJson(Map<String, dynamic>.from(data));
    }
    // backward compat
    final items = _asList(data)
        .map((item) => TransactionModel.fromJson(_asMap(item)))
        .toList();
    return TransactionPage(
      items: items,
      totalCount: items.length,
      limit: limit,
      offset: offset,
      hasMore: false,
    );
  }

  Future<Map<String, dynamic>> transfer({
    required String fromAccountId,
    required String toAccountNumber,
    required String amount,
    String? reference,
    String? description,
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{
      'from_account_id': fromAccountId,
      'to_account_number': toAccountNumber,
      'amount': amount,
    };
    final cleanReference = reference?.trim();
    if (cleanReference != null && cleanReference.isNotEmpty) {
      body['reference'] = cleanReference;
    }
    final cleanDescription = description?.trim();
    if (cleanDescription != null && cleanDescription.isNotEmpty) {
      body['description'] = cleanDescription;
    }
    final cleanIdempotencyKey = idempotencyKey?.trim();
    if (cleanIdempotencyKey != null && cleanIdempotencyKey.isNotEmpty) {
      body['idempotency_key'] = cleanIdempotencyKey;
    }

    final data = await _client.post(
      '/accounts/transfer',
      body: body,
      headers: cleanIdempotencyKey == null
          ? null
          : <String, String>{'Idempotency-Key': cleanIdempotencyKey},
    );
    return _asMap(data);
  }

  Future<Map<String, dynamic>> withdraw({
    required String accountId,
    required String amount,
    String? idempotencyKey,
    String? description,
  }) async {
    final body = <String, dynamic>{'account_id': accountId, 'amount': amount};
    if ((description ?? '').trim().isNotEmpty) {
      body['description'] = description!.trim();
    }
    if ((idempotencyKey ?? '').trim().isNotEmpty) {
      body['idempotency_key'] = idempotencyKey!.trim();
    }
    final data = await _client.post(
      '/api/withdrawals',
      body: body,
      headers: (idempotencyKey ?? '').trim().isEmpty
          ? null
          : {'Idempotency-Key': idempotencyKey!.trim()},
    );
    return _asMap(data);
  }

  Future<Map<String, dynamic>> refund({
    required String referenceNumber,
    String? amount,
    String? idempotencyKey,
    String? reason,
  }) async {
    final body = <String, dynamic>{};
    if ((amount ?? '').trim().isNotEmpty) body['amount'] = amount!.trim();
    if ((reason ?? '').trim().isNotEmpty) body['reason'] = reason!.trim();
    if ((idempotencyKey ?? '').trim().isNotEmpty) {
      body['idempotency_key'] = idempotencyKey!.trim();
    }
    final data = await _client.post(
      '/api/transactions/${Uri.encodeComponent(referenceNumber)}/refund',
      body: body,
      headers: (idempotencyKey ?? '').trim().isEmpty
          ? null
          : {'Idempotency-Key': idempotencyKey!.trim()},
    );
    return _asMap(data);
  }

  Future<AccountModel> freezeAccount(String accountId) async {
    final data = await _client.post(
      '/api/accounts/freeze',
      body: {'account_id': accountId},
    );
    return AccountModel.fromJson(_asMap(data));
  }

  Future<AccountModel> unfreezeAccount(String accountId) async {
    final data = await _client.post(
      '/api/accounts/unfreeze',
      body: {'account_id': accountId},
    );
    return AccountModel.fromJson(_asMap(data));
  }

  Future<AccountModel> closeAccount(String accountId) async {
    final data = await _client.post(
      '/api/accounts/close',
      body: {'account_id': accountId},
    );
    return AccountModel.fromJson(_asMap(data));
  }

  Future<List<RecipientSavedModel>> listRecipients() async {
    final data = await _client.get('/api/recipients');
    return _asList(data)
        .map((e) => RecipientSavedModel.fromJson(_asMap(e)))
        .toList();
  }

  Future<RecipientSavedModel> saveRecipient({
    required String accountNumber,
    String? nickname,
  }) async {
    final body = <String, dynamic>{'recipient_account_number': accountNumber};
    if ((nickname ?? '').trim().isNotEmpty) body['nickname'] = nickname!.trim();
    final data = await _client.post('/api/recipients', body: body);
    return RecipientSavedModel.fromJson(_asMap(data));
  }

  Future<void> deleteRecipient(String recipientId) async {
    await _client.delete('/api/recipients/${Uri.encodeComponent(recipientId)}');
  }

  Future<Map<String, dynamic>> getStatement(
    String accountId, {
    String? startDate,
    String? endDate,
  }) async {
    final query = <String, dynamic>{'account_id': accountId};
    if ((startDate ?? '').trim().isNotEmpty) {
      query['start_date'] = startDate!.trim();
    }
    if ((endDate ?? '').trim().isNotEmpty) query['end_date'] = endDate!.trim();
    final data = await _client.get('/api/statements', query: query);
    return _asMap(data);
  }

  Future<Uint8List> exportStatementBytes(
    String accountId, {
    required StatementFormat format,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return _client.getBytes(
      '/api/transactions/export',
      query: {
        'account_id': accountId,
        'format': format.name,
        'start_date': startDate?.toUtc().toIso8601String(),
        'end_date': endDate?.toUtc().toIso8601String(),
      },
      accept: format.mimeType,
    );
  }

  // Legacy text entry point used by the dashboard until it adopts the export view.
  Future<String> exportTransactions(
    String accountId, {
    String format = 'csv',
  }) async {
    final statementFormat = StatementFormat.values.byName(
      format.toLowerCase().trim(),
    );
    return utf8.decode(
      await exportStatementBytes(accountId, format: statementFormat),
    );
  }

  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    final data = await _client.get('/api/notifications');
    return _asList(data).map((e) => _asMap(e)).toList();
  }

  Future<void> markNotificationRead(int id) async {
    await _client.post('/api/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _client.post('/api/notifications/read-all');
  }
}

List<dynamic> _asList(dynamic value) {
  if (value is List) {
    return value;
  }
  if (value is Map && value['items'] is List) {
    return value['items'] as List<dynamic>;
  }
  throw const ApiException('Unexpected response from the bank server.');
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
