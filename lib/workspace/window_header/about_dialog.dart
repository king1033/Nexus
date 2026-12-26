import 'package:flutter/material.dart';

import '../../chat/panels/interaction_panel.dart';
import '../../chat/widgets/bao_wordmark.dart';
import '../../ide/ide_modal.dart';
import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../update/version.dart';

/// Help → About: what the app is, and which build this is.
Future<void> showAboutBaoCode(BuildContext context) => showIdeModal<void>(
  context,
  builder: (context) => const _AboutBaoCodeDialog(),
);

class _AboutBaoCodeDialog extends StatelessWidget {
  const _AboutBaoCodeDialog();

  @override
  Widget build(BuildContext context) {
    return IdeModal(
      maxWidth: 380,
      bodyPadding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const NexusWordmark.withIcon(),
              const SizedBox(width: 10),
              Text(
                currentAppVersion.marketing,
                style: TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 12,
                  fontFamily: AppFonts.mono,
                  fontFamilyFallback: AppFonts.monoFallbacks,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.l10n.aboutTagline,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.l10n.aboutDescription,
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: PanelButton(
              label: context.l10n.commonClose,
              primary: true,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}
