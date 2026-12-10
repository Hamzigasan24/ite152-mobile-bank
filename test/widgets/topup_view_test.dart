import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/controllers/payment_controller.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/views/topup_view.dart';

import '../test_fakes.dart';

void main() {
  testWidgets('TopUpView validates amount and creates checkout', (tester) async {
    final accountService = FakeAccountApiService()
      ..accounts = [AccountModel(id: 'a1', userId: 'u1', accountNumber: '100000000001', currency: 'PHP', balance: '0.00', status: 'ACTIVE')];
    final accountController = AccountController(accountService);
    await accountController.loadDashboard();

    final paymentService = FakePaymentApiService();
    final paymentController = PaymentController(paymentService);
    Uri? launched;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TopUpView(
          accountController: accountController,
          paymentController: paymentController,
          isKycVerified: true,
          onOpenKyc: () {},
          onOpenOverview: () {},
          onPaymentPaid: () async {},
          launchUrlFn: (uri, {mode = LaunchMode.platformDefault}) async { launched = uri; return true; },
        ),
      ),
    ));

    await tester.tap(find.text('Continue to Xendit'));
    await tester.pump();
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '100.00');
    await tester.tap(find.text('Continue to Xendit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(paymentService.lastAccountId, 'a1');
    expect(paymentService.lastAmount, '100.00');
    expect(launched.toString(), 'https://checkout.example.test/cs_1');
  });
}
