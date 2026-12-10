import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/controllers/account_controller.dart';
import 'package:ite152_mobile/models/account_model.dart';
import 'package:ite152_mobile/views/transfer_view.dart';

import '../test_fakes.dart';

void main() {
  testWidgets('TransferView looks up recipient and submits transfer', (tester) async {
    final service = FakeAccountApiService()
      ..accounts = [AccountModel(id: 'a1', userId: 'u1', accountNumber: '100000000001', currency: 'PHP', balance: '500.00', status: 'ACTIVE')]
      ..transferResult = {'reference': 'TR-1', 'amount': '25.00'};
    final controller = AccountController(service);
    await controller.loadDashboard();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TransferView(
          accountController: controller,
          isKycVerified: true,
          onOpenKyc: () {},
          onOpenOverview: () {},
        ),
      ),
    ));

    await tester.enterText(find.widgetWithText(TextFormField, 'Recipient account number').first, '100000000002');
    await tester.tap(find.text('Lookup account'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Recipient Name'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Amount (PHP)'), '25.00');
    await tester.ensureVisible(find.text('Send transfer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send transfer'), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.lastTransferBody?['from_account_id'], 'a1');
    expect(service.lastTransferBody?['to_account_number'], '100000000002');
    expect(service.lastTransferBody?['amount'], '25.00');
    expect(find.text('Transfer completed.'), findsOneWidget);
  });
}
