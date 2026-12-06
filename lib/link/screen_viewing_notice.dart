import 'package:flutter/material.dart';

import '../ide/ide_button.dart' show IdeButtonColors;
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/codicons.dart';
import '../theme/workbench_theme.dart' show themeColors;
import 'screen_viewing_authorization.dart';

/// Kept above the main window's routes so a local stop is still within reach
/// when settings or another dialog is open.
class ScreenViewingNotice extends StatelessWidget {
  const ScreenViewingNotice({
    super.key,
    required this.authorization,
    required this.child,
  });

  final ScreenViewingAuthorization authorization;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      child,
      ListenableBuilder(
        listenable: authorization,
        builder: (context, _) {
          final request = authorization.current;
          if (request == null) return const SizedBox.shrink();
          return Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                12,
                AppMetrics.titleBarHeight + 8,
                12,
                8,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: _NoticeCard(
                  key: ObjectKey(request),
                  request: request,
                  authorization: authorization,
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    super.key,
    required this.request,
    required this.authorization,
  });

  final ScreenViewingRequest request;
  final ScreenViewingAuthorization authorization;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pending = request.phase == ScreenViewingPhase.pending;
    final title = switch ((request.control, request.phase)) {
      (false, ScreenViewingPhase.pending) => l10n.screenViewingRequestTitle,
      (false, ScreenViewingPhase.starting) => l10n.screenViewingStartingTitle,
      (false, ScreenViewingPhase.viewing) => l10n.screenViewingActiveTitle,
      (true, ScreenViewingPhase.pending) => l10n.screenControlRequestTitle,
      (true, ScreenViewingPhase.starting) => l10n.screenControlStartingTitle,
      (true, ScreenViewingPhase.viewing) => l10n.screenControlActiveTitle,
    };
    final colors = themeColors;
    final foreground = colors['notifications.foreground'];
    return Material(
      color: colors['notifications.background'],
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors['notifications.border']),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Codicons.eye, size: 18, color: foreground),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final line in [
                l10n.screenViewingDevice(request.device),
                l10n.screenViewingDisplay(request.display),
                request.control
                    ? l10n.screenControlDescription
                    : l10n.screenViewingReadOnly,
              ])
                Text(line, style: TextStyle(color: foreground, fontSize: 12)),
              if (authorization.clipboard case final clipboard?) ...[
                const Divider(),
                Text(
                  clipboard.write
                      ? l10n.screenClipboardWritePrompt
                      : l10n.screenClipboardReadPrompt,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.screenClipboardLocalInput,
                  style: TextStyle(color: foreground, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    _button(
                      l10n.screenViewingDeny,
                      () => authorization.decideClipboard(clipboard, false),
                    ),
                    ValueListenableBuilder<bool>(
                      valueListenable: clipboard.localInputActive,
                      builder: (_, local, _) => _button(
                        l10n.screenClipboardAllowOnce,
                        local
                            ? () =>
                                  authorization.decideClipboard(clipboard, true)
                            : null,
                        primary: true,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (pending) ...[
                    _button(
                      l10n.screenViewingDeny,
                      () => authorization.deny(request),
                    ),
                    _button(
                      request.control
                          ? l10n.screenControlAllowOnce
                          : l10n.screenViewingAllowOnce,
                      () => authorization.approve(request),
                      primary: true,
                    ),
                  ] else
                    _button(
                      request.control
                          ? l10n.screenControlStop
                          : l10n.screenViewingStop,
                      () => authorization.invalidate(request),
                      primary: true,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(String label, VoidCallback? action, {bool primary = false}) =>
      TextButton(
        onPressed: action,
        style: TextButton.styleFrom(
          foregroundColor: primary
              ? IdeButtonColors.foreground
              : IdeButtonColors.secondaryForeground,
          backgroundColor: primary
              ? IdeButtonColors.background
              : IdeButtonColors.secondaryBackground,
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
        child: Text(label),
      );
}
