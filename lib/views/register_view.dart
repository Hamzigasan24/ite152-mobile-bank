import 'package:flutter/material.dart';

import '../controllers/auth_controller.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import 'widgets/decorative_icon.dart';
import 'widgets/form_accessibility.dart';
import 'widgets/legal_document_tile.dart';

class RegisterView extends StatefulWidget {
  const RegisterView({
    super.key,
    required this.authController,
    this.legalUrlOpener,
  });

  final AuthController authController;
  final LegalUrlOpener? legalUrlOpener;

  @override
  State<RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<RegisterView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    final success = await widget.authController.register(
      fullName: _fullNameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (!mounted || !success) {
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.text('Create account')),
        leading: IconButton(
          tooltip: strings.text('Back to sign in'),
          style: formButtonStyle,
          onPressed: () => Navigator.of(context).pop(),
          icon: const DecorativeIcon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.authController,
          builder: (context, _) {
            final isLoading = widget.authController.isLoading;
            final error = widget.authController.error;

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      strings.text('Open your account'),
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.text(
                      'Create your ITE Bank profile in a few steps. You can verify your identity after signing in.',
                    ),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: AppTheme.muted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (error != null) ...<Widget>[
                    FormErrorBanner(
                      message: error,
                      onDismiss: widget.authController.clearError,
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
                                controller: _fullNameController,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const <String>[
                                  AutofillHints.name,
                                ],
                                decoration: InputDecoration(
                                  labelText: strings.text('Full name'),
                                  hintText: 'Juan Dela Cruz',
                                  prefixIcon: const DecorativeIcon(
                                    Icons.person_outline_rounded,
                                  ),
                                ),
                                onChanged: (_) =>
                                    widget.authController.clearError(),
                                validator: (value) {
                                  final name = value?.trim() ?? '';
                                  if (name.length < 2) {
                                    return strings.text(
                                      'Enter your full name.',
                                    );
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const <String>[
                                  AutofillHints.email,
                                ],
                                decoration: InputDecoration(
                                  labelText: strings.text('Email address'),
                                  hintText: 'you@example.com',
                                  prefixIcon: const DecorativeIcon(
                                    Icons.mail_outline_rounded,
                                  ),
                                ),
                                onChanged: (_) =>
                                    widget.authController.clearError(),
                                validator: (value) {
                                  final email = value?.trim() ?? '';
                                  if (email.isEmpty) {
                                    return strings.text(
                                      'Enter your email address.',
                                    );
                                  }
                                  if (!email.contains('@') ||
                                      !email.contains('.')) {
                                    return strings.text(
                                      'Enter a valid email address.',
                                    );
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.next,
                                autofillHints: const <String>[
                                  AutofillHints.newPassword,
                                ],
                                decoration: InputDecoration(
                                  labelText: strings.text('Password'),
                                  hintText: strings.text(
                                    'At least 8 characters',
                                  ),
                                  prefixIcon: const DecorativeIcon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: _PasswordVisibilityButton(
                                    obscure: _obscurePassword,
                                    tooltip: strings.text(
                                      _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                  ),
                                ),
                                onChanged: (_) =>
                                    widget.authController.clearError(),
                                validator: (value) {
                                  if (value == null || value.length < 8) {
                                    return strings.text(
                                      'Use at least 8 characters.',
                                    );
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _confirmPasswordController,
                                obscureText: _obscureConfirmPassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const <String>[
                                  AutofillHints.newPassword,
                                ],
                                decoration: InputDecoration(
                                  labelText: strings.text('Confirm password'),
                                  prefixIcon: const DecorativeIcon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: _PasswordVisibilityButton(
                                    obscure: _obscureConfirmPassword,
                                    tooltip: strings.text(
                                      _obscureConfirmPassword
                                          ? 'Show confirmation password'
                                          : 'Hide confirmation password',
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscureConfirmPassword =
                                            !_obscureConfirmPassword;
                                      });
                                    },
                                  ),
                                ),
                                onFieldSubmitted: (_) {
                                  if (!isLoading) {
                                    _submit();
                                  }
                                },
                                validator: (value) {
                                  if (value != _passwordController.text) {
                                    return strings.text(
                                      'Passwords do not match.',
                                    );
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),
                              Text(
                                strings.text(
                                  'By creating an account, you agree to the Terms of Service. Read the Privacy Policy to learn how we handle your data.',
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppTheme.muted,
                                ),
                              ),
                              LegalDocumentTile.terms(
                                opener: widget.legalUrlOpener,
                              ),
                              LegalDocumentTile.privacy(
                                opener: widget.legalUrlOpener,
                              ),
                              const SizedBox(height: 8),
                              FilledButton(
                                style: formButtonStyle,
                                onPressed: isLoading ? null : _submit,
                                child: isLoading
                                    ? FormLiveStatus(
                                        label: strings.text(
                                          'Creating account...',
                                        ),
                                        child: const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        ),
                                      )
                                    : Text(strings.text('Create account')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      style: formButtonStyle,
                      onPressed: isLoading
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(strings.text('I already have an account')),
                    ),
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

class _PasswordVisibilityButton extends StatelessWidget {
  const _PasswordVisibilityButton({
    required this.obscure,
    required this.tooltip,
    required this.onPressed,
  });

  final bool obscure;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    excludeFromSemantics: true,
    child: IconButton(
      style: formButtonStyle,
      visualDensity: VisualDensity.standard,
      onPressed: onPressed,
      icon: Icon(
        obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        semanticLabel: tooltip,
      ),
    ),
  );
}
