import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/account_controller.dart';
import '../controllers/payment_controller.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/account_model.dart';
import '../models/checkout_model.dart';
import 'widgets/decorative_icon.dart';
import 'widgets/form_accessibility.dart';

typedef TopUpUrlLauncher = Future<bool> Function(Uri uri, {LaunchMode mode});

class TopUpView extends StatefulWidget {
  const TopUpView({
    super.key,
    required this.accountController,
    required this.paymentController,
    required this.isKycVerified,
    required this.onOpenKyc,
    required this.onOpenOverview,
    required this.onPaymentPaid,
    this.launchUrlFn = launchUrl,
  });

  final AccountController accountController;
  final PaymentController paymentController;
  final bool isKycVerified;
  final VoidCallback onOpenKyc;
  final VoidCallback onOpenOverview;
  final Future<void> Function() onPaymentPaid;
  final TopUpUrlLauncher launchUrlFn;

  @override
  State<TopUpView> createState() => _TopUpViewState();
}

class _TopUpViewState extends State<TopUpView> with WidgetsBindingObserver {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  String? _selectedAccountId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final ref = widget.paymentController.activeDepositReference;
    if (ref == null || widget.paymentController.isPollingDeposit) return;
    unawaited(
      widget.paymentController.pollDepositUntilSettled(
        ref,
        onSettled: () async {
          await widget.onPaymentPaid();
        },
      ),
    );
  }

  Future<void> _createCheckout(AccountModel account) async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();

    final rawAmount = _amountController.text.trim();
    final amount = double.tryParse(rawAmount)?.toStringAsFixed(2) ?? rawAmount;
    final success = await widget.paymentController.createCheckout(
      account: account,
      amount: amount,
      description: _descriptionController.text,
    );
    if (!mounted || !success) {
      return;
    }
    final url = widget.paymentController.checkout?.checkoutUrl ?? '';
    await _launchUrl(url);
  }

  Future<void> _refreshCheckout() async {
    final checkout = await widget.paymentController.refreshCheckout();
    if (!mounted || checkout == null) {
      return;
    }

    if (checkout.isPaid) {
      final ref = widget.paymentController.activeDepositReference;
      if (ref != null && !widget.paymentController.isPollingDeposit) {
        await widget.paymentController.pollDepositUntilSettled(
          ref,
          onSettled: widget.onPaymentPaid,
        );
      }
      return;
    }

    final strings = AppStrings.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          strings
              .text('Checkout status: {status}')
              .replaceFirst(
                '{status}',
                strings.status(checkout.providerStatus),
              ),
        ),
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      if (mounted) {
        _showMessage('The checkout link is not available.');
      }
      return;
    }

    try {
      final launched = await widget.launchUrlFn(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted || launched) {
        return;
      }
      _showMessage('Unable to open the Xendit checkout.');
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showMessage('Unable to open the Xendit checkout.');
    }
  }

  void _showMessage(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(AppStrings.of(context).text(message))));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.accountController,
        widget.paymentController,
      ]),
      builder: (context, _) {
        final accountController = widget.accountController;
        final paymentController = widget.paymentController;
        final phpAccounts = accountController.phpAccounts;
        final selectedAccount = phpAccounts.isEmpty
            ? null
            : phpAccounts.firstWhere(
                (account) => account.id == _selectedAccountId,
                orElse: () => phpAccounts.first,
              );
        if (selectedAccount != null) {
          _selectedAccountId = selectedAccount.id;
        }
        final checkout = paymentController.checkout;
        final depositReference = paymentController.activeDepositReference ?? '';

        return RefreshIndicator(
          onRefresh: accountController.loadDashboard,
          semanticsLabel: strings.text('Refresh accounts'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  strings.text('Top up'),
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.text('Add funds to your PHP account with Xendit.'),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: AppTheme.muted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              if (accountController.error != null) ...<Widget>[
                FormErrorBanner(
                  message: accountController.error!,
                  onDismiss: accountController.clearError,
                ),
                const SizedBox(height: 14),
              ],
              if (paymentController.error != null) ...<Widget>[
                FormErrorBanner(
                  message: paymentController.error!,
                  onDismiss: paymentController.clearError,
                ),
                const SizedBox(height: 14),
              ],
              if (paymentController.depositStatus == 'COMPLETED' ||
                  paymentController.depositStatus == 'CHECKING' ||
                  paymentController.depositStatus ==
                      'PAYMENT_CONFIRMED_CREDIT_PENDING' ||
                  paymentController.depositStatus == 'PENDING') ...<Widget>[
                _DepositStatusCard(
                  reference: depositReference,
                  depositStatus: paymentController.depositStatus!,
                  isPolling: paymentController.isPollingDeposit,
                  onCheck: paymentController.activeDepositReference == null
                      ? null
                      : () => paymentController.pollDepositUntilSettled(
                          paymentController.activeDepositReference!,
                          onSettled: widget.onPaymentPaid,
                        ),
                ),
                const SizedBox(height: 14),
              ],
              if (!widget.isKycVerified) ...<Widget>[
                _KycRequiredCard(onOpenKyc: widget.onOpenKyc),
                const SizedBox(height: 18),
                const _HowItWorksCard(),
              ] else if (accountController.isLoading && phpAccounts.isEmpty)
                SizedBox(
                  height: 300,
                  child: Center(
                    child: FormLiveStatus(
                      label: strings.text('Loading accounts...'),
                      child: const CircularProgressIndicator(),
                    ),
                  ),
                )
              else if (phpAccounts.isEmpty) ...<Widget>[
                _NoPhpAccountCard(onOpenOverview: widget.onOpenOverview),
                const SizedBox(height: 18),
                const _HowItWorksCard(),
              ] else ...<Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          DropdownButtonFormField<String>(
                            key: ValueKey<String?>(selectedAccount?.id),
                            initialValue: selectedAccount?.id,
                            isExpanded: true,
                            decoration: InputDecoration(
                              constraints: const BoxConstraints(minHeight: 48),
                              labelText: strings.text('Top up to'),
                              prefixIcon: const DecorativeIcon(
                                Icons.account_balance_wallet_outlined,
                              ),
                            ),
                            items: phpAccounts
                                .map(
                                  (account) => DropdownMenuItem<String>(
                                    value: account.id,
                                    child: Text(
                                      '${account.currency} • ${maskAccountNumber(account.accountNumber)}',
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              widget.paymentController.resetCheckoutAttempt();
                              setState(() {
                                _selectedAccountId = value;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            onChanged: (_) =>
                                widget.paymentController.resetCheckoutAttempt(),
                            decoration: InputDecoration(
                              labelText: strings
                                  .text('Amount ({currency})')
                                  .replaceFirst('{currency}', 'PHP'),
                              hintText: '500.00',
                              prefixIcon: const DecorativeIcon(
                                Icons.payments_outlined,
                              ),
                            ),
                            validator: (value) {
                              final amount = double.tryParse(
                                value?.trim() ?? '',
                              );
                              if (amount == null || amount <= 0) {
                                return strings.text(
                                  'Enter an amount greater than zero.',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _descriptionController,
                            textInputAction: TextInputAction.done,
                            maxLength: 512,
                            onChanged: (_) =>
                                widget.paymentController.resetCheckoutAttempt(),
                            decoration: InputDecoration(
                              labelText: strings.text('Description (optional)'),
                              hintText: strings.text(
                                'Salary, allowance, savings',
                              ),
                              prefixIcon: const DecorativeIcon(
                                Icons.notes_rounded,
                              ),
                            ),
                            onFieldSubmitted: (_) {
                              if (selectedAccount != null &&
                                  !paymentController.isCreatingCheckout) {
                                _createCheckout(selectedAccount);
                              }
                            },
                          ),
                          const SizedBox(height: 6),
                          FilledButton.icon(
                            style: formButtonStyle,
                            onPressed: paymentController.isCreatingCheckout
                                ? null
                                : () => _createCheckout(selectedAccount!),
                            icon: paymentController.isCreatingCheckout
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const DecorativeIcon(
                                    Icons.lock_outline_rounded,
                                  ),
                            label: paymentController.isCreatingCheckout
                                ? FormLiveStatus(
                                    child: Text(
                                      strings.text('Creating checkout...'),
                                    ),
                                  )
                                : Text(strings.text('Continue to Xendit')),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            strings.text(
                              'You will be redirected to Xendit to complete the payment securely.',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (checkout != null) ...<Widget>[
                  const SizedBox(height: 18),
                  _CheckoutCard(
                    checkout: checkout,
                    credited: paymentController.depositStatus == 'COMPLETED',
                    isRefreshing: paymentController.isRefreshing,
                    onOpenCheckout: () => _launchUrl(checkout.checkoutUrl),
                    onRefresh: _refreshCheckout,
                    onStartAnother: paymentController.clearCheckout,
                  ),
                ] else ...<Widget>[
                  const SizedBox(height: 18),
                  const _HowItWorksCard(),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DepositStatusCard extends StatelessWidget {
  const _DepositStatusCard({
    required this.reference,
    required this.depositStatus,
    required this.isPolling,
    required this.onCheck,
  });

  final String reference;
  final String depositStatus;
  final bool isPolling;
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    final text = AppStrings.of(context).text;
    final credited = depositStatus == 'COMPLETED';
    final status = text(switch (depositStatus) {
      'COMPLETED' => 'Credit confirmed',
      'PAYMENT_CONFIRMED_CREDIT_PENDING' => 'Payment confirmed, credit pending',
      'CHECKING' when isPolling => 'Checking payment status',
      _ => 'Waiting for payment confirmation',
    });
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: isPolling
                        ? const Padding(
                            padding: EdgeInsets.all(3),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            credited
                                ? Icons.check_circle_rounded
                                : Icons.hourglass_top_rounded,
                            color: credited ? AppTheme.ink : AppTheme.amber,
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FormLiveStatus(
                    label: status,
                    child: Text(
                      status,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text(switch (depositStatus) {
                'COMPLETED' =>
                  'Deposit {reference} completed and balance refreshed.',
                'PAYMENT_CONFIRMED_CREDIT_PENDING' => 'We are waiting for the deposit ledger entry ({reference}) to be completed.',
                _ =>
                  'Payment has not been confirmed for deposit {reference} yet.',
              }).replaceFirst('{reference}', reference),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppTheme.muted),
            ),
            if (!credited) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: formButtonStyle,
                onPressed: onCheck,
                icon: const DecorativeIcon(Icons.refresh_rounded),
                label: Text(text('Check Status Now')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KycRequiredCard extends StatelessWidget {
  const _KycRequiredCard({required this.onOpenKyc});

  final VoidCallback onOpenKyc;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const DecorativeIcon(
                Icons.shield_outlined,
                color: AppTheme.amber,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    strings.text('Verify your identity first'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.text(
                      'Top ups are available after KYC verification. It only takes a few minutes.',
                    ),
                    style: const TextStyle(color: AppTheme.muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    style: formButtonStyle,
                    onPressed: onOpenKyc,
                    icon: const DecorativeIcon(
                      Icons.verified_user_rounded,
                      size: 18,
                    ),
                    label: Text(strings.text('Verify identity')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoPhpAccountCard extends StatelessWidget {
  const _NoPhpAccountCard({required this.onOpenOverview});

  final VoidCallback onOpenOverview;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppTheme.silver,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const DecorativeIcon(
                Icons.account_balance_wallet_outlined,
                color: AppTheme.ink,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.text('No PHP account yet'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              strings.text(
                'Open an active PHP account from the Overview tab to start topping up.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              style: formButtonStyle,
              onPressed: onOpenOverview,
              child: Text(strings.text('Go to overview')),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckoutCard extends StatelessWidget {
  const _CheckoutCard({
    required this.checkout,
    required this.credited,
    required this.isRefreshing,
    required this.onOpenCheckout,
    required this.onRefresh,
    required this.onStartAnother,
  });

  final CheckoutModel checkout;
  final bool credited;
  final bool isRefreshing;
  final VoidCallback onOpenCheckout;
  final Future<void> Function() onRefresh;
  final VoidCallback onStartAnother;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final status = strings.status(checkout.providerStatus);
    final statusColor = checkout.isPaid
        ? AppTheme.graphite
        : checkout.isFailed
        ? AppTheme.crimson
        : AppTheme.amber;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    strings.text(credited ? 'Top up complete' : 'Checkout'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Flexible(
                  child: FormStatusPill(
                    code: credited ? 'COMPLETED' : checkout.providerStatus,
                    color: statusColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailRow(
              label: strings.text('Reference'),
              value: checkout.referenceNumber,
            ),
            const SizedBox(height: 8),
            _DetailRow(
              label: strings.text('Amount'),
              value: strings.money(
                checkout.amount,
                currency: checkout.currency,
              ),
            ),
            if (checkout.paymentId != null) ...<Widget>[
              const SizedBox(height: 8),
              _DetailRow(
                label: strings.text('Payment ID'),
                value: checkout.paymentId.toString(),
              ),
            ],
            const SizedBox(height: 18),
            if (credited) ...<Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.silver,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: <Widget>[
                    const DecorativeIcon(
                      Icons.check_circle_rounded,
                      color: AppTheme.ink,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.text(
                          'Payment received and credited to your account.',
                        ),
                        style: const TextStyle(
                          color: AppTheme.ink,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                style: formButtonStyle,
                onPressed: onStartAnother,
                child: Text(strings.text('Start another top up')),
              ),
            ] else if (checkout.isPaid) ...<Widget>[
              Text(strings.text('Payment confirmed, credit pending')),
            ] else if (checkout.isFailed) ...<Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.crimson.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  strings
                      .text(
                        'This checkout is {status}. Start a new top up to try again.',
                      )
                      .replaceFirst('{status}', status.toLowerCase()),
                  style: const TextStyle(
                    color: AppTheme.crimson,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                style: formButtonStyle,
                onPressed: onStartAnother,
                child: Text(strings.text('Start a new top up')),
              ),
            ] else ...<Widget>[
              FilledButton.icon(
                style: formButtonStyle,
                onPressed: onOpenCheckout,
                icon: const DecorativeIcon(Icons.open_in_new_rounded),
                label: Text(strings.text('Open Xendit checkout')),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: formButtonStyle,
                onPressed: isRefreshing ? null : onRefresh,
                icon: isRefreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const DecorativeIcon(Icons.refresh_rounded),
                label: isRefreshing
                    ? FormLiveStatus(child: Text(strings.text('Checking...')))
                    : Text(strings.text('I have paid — check status')),
              ),
              const SizedBox(height: 10),
              Text(
                strings.text(
                  'After paying in Xendit, return here and check the status.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.muted,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppTheme.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HowItWorksCard extends StatelessWidget {
  const _HowItWorksCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.text('How top ups work'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            const _Step(
              number: '1',
              text: 'Create a Xendit checkout for an active PHP account.',
            ),
            const SizedBox(height: 10),
            const _Step(
              number: '2',
              text: 'Pay using the method available in the Xendit page.',
            ),
            const SizedBox(height: 10),
            const _Step(
              number: '3',
              text: 'Check the status here. Your balance updates after payment confirmation.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppTheme.ink,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            AppStrings.of(context).text(text),
            style: const TextStyle(color: AppTheme.muted, height: 1.4),
          ),
        ),
      ],
    );
  }
}
