import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/controllers/auth_controller.dart';
import 'package:ite152_mobile/controllers/kyc_controller.dart';
import 'package:ite152_mobile/controllers/payment_controller.dart';
import 'package:ite152_mobile/core/app_strings.dart';
import 'package:ite152_mobile/core/app_theme.dart';
import 'package:ite152_mobile/core/biometric_service.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/models/kyc_model.dart';
import 'package:ite152_mobile/models/topup_status_model.dart';
import 'package:ite152_mobile/models/transaction_model.dart';
import 'package:ite152_mobile/models/user_model.dart';
import 'package:ite152_mobile/views/dashboard_view.dart';
import 'package:ite152_mobile/views/kyc_view.dart';
import 'package:ite152_mobile/views/login_view.dart';
import 'package:ite152_mobile/views/register_view.dart';
import 'package:ite152_mobile/views/topup_view.dart';
import 'package:url_launcher/url_launcher.dart';

import 'test_fakes.dart';

void main() {
  for (final locale in [const Locale('en'), const Locale('fil')]) {
    final strings = AppStrings(locale);

    testWidgets('Login and registration targets (${locale.languageCode})', (
      tester,
    ) async {
      final semantics = await _testScreen(tester);
      try {
        final auth = AuthController(FakeAuthApiService());
        addTearDown(auth.dispose);
        await tester.pumpWidget(_app(locale, LoginView(authController: auth)));
        final showPassword = locale.languageCode == 'fil'
            ? 'Ipakita ang password'
            : 'Show password';
        _expectTargets(tester, [showPassword, strings.text('Privacy Policy')]);
        await tester.tap(find.bySemanticsLabel(showPassword));
        await tester.pump();
        _expectTargets(tester, [
          locale.languageCode == 'fil' ? 'Itago ang password' : 'Hide password',
        ]);

        await tester.pumpWidget(
          _app(locale, RegisterView(authController: auth)),
        );
        _expectTargets(tester, [
          locale.languageCode == 'fil'
              ? 'Bumalik sa pag-sign in'
              : 'Back to sign in',
          strings.text('Show confirmation password'),
          strings.text('Terms of Service'),
          strings.text('Privacy Policy'),
        ]);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets('Dashboard and settings targets (${locale.languageCode})', (
      tester,
    ) async {
      final semantics = await _testScreen(tester);
      try {
        final fixture = _BankFixture();
        addTearDown(fixture.dispose);
        await fixture.auth.login(
          email: 'demo@example.test',
          password: 'password',
        );
        await tester.pumpWidget(
          _app(
            locale,
            DashboardView(
              authController: fixture.auth,
              accountController: fixture.accounts,
              kycController: fixture.kyc,
              paymentController: fixture.payments,
              onLocaleChanged: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        _expectTargets(tester, [
          locale.languageCode == 'fil' ? 'Mga setting' : 'Settings',
          strings
              .text('Notifications, unread: {count}')
              .replaceFirst('{count}', '0'),
          strings
              .text('Account ending in {number}')
              .replaceFirst('{number}', '0042'),
          strings.text('Open an account'),
          strings.text('All statuses'),
          strings
              .text('Refund transaction {reference}')
              .replaceFirst('{reference}', 'TRF-1'),
        ]);

        await tester.tap(find.byTooltip(strings.text('Settings')));
        await tester.pumpAndSettle();
        _expectTargets(tester, [
          strings.text('Language'),
          strings.text('Terms of Service'),
        ]);

        final modal = find.bySemanticsLabel(strings.text('Terms of Service'));
        Navigator.of(tester.element(modal)).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(strings.text('Open an account')));
        await tester.pumpAndSettle();
        _expectTargets(tester, [
          strings.text('{currency} account').replaceFirst('{currency}', 'PHP'),
        ]);
      } finally {
        semantics.dispose();
      }
    });

    testWidgets(
      'Top-up targets and credit announcements (${locale.languageCode})',
      (tester) async {
        final semantics = await _testScreen(tester);
        try {
          final fixture = _BankFixture();
          addTearDown(fixture.dispose);
          await fixture.accounts.loadDashboard();
          await tester.pumpWidget(
            _app(
              locale,
              Scaffold(
                body: TopUpView(
                  accountController: fixture.accounts,
                  paymentController: fixture.payments,
                  isKycVerified: true,
                  onOpenKyc: () {},
                  onOpenOverview: () {},
                  onPaymentPaid: () async {},
                  launchUrlFn: (
                    uri, {
                    mode = LaunchMode.platformDefault,
                  }) async => true,
                ),
              ),
            ),
          );
          _expectTargets(tester, [strings.text('Continue to Xendit')]);

          await tester.enterText(find.byType(TextFormField).first, '50.00');
          await tester.tap(find.text(strings.text('Continue to Xendit')));
          await tester.pumpAndSettle();
          final checkout = fixture.payments.checkout!;
          _expectTargets(tester, [strings.text('Open Xendit checkout')]);

          final firstPoll = Completer<TopUpStatusModel>();
          fixture.paymentService.pendingTopupStatus = firstPoll.future;
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          await tester.pump();
          final pending = _liveNode(
            tester,
            locale.languageCode == 'fil'
                ? 'Sinusuri ang bayad'
                : 'Checking payment status',
          );
          firstPoll.complete(
            TopUpStatusModel(
              referenceNumber: checkout.referenceNumber,
              status: 'PENDING',
              transactionId: 12,
              amount: '50.00',
              credited: false,
              currentBalance: '0.00',
            ),
          );
          fixture.paymentService.pendingTopupStatus = null;
          await tester.pump();
          _liveNode(tester, strings.text('Waiting for payment confirmation'));
          _expectTargets(tester, [strings.text('Check Status Now')]);
          fixture.paymentService.topupStatus = TopUpStatusModel(
            referenceNumber: checkout.referenceNumber,
            status: 'COMPLETED',
            transactionId: 12,
            amount: '50.00',
            credited: true,
            currentBalance: '50.00',
          );
          await tester.tap(find.text(strings.text('Check Status Now')));
          await tester.pumpAndSettle();
          final credited = _liveNode(tester, strings.text('Credit confirmed'));
          expect(
            credited.id,
            pending.id,
            reason: 'Update the existing live region.',
          );
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('KYC refresh updates the existing live status in Filipino', (
    tester,
  ) async {
    final semantics = await _testScreen(tester);
    try {
      final locale = const Locale('fil');
      final strings = AppStrings(locale);
      final service = FakeKycApiService()
        ..status = const KycStatusModel(kycStatus: 'PENDING');
      final kyc = KycController(service);
      addTearDown(kyc.dispose);
      await kyc.loadStatus();
      await tester.pumpWidget(
        _app(
          locale,
          Scaffold(
            body: KycView(controller: kyc, onKycChanged: () async {}),
          ),
        ),
      );
      final pending = _liveNode(tester, 'Kalagayan: Nakabinbin');
      final response = Completer<KycStatusModel>();
      service.pendingStatus = response.future;
      await tester.tap(find.text(strings.text('Check verification status')));
      await tester.pump();
      expect(
        _liveNode(tester, 'Sinusuri ang kalagayan ng pagpapatunay').id,
        pending.id,
      );
      response.complete(const KycStatusModel(kycStatus: 'VERIFIED'));
      await tester.pumpAndSettle();
      final verified = _liveNode(
        tester,
        'Kalagayan: ${strings.status('VERIFIED')}',
      );
      expect(verified.id, pending.id);
      _expectTargets(tester, [strings.text('Refresh status')]);

      final retry = Completer<KycStatusModel>();
      service.pendingStatus = retry.future;
      await tester.tap(find.text(strings.text('Refresh status')));
      await tester.pump();
      _liveNode(tester, 'Sinusuri ang kalagayan ng pagpapatunay');
      retry.complete(const KycStatusModel(kycStatus: 'VERIFIED'));
      await tester.pumpAndSettle();
      expect(
        _liveNode(tester, 'Kalagayan: ${strings.status('VERIFIED')}').id,
        pending.id,
      );
    } finally {
      semantics.dispose();
    }
  });
}

Future<SemanticsHandle> _testScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(390, 1640));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  return tester.ensureSemantics();
}

Widget _app(Locale locale, Widget child) => MaterialApp(
  theme: AppTheme.light,
  locale: locale,
  supportedLocales: AppStrings.supportedLocales,
  localizationsDelegates: const [
    AppStrings.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

List<SemanticsNode> _nodes(WidgetTester tester) {
  final root = tester
      .binding
      .renderViews
      .single
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.flagsCollection.isHidden || node.isInvisible) return;
    if (!node.isMergedIntoParent) nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return nodes;
}

void _expectTargets(WidgetTester tester, List<String> labels) {
  final targets = _nodes(tester).where((node) {
    final data = node.getSemanticsData();
    return data.hasAction(SemanticsAction.tap) ||
        data.hasAction(SemanticsAction.longPress);
  }).toList();
  String name(SemanticsNode node) {
    final data = node.getSemanticsData();
    return data.label.trim().isEmpty ? data.tooltip.trim() : data.label.trim();
  }

  for (final label in labels) {
    expect(
      targets.map(name).any((item) => item.contains(label)),
      isTrue,
      reason:
          'Missing interactive label "$label": ${targets.map(name).toList()}',
    );
  }
  final problems = <String>[];
  for (final node in targets) {
    final label = name(node);
    if (label.isEmpty) problems.add('Unlabeled action: $node');
    if (node.rect.width < 48 || node.rect.height < 48) {
      problems.add('"$label" has target ${node.rect.size}: $node');
    }
  }
  expect(problems, isEmpty);
}

SemanticsNode _liveNode(WidgetTester tester, String label) {
  final matches = _nodes(tester).where(
    (node) =>
        node.flagsCollection.isLiveRegion &&
        node.getSemanticsData().label == label,
  );
  expect(
    matches,
    hasLength(1),
    reason: 'Expected exactly one live region for "$label"',
  );
  return matches.single;
}

class _BankFixture {
  final auth = AuthController(
    FakeAuthApiService()
      ..currentUser = const UserModel(
        id: 'u1',
        email: 'demo@example.test',
        fullName: 'Demo User',
        kycStatus: 'VERIFIED',
        isActive: true,
      ),
    biometricService: BiometricService(canCheck: () async => false),
  );
  final accounts = AccountController(
    FakeAccountApiService()
      ..accounts = const [
        AccountModel(
          id: 'a1',
          userId: 'u1',
          accountNumber: '100000000042',
          currency: 'PHP',
          balance: '500.00',
          status: 'ACTIVE',
        ),
      ]
      ..transactions = [
        TransactionModel.fromJson({
          'id': 3,
          'reference': 'TRF-1',
          'account_id': 'a1',
          'transaction_type': 'TRANSFER',
          'status': 'COMPLETED',
          'amount': '-25.00',
        }),
      ],
  );
  final kyc = KycController(
    FakeKycApiService()..status = const KycStatusModel(kycStatus: 'VERIFIED'),
  );
  final paymentService = FakePaymentApiService();
  late final payments = PaymentController(paymentService);

  void dispose() {
    auth.dispose();
    accounts.dispose();
    kyc.dispose();
    payments.dispose();
  }
}
