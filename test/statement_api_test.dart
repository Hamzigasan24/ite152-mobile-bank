import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/models/statement_format.dart';
import 'package:ite152_mobile/services/account_api_service.dart';

void main() {
  test(
    'PDF export refreshes authorization and returns the original bytes',
    () async {
      final pdf = [0x25, 0x50, 0x44, 0x46, 0xff, 0x00];
      final requests = <String>[];
      final tokens = InMemoryTokenStorage();
      final api = ApiClient(
        tokenStorage: tokens,
        client: MockClient((request) async {
          final auth = request.headers['Authorization'];
          requests.add('${request.method} ${request.url.path} $auth');
          if (request.url.path == '/auth/refresh') {
            expect(jsonDecode(request.body), {'refresh_token': 'refresh-old'});
            return http.Response(
              '{"access_token":"new","refresh_token":"refresh-new"}',
              200,
            );
          }
          expect(request.url.queryParameters, {
            'account_id': 'explicit-account',
            'format': 'pdf',
            'start_date': '2026-04-01T00:00:00.000Z',
            'end_date': '2026-04-02T23:59:59.999999Z',
          });
          expect(request.headers['Accept'], 'application/pdf');
          if (auth == 'Bearer old') {
            return http.Response('{"detail":"Expired"}', 401);
          }
          return http.Response.bytes(
            pdf,
            200,
            headers: {'content-type': 'application/pdf'},
          );
        }),
      );
      addTearDown(api.dispose);
      await api.setTokens(accessToken: 'old', refreshToken: 'refresh-old');
      final controller = AccountController(AccountApiService(api));
      addTearDown(controller.dispose);

      final result = await controller.exportStatementBytes(
        'explicit-account',
        format: StatementFormat.pdf,
        startDate: DateTime.utc(2026, 4, 1),
        endDate: DateTime.utc(2026, 4, 2, 23, 59, 59, 999, 999),
      );

      expect(result, pdf);
      expect(requests, [
        'GET /api/transactions/export Bearer old',
        'POST /auth/refresh null',
        'GET /api/transactions/export Bearer new',
      ]);
      expect(await tokens.readRefreshToken(), 'refresh-new');
    },
  );

  test(
    'JSON export preserves whitespace and Unicode; dates are optional',
    () async {
      const json = '{ "entries": [ {"description": "Bayad ₱"} ] }\n';
      final api = ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        client: MockClient((request) async {
          expect(request.url.queryParameters, {
            'account_id': 'a',
            'format': 'json',
          });
          return http.Response.bytes(
            utf8.encode(json),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(api.dispose);
      final result = await AccountApiService(api)
          .exportStatementBytes('a', format: StatementFormat.json);
      expect(result, utf8.encode(json));
    },
  );

  test(
    'raw export surfaces structured API errors rather than file bytes',
    () async {
      final api = ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        client: MockClient(
          (_) async => http.Response('{"detail":"Account not found"}', 404),
        ),
      );
      addTearDown(api.dispose);

      await expectLater(
        AccountApiService(api)
            .exportStatementBytes('missing', format: StatementFormat.csv),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 404)
              .having((e) => e.message, 'message', 'Account not found'),
        ),
      );
    },
  );
}
