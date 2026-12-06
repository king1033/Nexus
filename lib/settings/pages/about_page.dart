import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../chat/widgets/bao_wordmark.dart';
import '../../icons/brand_logos.dart' show NexusLogo;
import '../../ide/ide_button.dart';
import '../../l10n/l10n.dart';
import '../../link/link_host.dart';
import '../../theme/app_theme.dart';
import '../../theme/codicons.dart';
import '../../tips/star_prompt.dart' show StarPrompt;
import '../../update/version.dart';
import '../../workspace/editor_launcher.dart' show openExternal;
import 'settings_widgets.dart';

/// Settings → About: what Nexus is, which build this is, and where it
/// is made in the open: its repository (a star there helps others find
/// it), and where to tell of a problem; and this computer's device id,
/// for a relay's list of devices admitted.
class AboutSettingsPage extends StatelessWidget {
  const AboutSettingsPage({super.key, this.host});

  /// The phones' link, whose key is the device id; none, none shown.
  final LinkHost? host;

  static final issues = StarPrompt.repository.replace(
    path: '${StarPrompt.repository.path}/issues',
  );

  void _open(Uri url) => unawaited(openExternal('$url'));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final repository = StarPrompt.repository;
    return SettingsPage(
      title: l10n.settingsSectionAbout,
      lead: Padding(
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 0),
        child: Row(
          children: [
            const NexusLogo(size: 64),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const NexusWordmark(),
                      Text(
                        l10n.aboutVersion(
                          currentAppVersion.marketing,
                          currentAppVersion.build,
                        ),
                        style: TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 12,
                          fontFamily: AppFonts.mono,
                          fontFamilyFallback: AppFonts.monoFallbacks,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.aboutTagline, style: SettingsText.lead),
                  const SizedBox(height: 6),
                  Text(
                    l10n.aboutUpstreamCredit,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      children: [
        SettingsCard(
          children: [
            SettingsRow(
              label: 'GitHub',
              description: l10n.aboutRepository(
                '${repository.host}${repository.path}',
              ),
              trailing: IdeButton(
                label: l10n.starPromptStar,
                icon: Codicons.star,
                onPressed: () => _open(repository),
              ),
            ),
            SettingsRow(
              label: l10n.aboutFeedback,
              description: '${issues.host}${issues.path}',
              trailing: IdeButton(
                label: l10n.aboutOpen,
                secondary: true,
                onPressed: () => _open(issues),
              ),
            ),
            if (host case final host?) _DeviceIdRow(host: host),
          ],
        ),
      ],
    );
  }
}

/// This computer's id on the network, copied with a click: what a relay
/// that admits only the devices listed needs on its list.
class _DeviceIdRow extends StatefulWidget {
  const _DeviceIdRow({required this.host});

  final LinkHost host;

  @override
  State<_DeviceIdRow> createState() => _DeviceIdRowState();
}

class _DeviceIdRowState extends State<_DeviceIdRow> {
  bool _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _copy(String id) {
    unawaited(Clipboard.setData(ClipboardData(text: id)));
    _copiedTimer?.cancel();
    setState(() => _copied = true);
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: widget.host,
      builder: (context, _) {
        final id = widget.host.id;
        if (id.isEmpty) return const SizedBox.shrink();
        return SettingsRow(
          label: l10n.aboutDeviceId,
          below: [
            Text(
              id,
              style: TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontFamily: AppFonts.mono,
                fontFamilyFallback: AppFonts.monoFallbacks,
              ),
            ),
          ],
          trailing: IdeButton(
            label: _copied ? l10n.mobilePairCopied : l10n.aboutCopy,
            icon: _copied ? Codicons.check : Codicons.copy,
            secondary: true,
            onPressed: () => _copy(id),
          ),
        );
      },
    );
  }
}
