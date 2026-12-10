import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/controllers/auth_controller.dart';
import 'package:ite152_mobile/controllers/kyc_controller.dart';
import 'package:ite152_mobile/controllers/payment_controller.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/app_strings.dart';
import 'package:ite152_mobile/core/token_storage.dart';
import 'package:ite152_mobile/services/account_api_service.dart';
import 'package:ite152_mobile/services/auth_api_service.dart';
import 'package:ite152_mobile/services/kyc_api_service.dart';
import 'package:ite152_mobile/services/payment_api_service.dart';
import 'package:ite152_mobile/views/kyc_view.dart';
import 'package:ite152_mobile/views/register_view.dart';
import 'package:ite152_mobile/views/topup_view.dart';
import 'package:ite152_mobile/views/transfer_view.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  testWidgets('Registration distinguishes the confirmation password toggle', (
    tester,
  ) async {
    final controller = AuthController(AuthApiService(_client()));
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(home: RegisterView(authController: controller)),
    );

    final toggle = find.bySemanticsLabel('Show confirmation password');
    expect(toggle, findsOneWidget);
    _expectTouchTarget(tester, toggle);
    await tester.tap(toggle);
    await tester.pump();

    expect(find.bySemanticsLabel('Hide confirmation password'), findsOneWidget);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
  });

  testWidgets('Transfer announces the status after a recipient lookup', (
    tester,
  ) async {
    final controller = await _loadAccount();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _filipinoForm(
        TransferView(
          accountController: controller,
          isKycVerified: true,
          onOpenKyc: () {},
          onOpenOverview: () {},
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Account number ng tatanggap'),
      '100000000002',
    );
    final lookup = find.bySemanticsLabel('Hanapin ang account');
    _expectTouchTarget(tester, lookup);
    await tester.tap(lookup);
    await tester.pumpAndSettle();
    _expectLiveRegion(tester, 'Handa nang tumanggap');
  });

  testWidgets('Top-up checkout status is announced when created', (
    tester,
  ) async {
    final accounts = await _loadAccount();
    final payments = PaymentController(PaymentApiService(_client()));
    addTearDown(accounts.dispose);
    addTearDown(payments.dispose);
    await tester.pumpWidget(
      _filipinoForm(
        TopUpView(
          accountController: accounts,
          paymentController: payments,
          isKycVerified: true,
          onOpenKyc: () {},
          onOpenOverview: () {},
          onPaymentPaid: () async {},
          launchUrlFn: (uri, {mode = LaunchMode.platformDefault}) async => true,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Halaga (PHP)'),
      '100',
    );
    final continueToXendit = find.bySemanticsLabel('Magpatuloy sa Xendit');
    _expectTouchTarget(tester, continueToXendit);
    await tester.tap(continueToXendit);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('ref-1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    _expectLiveRegion(tester, RegExp(r'^Kalagayan: (?!Pending$|PENDING$).+'));
  });

  testWidgets(
    'KYC exposes the verification status separately from its action',
    (tester) async {
      final controller = KycController(KycApiService(_client()));
      addTearDown(controller.dispose);
      await controller.loadStatus();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KycView(controller: controller, onKycChanged: () async {}),
          ),
        ),
      );

      _expectLiveRegion(tester, 'Status: Verified');
      _expectTouchTarget(tester, find.bySemanticsLabel('Refresh status'));
    },
  );

  testWidgets(
    'Registration shows Filipino validation for an empty submission',
    (tester) async {
      final controller = AuthController(AuthApiService(_client()));
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _filipinoForm(RegisterView(authController: controller)),
      );

      final submit = find.widgetWithText(FilledButton, 'Gumawa ng account');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.text('Ilagay ang iyong buong pangalan.'), findsOneWidget);
    },
  );
}

Widget _filipinoForm(Widget form) => MaterialApp(
  locale: const Locale('fil'),
  supportedLocales: AppStrings.supportedLocales,
  localizationsDelegates: const [
    AppStrings.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: form is RegisterView ? form : Scaffold(body: form),
);

Future<AccountController> _loadAccount() async {
  final controller = AccountController(AccountApiService(_client()));
  await controller.loadDashboard();
  return controller;
}

ApiClient _client() => ApiClient(
  baseUrl: 'https://bank.example.test',
  tokenStorage: InMemoryTokenStorage(),
  client: MockClient((request) async {
    final Object data = switch (request.url.path) {
      '/accounts' => [
        {
          'id': 'a1',
          'user_id': 'u1',
          'account_number': '100000000001',
          'currency': 'PHP',
          'balance': '500.00',
          'status': 'ACTIVE',
        },
      ],
      '/api/accounts/lookup/100000000002' => {
        'account_number': '100000000002',
        'recipient_name': 'Recipient Name',
        'account_status': 'ACTIVE',
        'is_self': false,
      },
      '/payments/checkout' => {
        'account_id': 'a1',
        'checkout_session_id': 'cs_1',
        'checkout_url': 'https://checkout.example.test/cs_1',
        'reference_number': 'ref-1',
        'amount': '100.00',
        'currency': 'PHP',
        'provider_status': 'PENDING',
        'paid': false,
      },
      '/kyc/status' => {'kyc_status': 'VERIFIED'},
      _ => <Object>[],
    };
    return http.Response(jsonEncode(data), 200);
  }),
);

void _expectLiveRegion(WidgetTester tester, Pattern label) {
  final finder = find.bySemanticsLabel(label);
  expect(finder, findsOneWidget);
  expect(
    tester.getSemantics(finder).getSemanticsData().flagsCollection.isLiveRegion,
    isTrue,
  );
}

void _expectTouchTarget(WidgetTester tester, Finder finder) {
  final node = tester.getSemantics(finder);
  expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
  expect(node.rect.width, greaterThanOrEqualTo(48));
  expect(node.rect.height, greaterThanOrEqualTo(48));
}
