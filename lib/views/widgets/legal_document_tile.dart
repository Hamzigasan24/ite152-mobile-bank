import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/app_strings.dart';
import 'decorative_icon.dart';

typedef LegalUrlOpener = Future<bool> Function(Uri uri);

enum LegalDocument { privacy, terms }

class LegalDocumentTile extends StatelessWidget {
  const LegalDocumentTile.privacy({super.key, this.opener})
    : document = LegalDocument.privacy;
  const LegalDocumentTile.terms({super.key, this.opener})
    : document = LegalDocument.terms;

  final LegalDocument document;
  final LegalUrlOpener? opener;

  Future<void> _open(BuildContext context) async {
    final uri = switch (document) {
      LegalDocument.privacy => AppConfig.privacyPolicyUri,
      LegalDocument.terms => AppConfig.termsUri,
    };
    if (uri != null) {
      try {
        final opened =
            await (opener?.call(uri) ??
                launchUrl(uri, mode: LaunchMode.externalApplication));
        if (opened) return;
      } on PlatformException {
        // A browser may be unavailable even when the URL is valid.
      }
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.of(context).text(switch (document) {
            LegalDocument.privacy => 'Could not open the privacy policy.',
            LegalDocument.terms => 'Could not open the terms of service.',
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPrivacy = document == LegalDocument.privacy;
    return Semantics(
      link: true,
      child: ListTile(
        minTileHeight: 56,
        visualDensity: VisualDensity.standard,
        leading: DecorativeIcon(
          isPrivacy ? Icons.privacy_tip_outlined : Icons.description_outlined,
        ),
        title: Text(
          AppStrings.of(context)
              .text(isPrivacy ? 'Privacy Policy' : 'Terms of Service'),
        ),
        trailing: const DecorativeIcon(Icons.open_in_new_rounded, size: 18),
        onTap: () => _open(context),
      ),
    );
  }
}
