import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'controllers/account_controller.dart';
import 'controllers/auth_controller.dart';
import 'controllers/kyc_controller.dart';
import 'controllers/payment_controller.dart';
import 'core/api_client.dart';
import 'core/app_config.dart';
import 'core/app_strings.dart';
import 'core/app_theme.dart';
import 'core/token_storage.dart';
import 'services/account_api_service.dart';
import 'services/auth_api_service.dart';
import 'services/kyc_api_service.dart';
import 'services/payment_api_service.dart';
import 'views/dashboard_view.dart';
import 'views/login_view.dart';
import 'views/widgets/legal_document_tile.dart';

Future<void> main() async {
  AppConfig.validateBaseUrl();
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = TokenStorage();
  final apiClient = ApiClient(tokenStorage: tokenStorage);

  final authController = AuthController(
    AuthApiService(apiClient),
    tokenStorage: tokenStorage,
  );
  apiClient.onUnauthorized = authController.handleSessionExpired;

  final kycController = KycController(KycApiService(apiClient));
  final accountController = AccountController(AccountApiService(apiClient));
  final paymentController = PaymentController(PaymentApiService(apiClient));

  runApp(
    BankApp(
      authController: authController,
      accountController: accountController,
      kycController: kycController,
      paymentController: paymentController,
    ),
  );
}

class BankApp extends StatefulWidget {
  const BankApp({
    super.key,
    required this.authController,
    required this.accountController,
    required this.kycController,
    required this.paymentController,
    this.legalUrlOpener,
  });

  final AuthController authController;
  final AccountController accountController;
  final KycController kycController;
  final PaymentController paymentController;
  final LegalUrlOpener? legalUrlOpener;

  @override
  State<BankApp> createState() => _BankAppState();
}

class _BankAppState extends State<BankApp> {
  Locale? _locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: _locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: const [
        AppStrings.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: _AuthGate(
        authController: widget.authController,
        accountController: widget.accountController,
        kycController: widget.kycController,
        paymentController: widget.paymentController,
        legalUrlOpener: widget.legalUrlOpener,
        onLocaleChanged: (locale) => setState(() => _locale = locale),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate({
    required this.authController,
    required this.accountController,
    required this.kycController,
    required this.paymentController,
    required this.onLocaleChanged,
    required this.legalUrlOpener,
  });

  final AuthController authController;
  final AccountController accountController;
  final KycController kycController;
  final PaymentController paymentController;
  final ValueChanged<Locale> onLocaleChanged;
  final LegalUrlOpener? legalUrlOpener;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        if (!authController.isAuthenticated) {
          return LoginView(
            authController: authController,
            restoreSessionOnMount: true,
            legalUrlOpener: legalUrlOpener,
          );
        }
        return DashboardView(
          authController: authController,
          accountController: accountController,
          kycController: kycController,
          paymentController: paymentController,
          onLocaleChanged: onLocaleChanged,
          legalUrlOpener: legalUrlOpener,
        );
      },
    );
  }
}
