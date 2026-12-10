import 'package:flutter/material.dart';

import '../controllers/auth_controller.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import 'register_view.dart';
import 'widgets/decorative_icon.dart';
import 'widgets/form_accessibility.dart';
import 'widgets/legal_document_tile.dart';

class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    required this.authController,
    this.restoreSessionOnMount = false,
    this.legalUrlOpener,
  });

  final AuthController authController;
  final bool restoreSessionOnMount;
  final LegalUrlOpener? legalUrlOpener;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    if (widget.restoreSessionOnMount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.authController.restoreSession(
          reason: AppStrings.of(context).text('Unlock your bank session'),
        );
      });
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    await widget.authController.login(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppStrings.of(context).text;
    const largeTarget = Size(48, 48);

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.authController,
          builder: (context, _) {
            final auth = widget.authController;
            final isLoading =
                auth.isLoading ||
                (widget.restoreSessionOnMount && auth.needsSessionRestore);
            final error = auth.error;
            final passwordVisibilityLabel = text(
              _obscurePassword ? 'Show password' : 'Hide password',
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: AppTheme.silverFinish,
                      border: Border.all(color: AppTheme.line),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const DecorativeIcon(
                      Icons.account_balance_rounded,
                      color: AppTheme.ink,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    text('Welcome back'),
                    style: theme.textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    text(
                      'Sign in to manage your accounts, transfers, and identity verification.',
                    ),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: AppTheme.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 28),
                  if (error != null) ...<Widget>[
                    _LoginError(
                      message: text(error),
                      dismissLabel: text('Dismiss'),
                      onDismiss: auth.clearError,
                    ),
                    const SizedBox(height: 18),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: AutofillGroup(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const <String>[
                                  AutofillHints.email,
                                ],
                                decoration: InputDecoration(
                                  labelText: text('Email address'),
                                  hintText: text('you@example.com'),
                                  prefixIcon: const DecorativeIcon(
                                    Icons.mail_outline_rounded,
                                  ),
                                ),
                                onChanged: (_) =>
                                    widget.authController.clearError(),
                                validator: (value) {
                                  final email = value?.trim() ?? '';
                                  if (email.isEmpty) {
                                    return text('Enter your email address.');
                                  }
                                  if (!email.contains('@') ||
                                      !email.contains('.')) {
                                    return text('Enter a valid email address.');
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const <String>[
                                  AutofillHints.password,
                                ],
                                decoration: InputDecoration(
                                  labelText: text('Password'),
                                  prefixIcon: const DecorativeIcon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: Tooltip(
                                    message: passwordVisibilityLabel,
                                    excludeFromSemantics: true,
                                    child: IconButton(
                                      style: IconButton.styleFrom(
                                        minimumSize: largeTarget,
                                        visualDensity: VisualDensity.standard,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        semanticLabel: passwordVisibilityLabel,
                                      ),
                                    ),
                                  ),
                                ),
                                onChanged: (_) =>
                                    widget.authController.clearError(),
                                onFieldSubmitted: (_) {
                                  if (!isLoading) {
                                    _submit();
                                  }
                                },
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return text('Enter your password.');
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              Semantics(
                                button: true,
                                label: isLoading
                                    ? null
                                    : text('Sign in to your account'),
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    minimumSize: largeTarget,
                                    visualDensity: VisualDensity.standard,
                                  ),
                                  onPressed: isLoading ? null : _submit,
                                  child: isLoading
                                      ? FormLiveStatus(
                                          label: text('Signing in'),
                                          child: const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          ),
                                        )
                                      : Text(text('Sign in')),
                                ),
                              ),
                              if (auth.canUnlockWithBiometrics) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: largeTarget,
                                    visualDensity: VisualDensity.standard,
                                  ),
                                  onPressed: isLoading
                                      ? null
                                      : () {
                                          FocusScope.of(context).unfocus();
                                          auth.unlockWithBiometrics(
                                            reason: text(
                                              'Unlock your bank session',
                                            ),
                                          );
                                        },
                                  icon: const DecorativeIcon(Icons.fingerprint),
                                  label: Text(text('Unlock with biometrics')),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          text('New to ITE Bank?'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: largeTarget,
                            visualDensity: VisualDensity.standard,
                          ),
                          onPressed: isLoading
                              ? null
                              : () {
                                  auth.clearError();
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (context) => RegisterView(
                                        authController: auth,
                                        legalUrlOpener: widget.legalUrlOpener,
                                      ),
                                    ),
                                  );
                                },
                          child: Text(text('Create an account')),
                        ),
                      ],
                    ),
                  ),
                  LegalDocumentTile.privacy(opener: widget.legalUrlOpener),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const DecorativeIcon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: AppTheme.muted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          text('Secured by ITE 152.1 Bank'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LoginError extends StatelessWidget {
  const _LoginError({
    required this.message,
    required this.dismissLabel,
    required this.onDismiss,
  });

  final String message;
  final String dismissLabel;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppTheme.crimson.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.crimson.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const DecorativeIcon(
            Icons.error_outline_rounded,
            color: AppTheme.crimson,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: const TextStyle(
                  color: AppTheme.crimson,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          Tooltip(
            message: dismissLabel,
            excludeFromSemantics: true,
            child: IconButton(
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                visualDensity: VisualDensity.standard,
              ),
              onPressed: onDismiss,
              icon: Icon(
                Icons.close_rounded,
                color: AppTheme.crimson,
                semanticLabel: dismissLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
