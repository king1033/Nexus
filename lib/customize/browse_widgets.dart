// Shared workspace browse widgets used by the Customize (Skills) and Stash
// pages: fixed-size compact search, section heading, grid card, pill button,
// detail frame and hero. Ported from upstream C-118/C-121 and adapted to the
// non-plugin, non-optical Nexus workbench.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../base/smooth_scroll.dart';
import '../chat/floating/floating_registry.dart';
import '../chat/widgets/hover_builder.dart';
import '../chat/widgets/scroll_edge_fade.dart';
import '../ide/ide_hover.dart';
import '../ide/ide_spinning.dart';
import '../l10n/l10n.dart';
import '../settings/pages/settings_widgets.dart';
import '../theme/app_theme.dart';
import '../theme/codicons.dart';
import '../theme/workbench_theme.dart' show themeColors;
import '../workspace/workspace_page_header.dart' show WorkspaceWidthBuilder;

const double pluginBrowseMaxWidth = 1120.0;

/// Responsive horizontal inset for the plugins browse header and grid.
double pluginBrowseSideInset(double width) => width < 820 ? 20.0 : 36.0;

/// Responsive grid delegate used across plugins and Claude Code extensions.
SliverGridDelegateWithMaxCrossAxisExtent pluginGridDelegate() =>
    const SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 380,
      mainAxisExtent: 68,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
    );

/// Compact 32px-high search input whose size stays fixed on focus and input.
class CompactSearchField extends StatefulWidget {
  const CompactSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.placeholder,
    required this.expand,
    required this.onSubmit,
    required this.onClear,
    this.inlineTrailing,
    this.width = 228,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String placeholder;
  final bool expand;
  final VoidCallback onSubmit;
  final VoidCallback onClear;
  final Widget? inlineTrailing;
  final double width;

  @override
  State<CompactSearchField> createState() => _CompactSearchFieldState();
}

