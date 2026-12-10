import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ite152_mobile/controllers/kyc_controller.dart';
import 'package:ite152_mobile/models/kyc_model.dart';
import 'package:ite152_mobile/views/kyc_view.dart';

import '../test_fakes.dart';

void main() {
  testWidgets('KycView shows status and starts verification', (tester) async {
    final service = FakeKycApiService()
      ..status = KycStatusModel(kycStatus: 'UNVERIFIED')
      ..session = KycSessionModel(sessionId: 'sess-1', sessionUrl: 'https://example.test/kyc', providerStatus: 'NOT_STARTED', kycStatus: 'PENDING');
    final controller = KycController(service);
    await controller.loadStatus();
    var changed = 0;
    Uri? launched;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: KycView(
          controller: controller,
          onKycChanged: () async { changed++; },
          launchUrlFn: (uri, {mode = LaunchMode.platformDefault}) async { launched = uri; return true; },
        ),
      ),
    ));

    expect(find.text('UNVERIFIED'), findsOneWidget);
    await tester.tap(find.text('Start verification'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.startCalls, 1);
    expect(changed, greaterThan(0));
    expect(launched.toString(), 'https://example.test/kyc');
  });

  testWidgets('KycView refreshes pending session', (tester) async {
    final service = FakeKycApiService()
      ..status = KycStatusModel(kycStatus: 'PENDING')
      ..session = KycSessionModel(sessionId: 'sess-1', sessionUrl: 'https://example.test/kyc', providerStatus: 'IN_PROGRESS', kycStatus: 'PENDING');
    final controller = KycController(service);
    await controller.loadStatus();
    await controller.startVerification();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: KycView(controller: controller, onKycChanged: () async {}, launchUrlFn: (uri, {mode = LaunchMode.platformDefault}) async => true)),
    ));

    expect(find.text('Check verification status'), findsOneWidget);
    service.session = KycSessionModel(sessionId: 'sess-1', sessionUrl: 'https://example.test/kyc', providerStatus: 'APPROVED', kycStatus: 'VERIFIED');
    await tester.tap(find.text('Check verification status'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(controller.isVerified, isTrue);
  });
}
