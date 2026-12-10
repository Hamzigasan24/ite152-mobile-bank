import 'package:flutter/material.dart';

import '../../core/app_strings.dart';
import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import 'decorative_icon.dart';

const formButtonStyle = ButtonStyle(
  tapTargetSize: MaterialTapTargetSize.padded,
  visualDensity: VisualDensity.standard,
);

class FormLiveStatus extends StatelessWidget {
  const FormLiveStatus({super.key, this.label, required this.child});

  final String? label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: label,
    excludeSemantics: label != null,
    child: child,
  );
}

class FormStatusPill extends StatelessWidget {
  const FormStatusPill({
    super.key,
    required this.code,
    required this.color,
    this.announcement,
  });

  final String code;
  final Color color;
  final String? announcement;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final status = strings.status(code);
    // Keep the original badge text when the status has no localized wording.
    final displayStatus = status == humanizeStatus(code) ? code : status;
    return FormLiveStatus(
      label:
          announcement ??
          strings.text('Status: {status}').replaceFirst('{status}', status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          displayStatus.toUpperCase(),
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
      ),
    );
  }
}

class FormErrorBanner extends StatelessWidget {
  const FormErrorBanner({
    super.key,
    required this.message,
    required this.onDismiss,
  });

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppTheme.crimson.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.crimson.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const DecorativeIcon(
            Icons.error_outline_rounded,
            color: AppTheme.crimson,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FormLiveStatus(
              child: Text(
                strings.text(message),
                style: const TextStyle(
                  color: AppTheme.crimson,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const DecorativeIcon(Icons.close_rounded, size: 18),
            color: AppTheme.crimson,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            visualDensity: VisualDensity.standard,
            style: formButtonStyle,
            tooltip: strings.text('Dismiss'),
          ),
        ],
      ),
    );
  }
}
