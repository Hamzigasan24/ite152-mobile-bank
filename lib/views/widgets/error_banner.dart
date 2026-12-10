import 'package:flutter/material.dart';

import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import 'decorative_icon.dart';
import 'form_accessibility.dart';

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onDismiss});

  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppTheme.crimson.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.crimson.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const DecorativeIcon(
            Icons.error_outline_rounded,
            color: AppTheme.crimson,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FormLiveStatus(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppTheme.crimson,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              icon: const DecorativeIcon(Icons.close_rounded, size: 18),
              color: AppTheme.crimson,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              style: formButtonStyle,
              tooltip: AppStrings.of(context).text('Dismiss'),
            ),
        ],
      ),
    );
  }
}
