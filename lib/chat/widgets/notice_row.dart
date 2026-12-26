import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../theme/workbench_theme.dart' show themeColors;
import '../chat_models.dart';
import '../compaction_text.dart';
import 'markdown_view.dart';

/// A line from the runtime rather than the agent: a compaction divider, a
/// retry or error, a hint, or the output of a command run in the session.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.item});

  final NoticeItem item;

  @override
  Widget build(BuildContext context) {
    final text = switch (item) {
      NoticeItem(compaction: final note?) => note.describe(context.l10n),
      NoticeItem(:final accountSwitch?) => switch (accountSwitch.account) {
        final account? when account.isNotEmpty =>
          context.l10n.noticeAccountSwitch(accountSwitch.target, account),
        _ => context.l10n.noticeAccountSwitchUnknown(accountSwitch.target),
      },
      _ => item.text,
    };
    switch (item.kind) {
      case NoticeKind.compaction || NoticeKind.accountSwitch:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final label = Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textFaint, fontSize: 12),
              );
              const dividerGap = 10.0;
              const iconSize = 13.0;
              const labelGap = 6.0;
              const fixedWidth = dividerGap * 2 + iconSize + labelGap;
              final width = constraints.maxWidth;
              if (!constraints.hasBoundedWidth || width <= fixedWidth) {
                return label;
              }
              // Only the dividers share the leftover width. The label takes
              // its natural width up to a limit so longer labels can wrap.
              final minDivider = width >= 160 ? 24.0 : 8.0;
              return Row(
                children: [
                  Expanded(child: Divider(color: AppColors.partBorder)),
                  const SizedBox(width: dividerGap),
                  Icon(
                    item.kind == NoticeKind.accountSwitch
                        ? Icons.swap_horiz_rounded
                        : Icons.compress_rounded,
                    size: iconSize,
                    color: AppColors.textFaint,
                  ),
                  const SizedBox(width: labelGap),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(
                        0.0,
                        width - fixedWidth - minDivider * 2,
                      ),
                    ),
                    child: label,
                  ),
                  const SizedBox(width: dividerGap),
                  Expanded(child: Divider(color: AppColors.partBorder)),
                ],
              );
            },
          ),
        );
      case NoticeKind.command:
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.partBorder),
          ),
          child: MarkdownView(
            text,
            style: MarkdownView.baseStyle.copyWith(fontSize: 13),
          ),
        );
      case NoticeKind.retry ||
          NoticeKind.error ||
          NoticeKind.info ||
          NoticeKind.warning:
        final error = themeColors['errorForeground'];
        final (icon, color) = switch (item.kind) {
          NoticeKind.error => (Icons.error_outline_rounded, error),
          NoticeKind.warning || NoticeKind.retry => (
            Icons.warning_amber_rounded,
            themeColors['notificationsWarningIcon.foreground'],
          ),
          _ => (Icons.info_outline_rounded, AppColors.textMuted),
        };
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    color: item.kind == NoticeKind.error
                        ? error
                        : AppColors.textMuted,
                    fontSize: 12.5,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }
}
