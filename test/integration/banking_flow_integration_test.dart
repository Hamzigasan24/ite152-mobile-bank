import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/services/account_api_service.dart';
import 'package:ite152_mobile/services/auth_api_service.dart';
import 'package:ite152_mobile/services/kyc_api_service.dart';
import 'package:ite152_mobile/services/payment_api_service.dart';

void main() {
  test('end-to-end flow via local mock server', () async {
    final server = await _MockBankServer.start();

    addTearDown(() async => server.close());
    final client = ApiClient(
      tokenStorage: InMemoryTokenStorage(),
      client: http.Client(),
      baseUrl: server.baseUrl,
    );
    final auth = AuthApiService(client);
    final kyc = KycApiService(client);
    final accounts = AccountApiService(client);
    final payments = PaymentApiService(client);

    await auth.register(
      email: 'alice@example.com',
      password: 'Secur3Pass!',
      fullName: 'Alice User',
    );
    final user = await auth.login(
      email: 'alice@example.com',
      password: 'Secur3Pass!',
    );
    expect(user.email, 'alice@example.com');

    final session = await kyc.createSession();
    expect(session.sessionId, 'sess-1');
    server.kycStatus = 'VERIFIED';
    final kycStatus = await kyc.fetchSession('sess-1');
    expect(kycStatus.kycStatus, 'VERIFIED');

    final created = await accounts.createAccount('PHP');
    expect(created.accountNumber, '100000000001');

    final checkout = await payments.createCheckout(
      accountId: created.id,
      amount: '500.00',
    );
    expect(checkout.checkoutUrl, contains('checkout'));
    // simulate paid webhook effect
    server.balance = '500.00';
    server.transactions.insert(0, {
      'id': 1,
      'reference': 'DEP-1-IN',
      'account_id': created.id,
      'transaction_type': 'deposit',
      'status': 'completed',
      'amount': '500.00',
      'balance_after': '500.00',
      'created_at': DateTime.now().toIso8601String(),
    });

    final acctList = await accounts.fetchAccounts();
    expect(acctList.single.balance, '500.00');

    final recipient = await accounts.lookupAccount('100000000002');
    expect(recipient.recipientName, 'Bob Recipient');

    final transfer = await accounts.transfer(
      fromAccountId: created.id,
      toAccountNumber: '100000000002',
      amount: '100.00',
      reference: 'TR-1',
      description: 'Test transfer',
    );
    expect(transfer['status'], 'COMPLETED');

    final after = await accounts.fetchAccounts();
    expect(after.single.balance, '400.00');
    final tx = await accounts.fetchTransactions(created.id);
    expect(tx.items.any((t) => t.reference == 'TR-1-OUT'), isTrue);
  });
}

class _MockBankServer {
  _MockBankServer._(this._server);

  final HttpServer _server;
  String kycStatus = 'PENDING';
  String balance = '0.00';
  final List<Map<String, dynamic>> transactions = <Map<String, dynamic>>[];

  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  static Future<_MockBankServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final mock = _MockBankServer._(server);
    server.listen(mock._handle);
    return mock;
  }

  Future<void> close() => _server.close(force: true);

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    final method = request.method;
    final bodyBytes = await request.fold<List<int>>(
      <int>[],
      (p, e) => p..addAll(e),
    );
    final bodyText = utf8.decode(bodyBytes);
    final body = bodyText.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(bodyText) as Map<String, dynamic>;

    Map<String, dynamic> json(Map<String, dynamic> data, {int status = 200}) {
      request.response.statusCode = status;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(data));
      request.response.close();
      return data;
    }

    void jsonList(List<dynamic> data, {int status = 200}) {
      request.response.statusCode = status;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(data));
      request.response.close();
    }

    if (method == 'POST' && path == '/auth/register') {
      json({
        'id': 'u1',
        'email': body['email'],
        'full_name': body['full_name'],
        'kyc_status': 'UNVERIFIED',
        'is_active': true,
      }, status: 201);
      return;
    }
    if (method == 'POST' && path == '/auth/login') {
      json({
        'access_token': 'access-1',
        'refresh_token': 'refresh-1',
        'token_type': 'bearer',
        'expires_in': 900,
        'user': {
          'id': 'u1',
          'email': body['email'],
          'full_name': 'Alice User',
          'kyc_status': kycStatus,
          'is_active': true,
        },
      });
      return;
    }
    if (method == 'GET' && path == '/auth/me') {
      json({
        'id': 'u1',
        'email': 'alice@example.com',
        'full_name': 'Alice User',
        'kyc_status': kycStatus,
        'is_active': true,
      });
      return;
    }
    if (method == 'POST' && path == '/kyc/session') {
      json({
        'session_id': 'sess-1',
        'session_url': 'https://example.test/kyc',
        'provider_status': 'NOT_STARTED',
        'kyc_status': 'PENDING',
        'expires_at': null,
      }, status: 201);
      return;
    }
    if (method == 'GET' && path == '/kyc/session/sess-1') {
      json({
        'session_id': 'sess-1',
        'session_url': 'https://example.test/kyc',
        'provider_status': 'APPROVED',
        'kyc_status': kycStatus,
        'session_kind': 'user',
        'expires_at': null,
      });
      return;
    }
    if (method == 'GET' && path == '/accounts') {
      jsonList([
        {
          'id': 'a1',
          'user_id': 'u1',
          'account_number': '100000000001',
          'currency': 'PHP',
          'balance': balance,
          'status': 'active',
        },
      ]);
      return;
    }
    if (method == 'POST' && path == '/accounts') {
      json({
        'id': 'a1',
        'user_id': 'u1',
        'account_number': '100000000001',
        'currency': body['currency'],
        'balance': balance,
        'status': 'active',
      }, status: 201);
      return;
    }
    if (method == 'POST' && path == '/payments/checkout') {
      json({
        'account_id': body['account_id'],
        'checkout_session_id': 'cs_1',
        'checkout_url': 'https://checkout.example.test/cs_1',
        'reference_number': 'DEP-1',
        'amount': body['amount'],
        'currency': 'PHP',
        'provider_status': 'PENDING',
        'paid': false,
      }, status: 201);
      return;
    }
    if (method == 'GET' && path == '/api/accounts/lookup/100000000002') {
      json({
        'account_number': '100000000002',
        'recipient_name': 'Bob Recipient',
        'account_status': 'ACTIVE',
        'is_self': false,
      });
      return;
    }
    if (method == 'POST' && path == '/accounts/transfer') {
      balance = (double.parse(balance) - double.parse(body['amount'] as String))
          .toStringAsFixed(2);
      transactions.insert(0, {
        'id': 2,
        'reference': '${body['reference']}-OUT',
        'account_id': body['from_account_id'],
        'transaction_type': 'transfer',
        'status': 'completed',
        'amount': '-${body['amount']}',
        'balance_after': balance,
        'created_at': DateTime.now().toIso8601String(),
      });
      json({
        'reference': body['reference'],
        'from_account_id': body['from_account_id'],
        'to_account_id': 'a2',
        'amount': body['amount'],
        'from_balance': balance,
        'to_balance': '100.00',
        'status': 'COMPLETED',
      });
      return;
    }
    if (method == 'GET' && path == '/accounts/a1/transactions') {
      jsonList(transactions);
      return;
    }

    json({'detail': 'Not found'}, status: 404);
  }
}
