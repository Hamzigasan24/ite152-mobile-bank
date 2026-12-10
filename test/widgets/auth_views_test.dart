import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ite152_mobile/controllers/auth_controller.dart';
import 'package:ite152_mobile/core/api_client.dart';
import 'package:ite152_mobile/core/biometric_service.dart';
import 'package:ite152_mobile/models/user_model.dart';
import 'package:ite152_mobile/views/login_view.dart';
import 'package:ite152_mobile/views/register_view.dart';

import '../test_fakes.dart';

void main() {
  testWidgets('LoginView exposes an accessible Privacy Policy link', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = AuthController(FakeAuthApiService());
    addTearDown(controller.dispose);
    final opened = <Uri>[];

    await tester.pumpWidget(
      MaterialApp(
        home: LoginView(
          authController: controller,
          legalUrlOpener: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      ),
    );

    final link = find.bySemanticsLabel('Privacy Policy');
    expect(link, findsOneWidget);
    expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(link).width, greaterThanOrEqualTo(48));
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse('http://10.0.2.2:8000/privacy-policy')]);
  });

  testWidgets('LoginView validates and shows error on failed login', (
    tester,
  ) async {
    final service = FakeAuthApiService()
      ..loginError = const ApiException('Invalid email or password');
    final controller = AuthController(service);

    await tester.pumpWidget(
      MaterialApp(home: LoginView(authController: controller)),
    );

    await tester.tap(find.text('Sign in'));
    await tester.pump();
    expect(find.text('Enter your email address.'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'badpass');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.lastEmail, 'user@example.com');
    expect(find.text('Invalid email or password'), findsOneWidget);
  });

  testWidgets('LoginView submits valid credentials', (tester) async {
    final service = FakeAuthApiService()
      ..currentUser = UserModel(
        id: 'u1',
        email: 'user@example.com',
        fullName: 'Test User',
        kycStatus: 'VERIFIED',
        isActive: true,
      );
    final controller = AuthController(
      service,
      biometricService: BiometricService(canCheck: () async => false),
    );

    await tester.pumpWidget(
      MaterialApp(home: LoginView(authController: controller)),
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Secur3Pass!');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.lastPassword, 'Secur3Pass!');
    expect(controller.isAuthenticated, isTrue);
  });

  testWidgets('RegisterView exposes Terms of Service and Privacy Policy', (
    tester,
  ) async {
    final controller = AuthController(FakeAuthApiService());
    addTearDown(controller.dispose);
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterView(
          authController: controller,
          legalUrlOpener: (url) async {
            opened.add(url);
            return true;
          },
        ),
      ),
    );

    for (final label in ['Terms of Service', 'Privacy Policy']) {
      final link = find.bySemanticsLabel(label);
      expect(link, findsOneWidget);
      await tester.ensureVisible(link);
      expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(link).width, greaterThanOrEqualTo(48));
      await tester.tap(link);
      await tester.pumpAndSettle();
    }
    expect(opened, [
      Uri.parse('http://10.0.2.2:8000/terms'),
      Uri.parse('http://10.0.2.2:8000/privacy-policy'),
    ]);
  });

  testWidgets('RegisterView validates and surfaces duplicate-email error', (
    tester,
  ) async {
    final service = FakeAuthApiService()
      ..registerError = const ApiException('Email is already registered');
    final controller = AuthController(service);

    await tester.pumpWidget(
      MaterialApp(home: RegisterView(authController: controller)),
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();
    expect(find.text('Enter your full name.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Test User');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'Secur3Pass!');
    await tester.enterText(find.byType(TextFormField).at(3), 'Secur3Pass!');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(service.lastFullName, 'Test User');
    expect(find.text('Email is already registered'), findsOneWidget);
  });
}
