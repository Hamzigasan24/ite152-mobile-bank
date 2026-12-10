import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/controllers/auth_controller.dart';
import 'package:ite152_mobile/controllers/kyc_controller.dart';
import 'package:ite152_mobile/controllers/payment_controller.dart';
import 'package:ite152_mobile/core/biometric_service.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/main.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/models/user_model.dart';
import 'package:ite152_mobile/views/login_view.dart';
import 'package:ite152_mobile/views/statement_export_view.dart';

import '../test_fakes.dart';

void main() {
  testWidgets(
    'settings switches locale, persists opt-in, and opens statement export',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      try {
        final storage = InMemoryTokenStorage();
        final opened = <Uri>[];
        var prompts = 0;
        final auth = AuthController(
          FakeAuthApiService()
            ..currentUser = const UserModel(
              id: 'u1',
              email: 'demo@example.test',
              fullName: 'Demo User',
              kycStatus: 'VERIFIED',
              isActive: true,
            ),
          tokenStorage: storage,
          biometricService: BiometricService(
            canCheck: () async => true,
            authenticate: (_) async {
              prompts++;
              return true;
            },
          ),
        );
        final accounts = AccountController(
          FakeAccountApiService()
            ..accounts = [
              const AccountModel(
                id: 'a1',
                userId: 'u1',
                accountNumber: '100000000042',
                currency: 'PHP',
                balance: '25.00',
                status: 'ACTIVE',
              ),
            ],
        );
        final kyc = KycController(FakeKycApiService());
        final payments = PaymentController(FakePaymentApiService());
        addTearDown(auth.dispose);
        addTearDown(accounts.dispose);
        addTearDown(kyc.dispose);
        addTearDown(payments.dispose);
        await auth.login(email: 'demo@example.test', password: 'test-password');
        await tester.pumpWidget(
          BankApp(
            authController: auth,
            accountController: accounts,
            kycController: kyc,
            paymentController: payments,
            legalUrlOpener: (url) async {
              opened.add(url);
              return true;
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Overview'), findsOneWidget);
        expect(
          find.bySemanticsLabel(
            RegExp('Account ending in 0042.*Available balance'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        final terms = find.bySemanticsLabel('Terms of Service');
        expect(terms, findsOneWidget);
        expect(tester.getSize(terms).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(terms).width, greaterThanOrEqualTo(48));
        await tester.tap(terms);
        await tester.pumpAndSettle();
        expect(opened, [Uri.parse('http://10.0.2.2:8000/terms')]);
        await tester.tap(find.text('Biometric unlock'));
        await tester.pumpAndSettle();
        expect(await storage.readBiometricUserId(), 'u1');
        expect(prompts, 1);

        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Filipino').last);
        await tester.pumpAndSettle();
        expect(find.text('Wika'), findsOneWidget);
        expect(find.bySemanticsLabel('Patakaran sa Privacy'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Mga Tuntunin ng Serbisyo'),
          findsOneWidget,
        );
        Navigator.of(tester.element(find.text('Wika'))).pop();
        await tester.pumpAndSettle();
        expect(find.text('Pangkalahatang-ideya'), findsOneWidget);
        final export = find.widgetWithText(
          OutlinedButton,
          'I-export ang statement',
        );
        await tester.ensureVisible(export);
        expect(tester.getSize(export).height, greaterThanOrEqualTo(48));
        await tester.tap(export);
        await tester.pumpAndSettle();
        expect(find.byType(StatementExportView), findsOneWidget);
        expect(find.text('Saklaw ng petsa'), findsOneWidget);

        // The login page shares the same locale when the session ends.
        Navigator.of(tester.element(find.byType(StatementExportView))).pop();
        await tester.pumpAndSettle();
        await auth.logout();
        await tester.pumpAndSettle();
        expect(find.byType(LoginView), findsOneWidget);
        expect(find.text('Maligayang pagbabalik'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );
}
