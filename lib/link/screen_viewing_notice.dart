import 'package:flutter/material.dart';

import '../ide/ide_button.dart' show IdeButtonColors;
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/workbench_theme.dart' show themeColors;
import 'screen_viewing_authorization.dart';

/// Only clipboard consent needs an overlay above the workbench routes.
class ScreenViewingNotice extends StatelessWidget {
  const ScreenViewingNotice({
    super.key,
    required this.authorization,
    required this.child,
  });

  final ScreenViewingAuthorization authorization;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: authorization,
    child: child,
    builder: (context, child) {
      final clipboard = authorization.clipboard;
      // Keep the workbench at the same position in the tree when consent opens.
      return Stack(
        fit: StackFit.expand,
        children: [
          child!,
          if (clipboard != null)
            Align(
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
                  child: _clipboardCard(context, clipboard),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _clipboardCard(BuildContext context, ScreenClipboardRequest request) {
    final l10n = context.l10n;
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
              Text(
                request.write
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
                    () => authorization.decideClipboard(request, false),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: request.localInputActive,
                    builder: (_, local, _) => _button(
                      l10n.screenClipboardAllowOnce,
                      local
                          ? () => authorization.decideClipboard(request, true)
                          : null,
                      primary: true,
                    ),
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
