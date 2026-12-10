import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/controllers/auth_controller.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/biometric_service.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/services/auth_api_service.dart';

void main() {
  test('startup sends nothing until biometric success', () async {
    final promptShown = Completer<void>();
    final answer = Completer<bool>();
    final app = _AuthFixture(
      prompt: (_) {
        promptShown.complete();
        return answer.future;
      },
    );
    await app.seed();

    final startup = app.auth.restoreSession();
    await promptShown.future;
    await app.auth.refreshUser();
    expect(app.requests, isEmpty);
    expect(app.client.hasToken, isFalse);
    expect(app.auth.isAuthenticated, isFalse);

    answer.complete(true);
    await startup;
    expect(app.requests, ['/auth/me']);
    expect(app.auth.user?.id, 'u1');
  });

  test('biometrics can restore a refresh-only stored session', () async {
    var prompts = 0;
    final app = _AuthFixture(
      prompt: (_) async {
        prompts++;
        return true;
      },
    )
      ..meStatus = 401
      ..allowRefreshOnly = true;
    await app.seed();
    await app.storage.saveTokens(
      accessToken: '',
      refreshToken: 'saved-refresh',
    );

    await app.auth.restoreSession();

    expect(prompts, 1);
    expect(app.requests, ['/auth/me', '/auth/refresh', '/auth/me']);
    expect(app.auth.user?.id, 'u1');
  });

  test(
    'failed prompt and password leave the biometric session retryable',
    () async {
      var accepted = false;
      final app = _AuthFixture(prompt: (_) async => accepted)
        ..rejectLogin = true;
      await app.seed();

      await app.auth.restoreSession();
      expect(app.requests, isEmpty);
      expect(app.auth.canUnlockWithBiometrics, isTrue);
      expect(
        await app.auth.login(email: 'user@example.com', password: 'bad'),
        isFalse,
      );
      expect(app.auth.canUnlockWithBiometrics, isTrue);
      expect(await app.storage.readAccessToken(), 'saved-access');

      accepted = true;
      expect(await app.auth.unlockWithBiometrics(), isTrue);
      expect(app.requests, ['/auth/login', '/auth/me']);
    },
  );

  test(
    'unavailable biometrics allows an unauthenticated password login',
    () async {
      final app = _AuthFixture(
        canCheck: () async => false,
        prompt: (_) async {
          fail('Should not prompt when biometrics are unavailable');
        },
      );
      await app.seed();

      await app.auth.restoreSession();
      expect(app.requests, isEmpty);
      expect(app.auth.canUnlockWithBiometrics, isFalse);
      expect(
        await app.auth.login(email: 'user@example.com', password: 'good'),
        isTrue,
      );
      expect(app.requests, ['/auth/login']);
    },
  );

  test('disabled biometrics retains normal session restore', () async {
    final app = _AuthFixture(
      prompt: (_) async {
        fail('Should not prompt before the user opts in');
      },
    );
    await app.seed(enabled: false);

    await app.auth.restoreSession();
    expect(app.auth.isAuthenticated, isTrue);
    expect(app.requests, ['/auth/me']);
  });

  test(
    'password login keeps the previous session when profile lookup fails',
    () async {
      var accepted = false;
      final app = _AuthFixture(prompt: (_) async => accepted)
        ..omitLoginUser = true
        ..newUserStatus = 503;
      await app.seed();
      await app.auth.restoreSession();

      expect(
        await app.auth.login(email: 'user@example.com', password: 'good'),
        isFalse,
      );
      expect(app.client.hasToken, isFalse);
      expect(await app.storage.readAccessToken(), 'saved-access');

      accepted = true;
      expect(await app.auth.unlockWithBiometrics(), isTrue);
      expect(app.requests, ['/auth/login', '/auth/me', '/auth/me']);
    },
  );

  test(
    'temporary refresh failure preserves the locked session for retry',
    () async {
      final app = _AuthFixture()
        ..meStatus = 401
        ..refreshStatus = 503;
      await app.seed();

      await app.auth.restoreSession();
      expect(app.auth.canUnlockWithBiometrics, isTrue);
      expect(app.client.hasToken, isFalse);
      expect(await app.storage.readRefreshToken(), 'saved-refresh');

      app.refreshStatus = 200;
      expect(await app.auth.unlockWithBiometrics(), isTrue);
      expect(app.auth.user?.id, 'u1');
      expect(await app.storage.readAccessToken(), 'new-access');
    },
  );

  test(
    'rejected refresh expires the session and removes the retry action',
    () async {
      final app = _AuthFixture()
        ..meStatus = 401
        ..refreshStatus = 401;
      await app.seed();

      await app.auth.restoreSession();
      expect(app.auth.isAuthenticated, isFalse);
      expect(app.auth.canUnlockWithBiometrics, isFalse);
      expect(app.auth.error, contains('expired'));
      expect(app.client.hasToken, isFalse);
      expect(await app.storage.readRefreshToken(), isNull);
    },
  );

  test(
    'opt-in requires confirmation and disabling persists without a prompt',
    () async {
      var accepted = false;
      final app = _AuthFixture(prompt: (_) async => accepted);
      await app.auth.login(email: 'user@example.com', password: 'good');
      expect(app.auth.biometricAvailable, isTrue);
      expect(await app.auth.setBiometricEnabled(true), isFalse);
      expect(await app.storage.readBiometricUserId(), isNull);

      accepted = true;
      expect(await app.auth.setBiometricEnabled(true), isTrue);
      expect(app.auth.biometricEnabled, isTrue);
      expect(await app.storage.readBiometricUserId(), 'u1');

      accepted = false;
      expect(await app.auth.setBiometricEnabled(false), isTrue);
      expect(app.auth.biometricEnabled, isFalse);
      expect(await app.storage.readBiometricUserId(), isNull);
    },
  );

  test(
    'password sign-in as a different user does not inherit opt-in',
    () async {
      final app = _AuthFixture(prompt: (_) async => false)..userId = 'u2';
      await app.seed();
      await app.auth.restoreSession();

      expect(
        await app.auth.login(email: 'other@example.com', password: 'good'),
        isTrue,
      );
      expect(app.auth.biometricEnabled, isFalse);
      expect(await app.storage.readBiometricUserId(), isNull);
    },
  );

  test(
    'restart after logging out does not prompt with no stored session',
    () async {
      var prompts = 0;
      final app = _AuthFixture(
        prompt: (_) async {
          prompts++;
          return true;
        },
      );
      await app.seed();
      await app.auth.restoreSession();
      await app.auth.logout();

      final restarted = _AuthFixture(
        storage: app.storage,
        prompt: (_) async {
          prompts++;
          return true;
        },
      );
      await restarted.auth.restoreSession();
      expect(prompts, 1);
      expect(restarted.auth.isAuthenticated, isFalse);
      expect(restarted.auth.canUnlockWithBiometrics, isFalse);
      expect(restarted.requests, isEmpty);
      expect(await app.storage.readAccessToken(), isNull);
      expect(await app.storage.readRefreshToken(), isNull);
    },
  );
}