class _CompactSearchFieldState extends State<CompactSearchField> {
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final textStyle = TextStyle(
      color: SettingsColors.textPrimary,
      fontSize: 12.5,
      height: 1.2,
    );
    return ListenableBuilder(
      listenable: Listenable.merge([widget.controller, widget.focusNode]),
      builder: (context, _) {
        final focused = widget.focusNode.hasFocus;
        final hasValue = widget.controller.text.isNotEmpty;
        return MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.focusNode.requestFocus,
            child: Container(
              width: widget.expand ? null : widget.width,
              height: 32,
              decoration: BoxDecoration(
                color: focused ? SettingsColors.hover : SettingsColors.card,
                borderRadius: radius,
                border: Border.all(
                  color: focused ? AppColors.accent : Colors.transparent,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: Icon(
                      Codicons.search,
                      size: 14,
                      color: SettingsColors.textTertiary,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: widget.controller,
                      focusNode: widget.focusNode,
                      onSubmitted: (_) => widget.onSubmit(),
                      maxLines: 1,
                      style: textStyle,
                      cursorColor: AppColors.text,
                      cursorHeight: 14,
                      decoration: InputDecoration(
                        isDense: true,
                        isCollapsed: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.only(
                          right: hasValue ? 4 : (!focused ? 6 : 12),
                        ),
                        visualDensity: VisualDensity.standard,
                        hintText: widget.placeholder,
                        hintStyle: textStyle.copyWith(
                          color: SettingsColors.textTertiary,
                        ),
                        hintMaxLines: 1,
                      ),
                    ),
                  ),
                  if (hasValue) ...[
                    if (widget.inlineTrailing case final extra?) ...[
                      extra,
                      const SizedBox(width: 2),
                    ],
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: widget.onClear,
                        child: SizedBox(
                          width: 26,
                          height: double.infinity,
                          child: Icon(
                            Codicons.close,
                            size: 13,
                            color: SettingsColors.textTertiary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                  ] else if (!focused)
                    IgnorePointer(
                      child: Container(
                        margin: const EdgeInsets.only(right: 9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: SettingsColors.stroke),
                        ),
                        child: Text(
                          '/',
                          style: AppFonts.uiCodeStyle(10.5).copyWith(
                            color: SettingsColors.textQuaternary,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class PluginSectionHeading extends StatelessWidget {
  const PluginSectionHeading({
    super.key,
    required this.title,
    required this.count,
    this.trailing,
  });

  final String title;
  final int count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SettingsText.heading,
        ),
      ),
      const SizedBox(width: 6),
      Text(
        '$count',
        style: SettingsText.description.copyWith(
          color: SettingsColors.textQuaternary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      if (trailing case final trailing?) ...[
        const Spacer(),
        const SizedBox(width: 8),
        trailing,
      ],
    ],
  );
}

/// Bare icon without any background box or border.
class PluginBareIcon extends StatelessWidget {
  const PluginBareIcon({
    super.key,
    this.builder,
    required this.size,
    this.fallbackIcon = Codicons.package,
    this.fallbackSize,
  });

  final Widget Function(double size, Color color)? builder;
  final double size;
  final IconData fallbackIcon;
  final double? fallbackSize;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: builder != null
          ? builder!(size, SettingsColors.textPrimary)
          : Icon(
              fallbackIcon,
              size: fallbackSize ?? (size * 0.78),
              color: SettingsColors.iconTertiary,
            ),
    ),
  );
}

/// Borderless 68px single-row horizontal card for the browse grids.
class PluginGridCard extends StatefulWidget {
  const PluginGridCard({
    super.key,
    required this.title,
    this.description = '',
    this.descriptionColor,
    this.muted = false,
    this.iconBuilder,
    this.fallbackIcon = Codicons.package,
    this.trailing,
    required this.onTap,
  });

  final String title;
  final String description;
  final Color? descriptionColor;
  final bool muted;
  final Widget Function(double size, Color color)? iconBuilder;
  final IconData fallbackIcon;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  State<PluginGridCard> createState() => _PluginGridCardState();
}

class _PluginGridCardState extends State<PluginGridCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bg = _pressed || _hovered
        ? Color.alphaBlend(SettingsColors.hover, SettingsColors.card)
        : SettingsColors.card;
    return Semantics(
      button: true,
      label: widget.description.isEmpty
          ? widget.title
          : '${widget.title}. ${widget.description}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            height: 68,
            padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: switch (themeColors.get('contrastBorder')) {
                final border? => Border.all(color: border),
                null => null,
              },
            ),
            child: Row(
              children: [
                Opacity(
                  opacity: widget.muted ? 0.56 : 1,
                  child: PluginBareIcon(
                    builder: widget.iconBuilder,
                    size: 28,
                    fallbackIcon: widget.fallbackIcon,
                    fallbackSize: 22,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Opacity(
                        opacity: widget.muted ? 0.56 : 1,
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SettingsText.label.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                      ),
                      if (widget.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SettingsText.description.copyWith(
                            color:
                                widget.descriptionColor ??
                                SettingsColors.textTertiary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.trailing case final trailing?) ...[
                  const SizedBox(width: 10),
                  // Absorb tap gestures so toggling a switch or clicking '+'
                  // never opens the detail view underneath.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: trailing,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact 32px pill button (tonal borderless or solid accent primary).
class PluginPillButton extends StatelessWidget {
  const PluginPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.leading,
    this.trailingIcon,
    this.primary = false,
    this.compact = false,
    this.spinning = false,
    this.iconOnly = false,
    this.tooltip,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Widget? leading;
  final IconData? trailingIcon;
  final bool primary;
  final bool compact;
  final bool spinning;
  final bool iconOnly;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final colors = themeColors;
    Widget button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: HoverBuilder(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        builder: (context, hovered) {
          final Color bg;
          final Color fg;
          if (primary) {
            bg = enabled && hovered
                ? colors['button.hoverBackground']
                : colors['button.background'];
            fg = colors['button.foreground'];
          } else {
            bg = enabled && hovered
                ? Color.alphaBlend(SettingsColors.hover, SettingsColors.card)
                : SettingsColors.card;
            fg = SettingsColors.textPrimary;
          }
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Opacity(
              opacity: enabled || spinning ? 1 : 0.45,
              child: Container(
                height: compact ? 28 : 32,
                padding: EdgeInsets.symmetric(
                  horizontal: iconOnly
                      ? (compact ? 7 : 9)
                      : (compact ? 11 : 13),
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: primary ? Colors.transparent : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (spinning) ...[
                      IdeSpinning(
                        Icon(
                          Codicons.loading,
                          size: compact ? 12.5 : 13.5,
                          color: fg,
                        ),
                      ),
                      if (!iconOnly) const SizedBox(width: 6),
                    ] else if (leading case final leading?) ...[
                      leading,
                      if (!iconOnly) const SizedBox(width: 5),
                    ] else if (icon case final icon?) ...[
                      Icon(icon, size: compact ? 13 : 14, color: fg),
                      if (!iconOnly) const SizedBox(width: 5),
                    ],
                    if (!iconOnly)
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: compact ? 12 : 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    if (trailingIcon case final trailingIcon?
                        when !iconOnly) ...[
                      const SizedBox(width: 4),
                      Icon(trailingIcon, size: 12, color: fg),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (tooltip case final tip? when tip.isNotEmpty) {
      button = IdeHover(message: tip, child: button);
    }
    return button;
  }
}

class PluginDetailFrame extends StatefulWidget {
  const PluginDetailFrame({
    super.key,
    required this.title,
    required this.onBack,
    this.children = const [],
    this.body,
    this.backLabel,
    this.showMiniIcon = true,
    this.scrolled = false,
    this.showMini = false,
    this.iconBuilder,
    this.fallbackIcon = Codicons.package,
    this.trailing,
    this.miniTrailing,
  });

  final String title;
  final VoidCallback onBack;
  final String? backLabel;
  final bool showMiniIcon;

  /// External scroll state when [body] owns its own scrollable widget.
  final bool scrolled;
  final bool showMini;

  final Widget Function(double size, Color color)? iconBuilder;
  final IconData fallbackIcon;

  /// Always-visible actions pinned to the right of the sticky back bar.
  final Widget? trailing;

  /// Actions that fade into the sticky bar once the hero scrolls out of view
  /// (ignored when [trailing] is provided).
  final Widget? miniTrailing;
  final List<Widget> children;

  /// Custom body replacing the default centered [ListView] (for editors that
  /// manage their own scrolling). Receives the computed horizontal inset.
  final Widget Function(BuildContext context, double side)? body;

  static const maxWidth = 784.0;

  @override
  State<PluginDetailFrame> createState() => _PluginDetailFrameState();
}

class _PluginDetailFrameState extends State<PluginDetailFrame> {
  final _scroll = SmoothScrollController();
  bool _scrolled = false;
  bool _showMini = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final y = _scroll.offset;
    final scrolled = y > 8;
    final showMini = y > 76;
    if ((scrolled != _scrolled || showMini != _showMini) && mounted) {
      setState(() {
        _scrolled = scrolled;
        _showMini = showMini;
      });
    }
  }

  bool _handleKey(KeyEvent event) {
    if (!mounted ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    if (FloatingRegistry.isPopoverOpen) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final focusWidget = FocusManager.instance.primaryFocus?.context?.widget;
    if (focusWidget is EditableText) return false;
    widget.onBack();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return WorkspaceWidthBuilder(
      builder: (context, side, _) {
        final isScrolled = widget.body != null ? widget.scrolled : _scrolled;
        final isShowMini = widget.body != null ? widget.showMini : _showMini;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: 52,
              padding: EdgeInsets.symmetric(horizontal: side),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: isScrolled
                        ? SettingsColors.divider
                        : Colors.transparent,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Transform.translate(
                    offset: const Offset(-6, 0),
                    child: Semantics(
                      container: true,
                      button: true,
                      label: l10n.customizeBack,
                      excludeSemantics: true,
                      child: HoverBuilder(
                        cursor: SystemMouseCursors.click,
                        builder: (context, hovered) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onBack,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            height: 28,
                            padding: const EdgeInsets.fromLTRB(4, 0, 10, 0),
                            decoration: BoxDecoration(
                              color: hovered
                                  ? SettingsColors.hover
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Codicons.chevronLeft,
                                  size: 15,
                                  color: hovered
                                      ? SettingsColors.textPrimary
                                      : SettingsColors.textSecondary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  widget.backLabel ?? l10n.sidebarPlugins,
                                  style: SettingsText.label.copyWith(
                                    color: hovered
                                        ? SettingsColors.textPrimary
                                        : SettingsColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (widget.trailing == null || isShowMini)
                    Expanded(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 140),
                          child: isShowMini
                              ? Row(
                                  key: const ValueKey('detail-mini-title'),
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (widget.showMiniIcon) ...[
                                      PluginBareIcon(
                                        builder: widget.iconBuilder,
                                        size: 18,
                                        fallbackIcon: widget.fallbackIcon,
                                        fallbackSize: 14,
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Flexible(
                                      child: Text(
                                        widget.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: SettingsText.label.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  if (widget.trailing case final trailing?)
                    Expanded(
                      flex: isShowMini ? 2 : 1,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: trailing,
                        ),
                      ),
                    )
                  else if (widget.miniTrailing case final trailing?)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 140),
                      child: isShowMini
                          ? KeyedSubtree(
                              key: const ValueKey('detail-mini-trailing'),
                              child: trailing,
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
            Expanded(
              child: switch (widget.body) {
                final body? => body(context, side),
                null => ScrollEdgeFade(
                  fadeLength: 24,
                  repaint: _scroll,
                  child: ListView(
                    controller: _scroll,
                    padding: EdgeInsets.fromLTRB(side, 6, side, 88),
                    children: widget.children,
                  ),
                ),
              },
            ),
          ],
        );
      },
    );
  }
}

/// Borderless detail hero row aligned to the settings group's inset.
class PluginDetailHero extends StatelessWidget {
  const PluginDetailHero({
    super.key,
    required this.title,
    this.description = '',
    this.subtitle,
    this.iconBuilder,
    this.fallbackIcon = Codicons.package,
    this.trailing = const [],
  });

  final String title;
  final String description;
  final Widget? subtitle;
  final Widget Function(double size, Color color)? iconBuilder;
  final IconData fallbackIcon;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 28),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        PluginBareIcon(
          builder: iconBuilder,
          size: 44,
          fallbackIcon: fallbackIcon,
          fallbackSize: 28,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: SettingsText.title.copyWith(
                  fontSize: 20,
                  letterSpacing: -0.4,
                  height: 1.25,
                ),
              ),
              if (subtitle case final subtitle?) ...[
                const SizedBox(height: 3),
                subtitle,
              ] else if (description.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  description,
                  style: SettingsText.description.copyWith(fontSize: 13),
                ),
              ],
            ],
          ),
        ),
        if (trailing.isNotEmpty) ...[
          const SizedBox(width: 14),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, child) in trailing.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                child,
              ],
            ],
          ),
        ],
      ],
    ),
  );
}
