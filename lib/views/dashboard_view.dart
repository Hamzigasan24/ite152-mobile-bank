import 'package:flutter/material.dart';

import '../controllers/account_controller.dart';
import '../controllers/auth_controller.dart';
import '../controllers/kyc_controller.dart';
import '../controllers/payment_controller.dart';
import '../core/app_config.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import 'kyc_view.dart';
import 'statement_export_view.dart';
import 'topup_view.dart';
import 'transfer_view.dart';
import 'widgets/balance_card.dart';
import 'widgets/decorative_icon.dart';
import 'widgets/error_banner.dart';
import 'widgets/form_accessibility.dart';
import 'widgets/legal_document_tile.dart';
import 'widgets/transaction_tile.dart';
import 'notifications_view.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({
    super.key,
    required this.authController,
    required this.accountController,
    required this.kycController,
    required this.paymentController,
    this.onLocaleChanged,
    this.legalUrlOpener,
  });

  final AuthController authController;
  final AccountController accountController;
  final KycController kycController;
  final PaymentController paymentController;
  final ValueChanged<Locale>? onLocaleChanged;
  final LegalUrlOpener? legalUrlOpener;

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
    });
  }

  Future<void> _loadInitialData() async {
    await Future.wait(<Future<void>>[
      widget.accountController.loadDashboard(),
      widget.kycController.loadStatus(),
      widget.accountController.loadNotifications(),
    ]);
    await widget.authController.refreshUser();
  }

  Future<void> _refreshAll() async {
    await Future.wait(<Future<void>>[
      widget.accountController.loadDashboard(),
      widget.kycController.loadStatus(),
      widget.accountController.loadNotifications(),
    ]);
    await widget.authController.refreshUser();
  }

  Future<void> _handleKycChanged() async {
    await widget.authController.refreshUser();
    await widget.accountController.loadDashboard();
  }

  void _onDestinationSelected(int index) {
    setState(() {
      _currentIndex = index;
    });
    if (index == 1) {
      widget.kycController.loadStatus();
    }
    if ((index == 2 || index == 3) && !widget.accountController.hasAccounts) {
      widget.accountController.loadDashboard();
    }
  }

  Future<void> _logout() async {
    final text = AppStrings.of(context).text;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(text('Sign out?')),
        content: Text(
          text('You will need your email and password to sign in again.'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(text('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.crimson),
            child: Text(text('Sign out')),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    await widget.authController.logout();
  }

  Future<void> _openAddAccountSheet() async {
    final currency = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => const _AddAccountSheet(),
    );
    if (currency == null || !mounted) {
      return;
    }

    final success = await widget.accountController.createAccount(currency);
    if (!mounted) {
      return;
    }
    final text = AppStrings.of(context).text;
    final message = success
        ? text('{currency} account created.').replaceAll('{currency}', currency)
        : text(
            widget.accountController.error ?? 'Unable to create the account.',
          );
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSettings() => showModalBottomSheet<void>(
    context: context,
    builder: (context) => ListenableBuilder(
      listenable: widget.authController,
      builder: (context, _) {
        final strings = AppStrings.of(context);
        final auth = widget.authController;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onLocaleChanged != null)
                  ListTile(
                    title: Text(strings.text('Language')),
                    trailing: DropdownButton<Locale>(
                      value: strings.locale.languageCode == 'fil'
                          ? const Locale('fil')
                          : const Locale('en'),
                      items: const [
                        DropdownMenuItem(
                          value: Locale('en'),
                          child: Text('English'),
                        ),
                        DropdownMenuItem(
                          value: Locale('fil'),
                          child: Text('Filipino'),
                        ),
                      ],
                      onChanged: (locale) {
                        if (locale != null) widget.onLocaleChanged!(locale);
                      },
                    ),
                  ),
                if (auth.biometricAvailable)
                  SwitchListTile(
                    title: Text(strings.text('Biometric unlock')),
                    value: auth.biometricEnabled,
                    onChanged: auth.isLoading
                        ? null
                        : (value) async {
                            final changed = await auth.setBiometricEnabled(
                              value,
                              reason: strings.text('Enable biometric unlock'),
                            );
                            if (!changed && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    strings.text(
                                      'Unable to change biometric unlock.',
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                  ),
                LegalDocumentTile.privacy(opener: widget.legalUrlOpener),
                LegalDocumentTile.terms(opener: widget.legalUrlOpener),
              ],
            ),
          ),
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppStrings.of(context).text;

    return ListenableBuilder(
      listenable: widget.kycController,
      builder: (context, _) {
        final user = widget.authController.user;
        final isKycVerified =
            (user?.isVerified ?? false) || widget.kycController.isVerified;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  AppConfig.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    text(_greeting()),
                    if (user != null) _firstName(user.fullName),
                  ].join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              ListenableBuilder(
                listenable: widget.accountController,
                builder: (context, _) {
                  final count =
                      widget.accountController.unreadNotificationCount;
                  return IconButton(
                    tooltip: text('Notifications, unread: {count}')
                        .replaceFirst('{count}', '$count'),
                    onPressed: () {
                      widget.accountController.loadNotifications();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NotificationsView(
                            controller: widget.accountController,
                          ),
                        ),
                      );
                    },
                    icon: ExcludeSemantics(
                      child: Badge.count(
                        count: count,
                        isLabelVisible: count > 0,
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: text('Settings'),
                onPressed: _openSettings,
                icon: const DecorativeIcon(Icons.settings_outlined),
              ),
              if (user != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: AppTheme.silver,
                      child: Text(
                        initials(user.fullName),
                        style: const TextStyle(
                          color: AppTheme.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: text('Sign out'),
                onPressed: _logout,
                icon: const DecorativeIcon(Icons.logout_rounded),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: IndexedStack(
            index: _currentIndex,
            children: <Widget>[
              _HomeTab(
                authController: widget.authController,
                accountController: widget.accountController,
                kycController: widget.kycController,
                onRefresh: _refreshAll,
                onAddAccount: _openAddAccountSheet,
                onOpenTab: _onDestinationSelected,
              ),
              KycView(
                controller: widget.kycController,
                onKycChanged: _handleKycChanged,
              ),
              TopUpView(
                accountController: widget.accountController,
                paymentController: widget.paymentController,
                isKycVerified: isKycVerified,
                onOpenKyc: () => _onDestinationSelected(1),
                onOpenOverview: () => _onDestinationSelected(0),
                onPaymentPaid: () => widget.accountController.loadDashboard(),
              ),
              TransferView(
                accountController: widget.accountController,
                isKycVerified: isKycVerified,
                onOpenKyc: () => _onDestinationSelected(1),
                onOpenOverview: () => _onDestinationSelected(0),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: _onDestinationSelected,
            destinations: <NavigationDestination>[
              NavigationDestination(
                icon: const DecorativeIcon(Icons.home_outlined),
                selectedIcon: const DecorativeIcon(Icons.home_rounded),
                label: text('Home'),
              ),
              NavigationDestination(
                icon: const DecorativeIcon(Icons.verified_user_outlined),
                selectedIcon: const DecorativeIcon(Icons.verified_user_rounded),
                label: text('KYC'),
              ),
              NavigationDestination(
                icon: const DecorativeIcon(Icons.add_card_outlined),
                selectedIcon: const DecorativeIcon(Icons.add_card_rounded),
                label: text('Top up'),
              ),
              NavigationDestination(
                icon: const DecorativeIcon(Icons.swap_horiz_outlined),
                selectedIcon: const DecorativeIcon(Icons.swap_horiz_rounded),
                label: text('Transfer'),
              ),
            ],
          ),
        );
      },
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return 'Good morning';
    }
    if (hour < 18) {
      return 'Good afternoon';
    }
    return 'Good evening';
  }

  String _firstName(String? fullName) {
    final name = fullName?.trim() ?? '';
    if (name.isEmpty) {
      return '';
    }
    return name.split(RegExp(r'\s+')).first;
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.authController,
    required this.accountController,
    required this.kycController,
    required this.onRefresh,
    required this.onAddAccount,
    required this.onOpenTab,
  });

  final AuthController authController;
  final AccountController accountController;
  final KycController kycController;
  final Future<void> Function() onRefresh;
  final VoidCallback onAddAccount;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final text = strings.text;

    return ListenableBuilder(
      listenable: accountController,
      builder: (context, _) {
        return ListenableBuilder(
          listenable: kycController,
          builder: (context, _) {
            final user = authController.user;
            final accounts = accountController.accounts;
            final selectedAccount = accountController.selectedAccount;
            final recent = accountController.transactions;
            final isVerified =
                (user?.isVerified ?? false) || kycController.isVerified;
            final effectiveStatus = kycController.status != null
                ? kycController.kycStatus
                : user?.kycStatus ?? 'UNVERIFIED';

            return RefreshIndicator(
              onRefresh: onRefresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: <Widget>[
                  Text(text('Overview'), style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 16),
                  if (!isVerified) ...<Widget>[
                    _KycBanner(
                      status: effectiveStatus,
                      onOpenKyc: () => onOpenTab(1),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (accountController.error != null) ...<Widget>[
                    ErrorBanner(
                      message: text(accountController.error!),
                      onDismiss: accountController.clearError,
                    ),
                    const SizedBox(height: 18),
                  ],
                  _WalletBalance(
                    amount: strings.money(
                      accountController.totalPhpBalance.toStringAsFixed(2),
                      currency: 'PHP',
                    ),
                    onAddAccount: onAddAccount,
                  ),
                  const SizedBox(height: 14),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.swap_horiz_rounded,
                            label: text('Transfer'),
                            onTap: () => onOpenTab(3),
                          ),
                        ),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.add_card_outlined,
                            label: text('Top up'),
                            onTap: () => onOpenTab(2),
                          ),
                        ),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.verified_user_outlined,
                            label: text('KYC'),
                            onTap: () => onOpenTab(1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    text('Your accounts'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  if (accountController.isLoading && accounts.isEmpty)
                    const SizedBox(
                      height: 188,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (accounts.isEmpty)
                    _EmptyAccountsCard(onAddAccount: onAddAccount)
                  else
                    LayoutBuilder(
                      builder: (context, constraints) => SizedBox(
                        height:
                            156 +
                            MediaQuery.textScalerOf(context).scale(82) -
                            82,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: accounts.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final account = accounts[index];
                            final available =
                                constraints.maxWidth -
                                (accounts.length > 1 ? 24 : 0);
                            return SizedBox(
                              width: available.clamp(0.0, 328.0),
                              child: BalanceCard(
                                account: account,
                                isSelected: selectedAccount?.id == account.id,
                                onTap: () =>
                                    accountController.selectAccount(account),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (selectedAccount != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: accountController.isMutatingAccount
                              ? null
                              : () async {
                                  final amount = await _promptText(
                                    context,
                                    title: text('Withdraw'),
                                    label: text('Amount'),
                                    hint: '100.00',
                                  );
                                  if (!context.mounted || amount == null) {
                                    return;
                                  }
                                  final ok = await accountController.withdraw(
                                    accountId: selectedAccount.id,
                                    amount: amount,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          text(
                                            ok
                                                ? 'Withdrawal completed.'
                                                : (accountController.error ??
                                                      'Withdrawal failed.'),
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Text(text('Withdraw')),
                        ),
                        OutlinedButton(
                          onPressed: accountController.isMutatingAccount
                              ? null
                              : () async {
                                  final ok =
                                      await (selectedAccount.status
                                                  .toUpperCase() ==
                                              'FROZEN'
                                          ? accountController.unfreezeSelected()
                                          : accountController.freezeSelected());
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          text(
                                            ok
                                                ? 'Account updated.'
                                                : (accountController.error ??
                                                      'Update failed.'),
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Text(
                            text(
                              selectedAccount.status.toUpperCase() == 'FROZEN'
                                  ? 'Unfreeze'
                                  : 'Freeze',
                            ),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: accountController.isMutatingAccount
                              ? null
                              : () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (d) => AlertDialog(
                                      title: Text(text('Close account?')),
                                      content: Text(
                                        text('Account must have zero balance.'),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(d, false),
                                          child: Text(text('Cancel')),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(d, true),
                                          child: Text(text('Close')),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (!context.mounted ||
                                      confirmed != true ||
                                      accountController.selectedAccount?.id !=
                                          selectedAccount.id) {
                                    return;
                                  }
                                  final ok = await accountController
                                      .closeSelected();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          text(
                                            ok
                                                ? 'Account closed.'
                                                : (accountController.error ??
                                                      'Close failed.'),
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Text(text('Close')),
                        ),
                        Semantics(
                          hint: text('Choose a format and date range'),
                          child: OutlinedButton.icon(
                            icon: const DecorativeIcon(
                              Icons.file_download_outlined,
                            ),
                            label: Text(text('Export statement')),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => StatementExportView(
                                  controller: accountController,
                                  accountId: selectedAccount.id,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  text('Recent activity'),
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              if (accountController.isRefreshing)
                                const Padding(
                                  padding: EdgeInsets.only(right: 10),
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                ),
                              if (selectedAccount != null)
                                TextButton(
                                  onPressed: onRefresh,
                                  child: Text(text('Refresh')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (selectedAccount != null) ...[
                            TextField(
                              decoration: InputDecoration(
                                prefixIcon: const DecorativeIcon(Icons.search),
                                labelText: text('Search reference/description'),
                              ),
                              onSubmitted: (v) =>
                                  accountController.setTransactionFilters(
                                    type: accountController.txTypeFilter,
                                    status: accountController.txStatusFilter,
                                    search: v,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final type in [
                                  null,
                                  'transfer',
                                  'deposit',
                                  'withdrawal',
                                  'refund',
                                ])
                                  FilterChip(
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                    visualDensity: VisualDensity.standard,
                                    label: Text(
                                      type == null
                                          ? text('All')
                                          : strings.status(type),
                                    ),
                                    selected:
                                        accountController.txTypeFilter == type,
                                    onSelected: (_) =>
                                        accountController.setTransactionFilters(
                                          type: type,
                                          status:
                                              accountController.txStatusFilter,
                                          search: accountController.txSearch,
                                        ),
                                  ),
                              ],
                            ),
                            DropdownButton<String>(
                              isExpanded: true,
                              value: accountController.txStatusFilter ?? '',
                              items: [
                                for (final status in [
                                  '',
                                  'completed',
                                  'pending',
                                  'failed',
                                  'reversed',
                                ])
                                  DropdownMenuItem(
                                    value: status,
                                    child: Text(
                                      status.isEmpty
                                          ? text('All statuses')
                                          : strings.status(status),
                                    ),
                                  ),
                              ],
                              onChanged: (status) =>
                                  accountController.setTransactionFilters(
                                    type: accountController.txTypeFilter,
                                    status: status == '' ? null : status,
                                    search: accountController.txSearch,
                                  ),
                            ),
                          ],
                          const ExcludeSemantics(child: Divider()),
                          if (selectedAccount == null)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 22),
                              child: Text(
                                text('Open an account to see your activity.'),
                                style: const TextStyle(
                                  color: AppTheme.muted,
                                  height: 1.4,
                                ),
                              ),
                            )
                          else if (recent.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 22),
                              child: Text(
                                text('No transactions found for this filter.'),
                                style: const TextStyle(
                                  color: AppTheme.muted,
                                  height: 1.4,
                                ),
                              ),
                            )
                          else
                            for (
                              var index = 0;
                              index < recent.length;
                              index++
                            ) ...<Widget>[
                              TransactionTile(
                                transaction: recent[index],
                                currency: selectedAccount.currency,
                                onRefund:
                                    (recent[index].isCompleted &&
                                        recent[index].amountValue < 0 &&
                                        (recent[index].transactionType ==
                                                'TRANSFER' ||
                                            recent[index].transactionType ==
                                                'WITHDRAWAL'))
                                    ? () async {
                                        final ok = await accountController
                                            .refund(
                                              referenceNumber:
                                                  recent[index].reference,
                                            );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                text(
                                                  ok
                                                      ? 'Refund completed.'
                                                      : (accountController
                                                                .error ??
                                                            'Refund failed.'),
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    : null,
                              ),
                              if (index < recent.length - 1)
                                const ExcludeSemantics(
                                  child: Divider(height: 1),
                                ),
                            ],
                          if (selectedAccount != null &&
                              accountController.hasMoreTransactions)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: OutlinedButton(
                                onPressed: accountController.isLoadingMore
                                    ? null
                                    : accountController.loadMoreTransactions,
                                child: Text(
                                  text(
                                    accountController.isLoadingMore
                                        ? 'Loading...'
                                        : 'Load more',
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _KycBanner extends StatelessWidget {
  const _KycBanner({required this.status, required this.onOpenKyc});

  final String status;
  final VoidCallback onOpenKyc;

  @override
  Widget build(BuildContext context) {
    final text = AppStrings.of(context).text;
    final pending = status == 'PENDING';
    final rejected = status == 'REJECTED';
    final color = pending
        ? AppTheme.amber
        : rejected
        ? AppTheme.crimson
        : AppTheme.graphite;
    final icon = pending
        ? Icons.hourglass_top_rounded
        : rejected
        ? Icons.gpp_bad_outlined
        : Icons.shield_outlined;
    final title = pending
        ? 'Verification in progress'
        : rejected
        ? 'Verification needs attention'
        : 'Verify your identity';
    final message = pending
        ? 'Complete the Didit flow, then check your status to unlock transfers and top ups.'
        : rejected
        ? 'Your last attempt was not approved. Start a new verification session.'
        : 'Unlock transfers and top ups with a quick identity check.';
    final action = pending
        ? 'Check status'
        : rejected
        ? 'Try again'
        : 'Verify now';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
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
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: DecorativeIcon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        text(title),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      FormStatusPill(code: status, color: color),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              text(message),
              style: const TextStyle(color: AppTheme.muted, height: 1.4),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onOpenKyc,
                child: Text(text(action)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyAccountsCard extends StatelessWidget {
  const _EmptyAccountsCard({required this.onAddAccount});

  final VoidCallback onAddAccount;

  @override
  Widget build(BuildContext context) {
    final text = AppStrings.of(context).text;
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
              text('No accounts yet'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              text('Open a PHP or USD account to start managing your money.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAddAccount,
              icon: const DecorativeIcon(Icons.add_rounded),
              label: Text(text('Open an account')),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletBalance extends StatelessWidget {
  const _WalletBalance({required this.amount, required this.onAddAccount});

  final String amount;
  final VoidCallback onAddAccount;

  @override
  Widget build(BuildContext context) {
    final text = AppStrings.of(context).text;
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x20000000),
            blurRadius: 18,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppTheme.line),
            gradient: AppTheme.silverFinish,
          ),
          child: CustomPaint(
            painter: const _SilverEngraving(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          text('Total PHP balance'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      IconButton.filledTonal(
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xEFFFFFFF),
                          foregroundColor: AppTheme.ink,
                        ),
                        onPressed: onAddAccount,
                        tooltip: text('Open an account'),
                        icon: const DecorativeIcon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    amount,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SilverEngraving extends CustomPainter {
  const _SilverEngraving();

  @override
  void paint(Canvas canvas, Size size) {
    final span = size.width * 0.44;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0x44000000);
    for (var i = 0; i < 9; i++) {
      final inset = i * span / 20;
      final path = Path()
        ..moveTo(size.width - span + inset, size.height + 1)
        ..quadraticBezierTo(
          size.width - span * 0.30 + inset,
          size.height * 0.44 + inset,
          size.width + 1,
          size.height * 0.31 + inset,
        );
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(_SilverEngraving oldDelegate) => false;
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CircleAvatar(
                radius: 21,
                backgroundColor: AppTheme.silver,
                child: DecorativeIcon(icon, color: AppTheme.ink, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddAccountSheet extends StatelessWidget {
  const _AddAccountSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppStrings.of(context).text;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(text('Open a new account'), style: theme.textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              text('Choose the currency for your new ITE Bank account.'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            _CurrencyOption(
              currency: 'PHP',
              subtitle: 'Philippine peso • Xendit top ups',
              color: AppTheme.ink,
            ),
            const SizedBox(height: 10),
            _CurrencyOption(
              currency: 'USD',
              subtitle: 'US dollar • Savings and transfers',
              color: AppTheme.ink,
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrencyOption extends StatelessWidget {
  const _CurrencyOption({
    required this.currency,
    required this.subtitle,
    required this.color,
  });

  final String currency;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = AppStrings.of(context).text;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).pop(currency),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: color.withValues(alpha: 0.1),
                  child: Text(
                    currencySymbol(currency),
                    style: TextStyle(color: color, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      text('{currency} account')
                          .replaceFirst('{currency}', currency),
                      style: const TextStyle(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      text(subtitle),
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const DecorativeIcon(
                Icons.chevron_right_rounded,
                color: AppTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> _promptText(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
}) async {
  var input = '';
  final text = AppStrings.of(context).text;
  final v = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: TextField(
        onChanged: (value) => input = value,
        decoration: InputDecoration(labelText: label, hintText: hint),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: Text(text('Cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(d, input.trim()),
          child: Text(text('OK')),
        ),
      ],
    ),
  );
  return (v == null || v.trim().isEmpty) ? null : v.trim();
}
