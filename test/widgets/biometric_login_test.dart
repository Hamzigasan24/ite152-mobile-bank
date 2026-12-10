import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/controllers/auth_controller.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/biometric_service.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/services/auth_api_service.dart';
import 'package:ite152_mobile/views/login_view.dart';

void main() {
  testWidgets(
    'cancelled startup leaves a labeled biometric retry and password form',
    (tester) async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(accessToken: 'access', refreshToken: 'refresh');
      await storage.writeBiometricUserId('u1');
      final client = ApiClient(
        tokenStorage: storage,
        baseUrl: 'https://bank.test',
        client: MockClient((request) async {
          expect(request.url.path, '/auth/me');
          expect(request.headers['authorization'], 'Bearer access');
          return http.Response(
            '{"id":"u1","email":"user@example.com","full_name":"Test User",'
            '"kyc_status":"VERIFIED","is_active":true}',
            200,
          );
        }),
      );
      addTearDown(client.dispose);
      var attempts = 0;
      final auth = AuthController(
        AuthApiService(client),
        tokenStorage: storage,
        biometricService: BiometricService(
          canCheck: () async => true,
          authenticate: (_) async => ++attempts > 1,
        ),
      );
      addTearDown(auth.dispose);
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: LoginView(authController: auth, restoreSessionOnMount: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(attempts, 1);
        expect(auth.isAuthenticated, isFalse);
        expect(find.byType(TextFormField), findsNWidgets(2));
        final passwordToggle = find.byTooltip('Show password');
        expect(
          tester.getSize(passwordToggle).shortestSide,
          greaterThanOrEqualTo(48),
        );
        expect(find.bySemanticsLabel('Show password'), findsOneWidget);
        final retry = find.ancestor(
          of: find.text('Unlock with biometrics'),
          matching: find.byWidgetPredicate(
            (widget) => widget is OutlinedButton,
          ),
        );
        await tester.ensureVisible(retry);
        await tester.pumpAndSettle();
        expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
        expect(find.bySemanticsLabel('Unlock with biometrics'), findsOneWidget);
        await tester.tap(retry);
        await tester.pumpAndSettle();
        expect(auth.isAuthenticated, isTrue);
      } finally {
        semantics.dispose();
      }
    },
  );
}
