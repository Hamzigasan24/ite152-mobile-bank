import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/controllers/payment_controller.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/models/checkout_model.dart';
import 'package:ite152_mobile/models/topup_status_model.dart';
import 'package:ite152_mobile/views/topup_view.dart';

import '../test_fakes.dart';

void main() {
  testWidgets('resume does not confirm payment while the ledger is pending', (tester) async {
    final accountService = FakeAccountApiService()
      ..accounts = [AccountModel(id: 'a1', userId: 'u1', accountNumber: '100000000001', currency: 'PHP', balance: '0.00', status: 'ACTIVE')];
    final accountController = AccountController(accountService);
    await accountController.loadDashboard();

    final paymentService = FakePaymentApiService()
      ..checkout = CheckoutModel(accountId: 'a1', checkoutSessionId: 'cs_1', checkoutUrl: 'https://checkout.example.test/cs_1', referenceNumber: 'DEP-1', amount: '100.00', currency: 'PHP', providerStatus: 'PENDING', paid: false)
      ..topupStatus = TopUpStatusModel(referenceNumber: 'DEP-1', transactionId: 1, status: 'PENDING', amount: '100.00', credited: false, currentBalance: '0.00');
    final paymentController = PaymentController(paymentService);
    var refreshed = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TopUpView(
          accountController: accountController,
          paymentController: paymentController,
          isKycVerified: true,
          onOpenKyc: () {},
          onOpenOverview: () {},
          onPaymentPaid: () async { refreshed++; },
          launchUrlFn: (uri, {mode = LaunchMode.platformDefault}) async => true,
        ),
      ),
    ));

    await tester.enterText(find.byType(TextFormField).first, '100.00');
    await tester.tap(find.text('Continue to Xendit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Waiting for payment confirmation'), findsOneWidget);
    expect(refreshed, 0);
    expect(paymentController.depositStatus, 'PENDING');
    paymentController.cancelPolling();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('polling completes and refreshes balance/history when ledger completed', (tester) async {
    final accountService = FakeAccountApiService()
      ..accounts = [AccountModel(id: 'a1', userId: 'u1', accountNumber: '100000000001', currency: 'PHP', balance: '0.00', status: 'ACTIVE')];
    final accountController = AccountController(accountService);
    await accountController.loadDashboard();

    final paymentService = FakePaymentApiService()
      ..checkout = CheckoutModel(accountId: 'a1', checkoutSessionId: 'cs_1', checkoutUrl: 'https://checkout.example.test/cs_1', referenceNumber: 'DEP-1', amount: '100.00', currency: 'PHP', providerStatus: 'PENDING', paid: false)
      ..topupStatuses.addAll([
        TopUpStatusModel(referenceNumber: 'DEP-1', transactionId: 1, status: 'PENDING', amount: '100.00', credited: false, currentBalance: '0.00'),
        TopUpStatusModel(referenceNumber: 'DEP-1', transactionId: 1, status: 'COMPLETED', amount: '100.00', credited: true, currentBalance: '100.00'),
      ]);
    final paymentController = PaymentController(paymentService);
    var refreshed = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TopUpView(
          accountController: accountController,
          paymentController: paymentController,
          isKycVerified: true,
          onOpenKyc: () {},
          onOpenOverview: () {},
          onPaymentPaid: () async { refreshed++; },
          launchUrlFn: (uri, {mode = LaunchMode.platformDefault}) async => true,
        ),
      ),
    ));

    await tester.enterText(find.byType(TextFormField).first, '100.00');
    await tester.tap(find.text('Continue to Xendit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 100));

    expect(paymentController.depositStatus, 'COMPLETED');
    expect(refreshed, greaterThan(0));
    expect(find.text('Credit confirmed'), findsOneWidget);
    paymentController.cancelPolling();
  });
}
