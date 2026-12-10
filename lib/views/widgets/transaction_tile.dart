import 'package:flutter/material.dart';

import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/transaction_model.dart';
import 'decorative_icon.dart';
import 'form_accessibility.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.transaction,
    required this.currency,
    this.onRefund,
  });

  final TransactionModel transaction;
  final String currency;
  final VoidCallback? onRefund;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final isCredit = transaction.isCredit;
    final type = strings.status(transaction.transactionType);
    final status = strings.status(transaction.status);
    final date = strings.date(transaction.createdAt, includeTime: true);
    final amount = strings.money(
      transaction.amountValue.abs().toStringAsFixed(2),
      currency: currency,
    );
    final description = transaction.description?.trim();
    final title = description == null || description.isEmpty
        ? type
        : description;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 20,
            backgroundColor: isCredit ? AppTheme.silver : AppTheme.canvas,
            child: DecorativeIcon(
              isCredit ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: AppTheme.ink,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$type • $date',
                  semanticsLabel: title == type ? date : '$type, $date',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatSignedMoney(
                  transaction.amountValue.toStringAsFixed(2),
                  currency: currency,
                ),
                semanticsLabel: strings
                    .text(isCredit ? 'Credit: {amount}' : 'Debit: {amount}')
                    .replaceFirst('{amount}', amount),
                style: const TextStyle(
                  color: AppTheme.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                status,
                semanticsLabel: strings
                    .text('Status: {status}')
                    .replaceFirst('{status}', status),
                style: TextStyle(
                  color: transaction.isCompleted
                      ? AppTheme.graphite
                      : AppTheme.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (onRefund != null)
                TextButton(
                  style: formButtonStyle,
                  onPressed: onRefund,
                  child: Text(
                    strings.text('Refund'),
                    semanticsLabel: strings
                        .text('Refund transaction {reference}')
                        .replaceFirst('{reference}', transaction.reference),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