class _AuthFixture {
  _AuthFixture({
    InMemoryTokenStorage? storage,
    Future<bool> Function()? canCheck,
    Future<bool> Function(String)? prompt,
  }) : storage = storage ?? InMemoryTokenStorage() {
    client = ApiClient(
      tokenStorage: this.storage,
      baseUrl: 'https://bank.test',
      client: MockClient(_request),
    );
    auth = AuthController(
      AuthApiService(client),
      tokenStorage: this.storage,
      biometricService: BiometricService(
        canCheck: canCheck ?? () async => true,
        authenticate: prompt ?? (_) async => true,
      ),
    );
    client.onUnauthorized = auth.handleSessionExpired;
    addTearDown(client.dispose);
    addTearDown(auth.dispose);
  }

  late final ApiClient client;
  late final AuthController auth;
  final InMemoryTokenStorage storage;
  final requests = <String>[];
  bool rejectLogin = false;
  bool omitLoginUser = false;
  int meStatus = 200;
  int newUserStatus = 200;
  int refreshStatus = 200;
  bool allowRefreshOnly = false;
  String userId = 'u1';

  Future<void> seed({bool enabled = true}) async {
    await storage.saveTokens(
      accessToken: 'saved-access',
      refreshToken: 'saved-refresh',
    );
    if (enabled) await storage.writeBiometricUserId('u1');
  }

  Future<http.Response> _request(http.Request request) async {
    final path = request.url.path;
    requests.add(path);
    final user = {
      'id': userId,
      'email': 'user@example.com',
      'full_name': 'Test User',
      'kyc_status': 'VERIFIED',
      'is_active': true,
    };
    final tokens = {
      'access_token': 'new-access',
      'refresh_token': 'new-refresh',
    };
    switch (path) {
      case '/auth/me':
        final bearer = request.headers['authorization'];
        expect(
          bearer,
          anyOf([
            'Bearer saved-access',
            'Bearer new-access',
            if (allowRefreshOnly) isNull,
          ]),
        );
        final status = bearer == 'Bearer new-access' ? newUserStatus : meStatus;
        return http.Response(status == 200 ? jsonEncode(user) : '{}', status);
      case '/auth/refresh':
        expect(request.headers['authorization'], isNull);
        expect(jsonDecode(request.body), {'refresh_token': 'saved-refresh'});
        return http.Response(jsonEncode(tokens), refreshStatus);
      case '/auth/login':
        expect(request.headers['authorization'], isNull);
        return rejectLogin
            ? http.Response('{"detail":"Invalid email or password"}', 401)
            : http.Response(
                jsonEncode({...tokens, if (!omitLoginUser) 'user': user}),
                200,
              );
      case '/auth/logout':
        expect(jsonDecode(request.body), {'refresh_token': 'saved-refresh'});
        return http.Response('', 204);
      default:
        fail('Unexpected request: $path');
    }
  }
}
