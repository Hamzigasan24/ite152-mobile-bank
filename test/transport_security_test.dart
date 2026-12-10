import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/token_storage.dart';

void main() {
  test('API client rejects an HTTP override for a non-loopback host', () {
    expect(
      () => ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        baseUrl: 'http://bank.example.test',
      ),
      throwsStateError,
    );
  });

  test('iOS rejects an HTTP API URL even in debug', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(
      () => ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        baseUrl: 'http://127.0.0.1:8000',
      ),
      throwsStateError,
    );
  });

  test('iOS accepts an HTTPS sandbox API URL', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(
      () => ApiClient(
        tokenStorage: InMemoryTokenStorage(),
        baseUrl: 'https://bank.example.test',
      ),
      returnsNormally,
    );
  });

  test('API requests disable redirects, including to HTTP', () async {
    final api = ApiClient(
      tokenStorage: InMemoryTokenStorage(),
      baseUrl: 'https://bank.example.test',
      client: MockClient((request) async {
        expect(request.followRedirects, isFalse);
        return http.Response(
          '',
          302,
          headers: {'location': 'http://bank.example.test/accounts'},
        );
      }),
    );
    addTearDown(api.dispose);

    await expectLater(
      api.get('/accounts'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 302)),
    );
  });
}
