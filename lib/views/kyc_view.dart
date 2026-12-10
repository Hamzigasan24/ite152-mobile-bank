import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/kyc_controller.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import 'widgets/decorative_icon.dart';
import 'widgets/form_accessibility.dart';

typedef UrlLauncher = Future<bool> Function(Uri uri, {LaunchMode mode});

class KycView extends StatefulWidget {
  const KycView({
    super.key,
    required this.controller,
    required this.onKycChanged,
    this.launchUrlFn = launchUrl,
  });

  final KycController controller;
  final Future<void> Function() onKycChanged;
  final UrlLauncher launchUrlFn;

  @override
  State<KycView> createState() => _KycViewState();
}

class _KycViewState extends State<KycView> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.controller.session != null &&
        !widget.controller.isRefreshingSession) {
      _refreshSession(silent: true);
    }
  }

  Future<void> _startVerification() async {
    final started = await widget.controller.startVerification();
    if (!mounted || !started) {
      return;
    }
    await widget.onKycChanged();
    final url = widget.controller.session?.sessionUrl ?? '';
    await _launchUrl(url);
  }

  Future<void> _refreshStatus() async {
    await widget.controller.loadStatus();
    if (!mounted) {
      return;
    }
    await widget.onKycChanged();
  }

  Future<void> _refreshSession({bool silent = false}) async {
    if (widget.controller.isStarting || widget.controller.isRefreshingSession) {
      return;
    }
    final updated = await widget.controller.refreshSession();
    if (!mounted || updated == null) {
      return;
    }
    await widget.onKycChanged();
    if (!mounted || silent) {
      return;
    }

    final message = AppStrings.of(context).text(
      updated.isVerified
          ? 'Your identity has been verified.'
          : updated.isRejected
          ? 'Verification was not approved. You can try again.'
          : 'Verification is still pending.',
    );
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _launchUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context)
                  .text('The verification link is not available.'),
            ),
          ),
        );
      }
      return;
    }

    try {
      final launched = await widget.launchUrlFn(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) {
        return;
      }
      if (!launched) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.of(context)
                  .text('Unable to open the verification link.'),
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(context)
                .text('Unable to open the verification link.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final status = controller.kycStatus;
        final statusColor = _statusColor(status);
        final session = controller.session;
        final hasSession = session != null;

        return RefreshIndicator(
          onRefresh: _refreshStatus,
          semanticsLabel: strings.text('Refresh status'),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  strings.text('Identity verification'),
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.text(
                  'A quick identity check keeps your account and transfers secure.',
                ),
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: AppTheme.muted,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              if (controller.isLoading && controller.status == null)
                SizedBox(
                  height: 320,
                  child: Center(
                    child: FormLiveStatus(
                      label: strings.text('Loading verification status...'),
                      child: const CircularProgressIndicator(),
                    ),
                  ),
                )
              else ...<Widget>[
                if (controller.error != null) ...<Widget>[
                  FormErrorBanner(
                    message: controller.error!,
                    onDismiss: controller.clearError,
                  ),
                  const SizedBox(height: 18),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: DecorativeIcon(
                                _statusIcon(status),
                                color: statusColor,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    strings.text(_title(status)),
                                    style: theme.textTheme.titleLarge,
                                  ),
                                  const SizedBox(height: 6),
                                  FormStatusPill(
                                    code: status,
                                    color: statusColor,
                                    announcement:
                                        controller.isLoading ||
                                            controller.isRefreshingSession
                                        ? strings.text(
                                            'Checking verification status',
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          strings.text(_message(status)),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.muted,
                            height: 1.5,
                          ),
                        ),
                        if (controller.status?.updatedAt != null) ...<Widget>[
                          const SizedBox(height: 10),
                          Text(
                            strings
                                .text('Last updated {date}')
                                .replaceFirst(
                                  '{date}',
                                  formatDateTime(controller.status?.updatedAt),
                                ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                        if (session?.expiresAt != null) ...<Widget>[
                          const SizedBox(height: 4),
                          Text(
                            strings
                                .text('Session expires {date}')
                                .replaceFirst(
                                  '{date}',
                                  formatDateTime(session?.expiresAt),
                                ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),
                        if (status == 'VERIFIED')
                          OutlinedButton.icon(
                            style: formButtonStyle,
                            onPressed: controller.isLoading
                                ? null
                                : _refreshStatus,
                            icon: const DecorativeIcon(Icons.refresh_rounded),
                            label: Text(strings.text('Refresh status')),
                          )
                        else if (status == 'PENDING') ...<Widget>[
                          FilledButton.icon(
                            style: formButtonStyle,
                            onPressed:
                                controller.isLoading ||
                                    controller.isRefreshingSession
                                ? null
                                : hasSession
                                ? _refreshSession
                                : _refreshStatus,
                            icon: controller.isRefreshingSession
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const DecorativeIcon(Icons.refresh_rounded),
                            label: controller.isRefreshingSession
                                ? Text(strings.text('Checking...'))
                                : Text(
                                    strings.text('Check verification status'),
                                  ),
                          ),
                          if (hasSession) ...<Widget>[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              style: formButtonStyle,
                              onPressed: () => _launchUrl(session.sessionUrl),
                              icon: const DecorativeIcon(
                                Icons.open_in_new_rounded,
                              ),
                              label: Text(
                                strings.text('Open verification link'),
                              ),
                            ),
                          ],
                        ] else
                          FilledButton.icon(
                            style: formButtonStyle,
                            onPressed: controller.isStarting
                                ? null
                                : _startVerification,
                            icon: controller.isStarting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const DecorativeIcon(
                                    Icons.verified_user_rounded,
                                  ),
                            label: controller.isStarting
                                ? FormLiveStatus(
                                    child: Text(
                                      strings.text('Opening Didit...'),
                                    ),
                                  )
                                : Text(strings.text('Start verification')),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.text('What you will need'),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 14),
                        const _Requirement(
                          icon: Icons.badge_outlined,
                          title: 'A valid ID',
                          subtitle: 'Passport, driver license, or national ID.',
                        ),
                        const SizedBox(height: 14),
                        const _Requirement(
                          icon: Icons.face_retouching_natural_rounded,
                          title: 'A quick selfie',
                          subtitle:
                              'Good lighting and a clear view of your face.',
                        ),
                        const SizedBox(height: 14),
                        const _Requirement(
                          icon: Icons.timer_outlined,
                          title: 'About 2 minutes',
                          subtitle: 'Didit guides you through the secure flow.',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings.text(
                            'Didit handles document and selfie capture. ITE Bank never stores your ID images.',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.muted,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'VERIFIED':
        return AppTheme.graphite;
      case 'PENDING':
        return AppTheme.amber;
      case 'REJECTED':
        return AppTheme.crimson;
      default:
        return AppTheme.muted;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'VERIFIED':
        return Icons.verified_rounded;
      case 'PENDING':
        return Icons.hourglass_top_rounded;
      case 'REJECTED':
        return Icons.gpp_bad_outlined;
      default:
        return Icons.shield_outlined;
    }
  }

  String _title(String status) {
    switch (status) {
      case 'VERIFIED':
        return 'You are verified';
      case 'PENDING':
        return 'Verification in progress';
      case 'REJECTED':
        return 'Verification needs attention';
      default:
        return 'Verify your identity';
    }
  }

  String _message(String status) {
    switch (status) {
      case 'VERIFIED':
        return 'Your identity is confirmed. Transfers and top ups are now available.';
      case 'PENDING':
        return 'Complete the Didit flow, then check your status. It can take a moment for the result to arrive.';
      case 'REJECTED':
        return 'Your last attempt was not approved. You can start a new verification session.';
      default:
        return 'Verify your identity to unlock transfers and top ups. It only takes a few minutes.';
    }
  }
}

class _Requirement extends StatelessWidget {
  const _Requirement({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppTheme.silver,
            borderRadius: BorderRadius.circular(12),
          ),
          child: DecorativeIcon(icon, color: AppTheme.ink, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                strings.text(title),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                strings.text(subtitle),
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
