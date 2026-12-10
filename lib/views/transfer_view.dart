import 'package:flutter/material.dart';

import '../controllers/account_controller.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/account_model.dart';
import 'widgets/form_accessibility.dart';

class TransferView extends StatefulWidget {
  const TransferView({
    super.key,
    required this.accountController,
    required this.isKycVerified,
    required this.onOpenKyc,
    required this.onOpenOverview,
  });

  final AccountController accountController;
  final bool isKycVerified;
  final VoidCallback onOpenKyc;
  final VoidCallback onOpenOverview;

  @override
  State<TransferView> createState() => _TransferViewState();
}

class _TransferViewState extends State<TransferView> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _recipientAccountController =
      TextEditingController();
  String? _selectedFromId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.accountController.loadRecipients();
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _descriptionController.dispose();
    _recipientAccountController.dispose();
    super.dispose();
  }

  Future<void> _lookupRecipient() async {
    FocusScope.of(context).unfocus();
    await widget.accountController.lookupRecipient(
      _recipientAccountController.text,
    );
  }

  Future<void> _submit(
    AccountModel from,
    RecipientLookupModel recipient,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();

    final rawAmount = _amountController.text.trim();
    final amount = double.tryParse(rawAmount)?.toStringAsFixed(2) ?? rawAmount;
    final success = await widget.accountController.transfer(
      from: from,
      recipient: recipient,
      amount: amount,
      reference: _referenceController.text,
      description: _descriptionController.text,
    );
    if (!mounted || !success) {
      return;
    }

    _amountController.clear();
    _referenceController.clear();
    _descriptionController.clear();
    _recipientAccountController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.of(context).text('Transfer completed.')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);

    return ListenableBuilder(
      listenable: widget.accountController,
      builder: (context, _) {
        final accountController = widget.accountController;
        final activeAccounts = accountController.activeAccounts;
        final fromAccount = activeAccounts.isEmpty
            ? null
            : activeAccounts.firstWhere(
                (account) => account.id == _selectedFromId,
                orElse: () => activeAccounts.first,
              );
        if (fromAccount != null) {
          _selectedFromId = fromAccount.id;
        }
        final recipient = accountController.resolvedRecipient;
        final transfer = accountController.lastTransfer;
        final transferRecipient = accountController.lastTransferRecipient;

        return RefreshIndicator(
          onRefresh: accountController.loadDashboard,
          semanticsLabel: strings.text('Refresh accounts'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  strings.text('Transfer'),
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.text(
                  'Move money instantly between your ITE Bank accounts.',
                ),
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
              if (!widget.isKycVerified) ...<Widget>[
                _KycRequiredCard(onOpenKyc: widget.onOpenKyc),
              ] else if (accountController.isLoading && activeAccounts.isEmpty)
                SizedBox(
                  height: 300,
                  child: Center(
                    child: FormLiveStatus(
                      label: strings.text('Loading accounts...'),
                      child: const CircularProgressIndicator(),
                    ),
                  ),
                )
              else if (fromAccount == null) ...<Widget>[
                _NeedAccountsCard(
                  message: strings.text(
                    'Open an active account to send a transfer.',
                  ),
                  onOpenOverview: widget.onOpenOverview,
                ),
              ] else ...<Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            strings.text('Transfer details'),
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            key: ValueKey<String>('from-${fromAccount.id}'),
                            initialValue: fromAccount.id,
                            isExpanded: true,
                            decoration: InputDecoration(
                              constraints: const BoxConstraints(minHeight: 48),
                              labelText: strings.text('From account'),
                              prefixIcon: const Icon(
                                Icons.upload_file_outlined,
                              ),
                            ),
                            items: activeAccounts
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
                              setState(() {
                                _selectedFromId = value;
                              });
                            },
                          ),
                          const SizedBox(height: 14),
                          if (accountController.savedRecipients.isNotEmpty) ...[
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              decoration: InputDecoration(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                labelText: strings.text(
                                  'Saved recipient (optional)',
                                ),
                                prefixIcon: const Icon(
                                  Icons.bookmarks_outlined,
                                ),
                              ),
                              items: [
                                DropdownMenuItem<String>(
                                  value: '',
                                  child: Text(
                                    strings.text('Select saved recipient'),
                                  ),
                                ),
                                ...accountController.savedRecipients.map(
                                  (r) => DropdownMenuItem<String>(
                                    value: r.recipientAccountNumber,
                                    child: Text(
                                      '${r.displayName} • ${r.recipientAccountNumber}',
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v == null || v.isEmpty) return;
                                _recipientAccountController.text = v;
                                accountController.clearResolvedRecipient();
                                accountController.resetTransferAttempt();
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _recipientAccountController,
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.search,
                            maxLength: 12,
                            onChanged: (_) {
                              accountController.clearResolvedRecipient();
                              accountController.resetTransferAttempt();
                            },
                            decoration: InputDecoration(
                              labelText: strings.text(
                                'Recipient account number',
                              ),
                              hintText: strings.text('12-digit account number'),
                              prefixIcon: const Icon(
                                Icons.person_search_outlined,
                              ),
                              counterText: '',
                            ),
                            validator: (value) {
                              final normalized = value?.trim() ?? '';
                              if (!RegExp(r'^\d{12}$').hasMatch(normalized)) {
                                return strings.text(
                                  'Enter a 12-digit account number.',
                                );
                              }
                              if (recipient == null) {
                                return strings.text(
                                  'Look up the recipient account first.',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            style: formButtonStyle,
                            onPressed: accountController.isLookingUp
                                ? null
                                : _lookupRecipient,
                            icon: accountController.isLookingUp
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.search_rounded),
                            label: accountController.isLookingUp
                                ? FormLiveStatus(
                                    child: Text(strings.text('Looking up...')),
                                  )
                                : Text(strings.text('Lookup account')),
                          ),
                          if (accountController.lookupError !=
                              null) ...<Widget>[
                            const SizedBox(height: 10),
                            FormErrorBanner(
                              message: accountController.lookupError!,
                              onDismiss:
                                  accountController.clearResolvedRecipient,
                            ),
                          ],
                          if (recipient != null) ...<Widget>[
                            const SizedBox(height: 14),
                            _RecipientCard(recipient: recipient),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                style: formButtonStyle,
                                onPressed: () async {
                                  final ok = await widget.accountController
                                      .saveRecipient(
                                        recipient.accountNumber,
                                        nickname: recipient.recipientName,
                                      );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        AppStrings.of(context).text(
                                          ok
                                              ? 'Recipient saved.'
                                              : (widget
                                                        .accountController
                                                        .error ??
                                                    'Unable to save recipient.'),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.bookmark_add_outlined),
                                label: Text(strings.text('Save recipient')),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _amountController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.next,
                            onChanged: (_) =>
                                accountController.resetTransferAttempt(),
                            decoration: InputDecoration(
                              labelText: strings
                                  .text('Amount ({currency})')
                                  .replaceFirst(
                                    '{currency}',
                                    fromAccount.currency,
                                  ),
                              hintText: '100.00',
                              prefixText:
                                  '${currencySymbol(fromAccount.currency)} ',
                              prefixIcon: const Icon(Icons.payments_outlined),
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
                              if (amount > fromAccount.balanceValue) {
                                return strings.text(
                                  'Amount exceeds the available balance.',
                                );
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _referenceController,
                            textInputAction: TextInputAction.next,
                            maxLength: 60,
                            onChanged: (_) =>
                                accountController.resetTransferAttempt(),
                            decoration: InputDecoration(
                              labelText: strings.text('Reference (optional)'),
                              hintText: strings.text('Rent, savings, family'),
                              prefixIcon: const Icon(Icons.tag_rounded),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _descriptionController,
                            textInputAction: TextInputAction.done,
                            maxLength: 512,
                            onChanged: (_) =>
                                accountController.resetTransferAttempt(),
                            decoration: InputDecoration(
                              labelText: strings.text('Description (optional)'),
                              hintText: strings.text(
                                'Add a note for this transfer',
                              ),
                              prefixIcon: const Icon(Icons.notes_rounded),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FilledButton.icon(
                            style: formButtonStyle,
                            onPressed:
                                accountController.isTransferring ||
                                    recipient == null ||
                                    recipient.isSelf ||
                                    !recipient.isActive
                                ? null
                                : () => _submit(fromAccount, recipient),
                            icon: accountController.isTransferring
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded),
                            label: accountController.isTransferring
                                ? FormLiveStatus(
                                    child: Text(strings.text('Sending...')),
                                  )
                                : Text(strings.text('Send transfer')),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            strings.text(
                              'Transfers to another ITE Bank account are instant.',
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
                if (transfer != null && transferRecipient != null) ...<Widget>[
                  const SizedBox(height: 18),
                  _TransferSuccessCard(
                    transfer: transfer,
                    fromCurrency: fromAccount.currency,
                    recipient: transferRecipient,
                    onDismiss: accountController.clearTransferResult,
                  ),
                ],
              ],
            ],
          ),
        );
      },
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
              child: const Icon(Icons.shield_outlined, color: AppTheme.amber),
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
                      'Transfers unlock after KYC verification. It only takes a few minutes.',
                    ),
                    style: const TextStyle(color: AppTheme.muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    style: formButtonStyle,
                    onPressed: onOpenKyc,
                    icon: const Icon(Icons.verified_user_rounded, size: 18),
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

class _RecipientCard extends StatelessWidget {
  const _RecipientCard({required this.recipient});

  final RecipientLookupModel recipient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final status = strings.status(recipient.accountStatus);
    final isReady = recipient.isActive && !recipient.isSelf;
    final color = recipient.isSelf
        ? AppTheme.crimson
        : recipient.isActive
        ? AppTheme.graphite
        : AppTheme.amber;
    final icon = recipient.isSelf
        ? Icons.person_outline_rounded
        : recipient.isActive
        ? Icons.how_to_reg_rounded
        : Icons.block_rounded;
    final message = recipient.isSelf
        ? strings.text(
            'This account belongs to you. Enter another user\'s account number.',
          )
        : recipient.isActive
        ? strings.text(
            'Recipient ready. Confirm the full account number before sending.',
          )
        : strings
              .text('This account is {status} and cannot receive transfers.')
              .replaceFirst('{status}', status);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      recipient.recipientName.isEmpty
                          ? strings.text('Unnamed recipient')
                          : recipient.recipientName,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    FormLiveStatus(
                      child: Text(
                        strings.text(
                          isReady ? 'Ready to receive' : 'Review recipient',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _DetailRow(
            label: strings.text('Account number'),
            value: recipient.accountNumber,
          ),
          const SizedBox(height: 8),
          _DetailRow(label: strings.text('Status'), value: status),
          const SizedBox(height: 12),
          Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: recipient.isSelf || !recipient.isActive
                  ? color
                  : AppTheme.muted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _NeedAccountsCard extends StatelessWidget {
  const _NeedAccountsCard({
    required this.message,
    required this.onOpenOverview,
  });

  final String message;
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
              child: const Icon(
                Icons.swap_horiz_rounded,
                color: AppTheme.ink,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.text('You need an active account'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              message,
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

class _TransferSuccessCard extends StatelessWidget {
  const _TransferSuccessCard({
    required this.transfer,
    required this.fromCurrency,
    required this.recipient,
    required this.onDismiss,
  });

  final Map<String, dynamic> transfer;
  final String fromCurrency;
  final RecipientLookupModel recipient;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final reference = transfer['reference']?.toString() ?? '—';
    final amount = transfer['amount']?.toString() ?? '0.00';
    final fromBalance = transfer['from_balance']?.toString() ?? '0.00';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppTheme.silver,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.check_rounded, color: AppTheme.ink),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FormLiveStatus(
                        child: Text(
                          strings.text('Transfer complete'),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.money(amount, currency: fromCurrency),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppTheme.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailRow(label: strings.text('Reference'), value: reference),
            const SizedBox(height: 8),
            _DetailRow(
              label: strings.text('Recipient'),
              value: recipient.recipientName.isEmpty
                  ? '—'
                  : recipient.recipientName,
            ),
            const SizedBox(height: 8),
            _DetailRow(
              label: strings.text('Account number'),
              value: recipient.accountNumber,
            ),
            const SizedBox(height: 8),
            _DetailRow(
              label: strings.text('From balance'),
              value: strings.money(fromBalance, currency: fromCurrency),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              style: formButtonStyle,
              onPressed: onDismiss,
              child: Text(strings.text('Dismiss')),
            ),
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
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppTheme.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Flexible(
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
