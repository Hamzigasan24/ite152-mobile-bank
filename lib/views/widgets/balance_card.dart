import 'package:flutter/material.dart';

import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/account_model.dart';
import 'status_pill.dart';

class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.account,
    required this.isSelected,
    required this.onTap,
  });

  final AccountModel account;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final maskedNumber = maskAccountNumber(account.accountNumber);
    final balance = strings.money(account.balance, currency: account.currency);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: isSelected ? AppTheme.ink : AppTheme.line),
    );

    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        strings
            .text('Account ending in {number}')
            .replaceFirst('{number}', maskedNumber.split(' ').last),
        '${strings.text('Available balance')}: $balance',
        '${strings.text('Status')}: ${strings.status(account.status)}',
      ].join('. '),
      hint: strings.text('Show account activity'),
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: isSelected ? AppTheme.silver : Colors.white,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings
                            .text('{currency} account')
                            .replaceFirst('{currency}', account.currency),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      label: account.status,
                      color: account.isActive
                          ? AppTheme.graphite
                          : AppTheme.amber,
                    ),
                  ],
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    balance,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(letterSpacing: -0.6),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        maskedNumber,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.muted,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      isSelected
                          ? Icons.check_circle_outline
                          : Icons.chevron_right,
                      size: 20,
                      color: AppTheme.ink,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
