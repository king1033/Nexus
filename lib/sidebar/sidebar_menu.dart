import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../chat/floating/floating_layer.dart';
import '../chat/floating/floating_placement.dart';
import '../chat/floating/floating_registry.dart';
import '../ide/ide_menu.dart' show IdeMenuColors;
import '../theme/app_theme.dart';
import '../theme/workbench_theme.dart' show themeColors;

class SidebarMenuItem {
  const SidebarMenuItem(
    this.label, {
    required this.onSelected,
    this.icon,
    this.checked = false,
    this.destructive = false,
    this.detail,
    this.leading,
  }) : divider = false;

  /// A line between items.
  const SidebarMenuItem.divider()
    : label = '',
      onSelected = _none,
      icon = null,
      checked = false,
      destructive = false,
      detail = null,
      leading = null,
      divider = true;

  static void _none() {}

  final String label;
  final VoidCallback onSelected;
  final IconData? icon;
  final bool checked;
  final bool destructive;

  /// Fainter, after the label.
  final String? detail;

  /// In place of [icon].
  final Widget? leading;
  final bool divider;
}

/// Opens a menu of [items] from [child]: [builder] gets the state, whose
/// [SidebarMenuState.open] shows it under the child or, given a pointer
/// position (a right click), at that point.
class SidebarMenu extends StatefulWidget {
  const SidebarMenu({
    super.key,
    required this.items,
    required this.builder,
    this.placement = (side: FloatingSide.bottom, align: FloatingAlign.start),
    this.width = 184,
  });

  final List<SidebarMenuItem> Function() items;
  final Widget Function(BuildContext context, SidebarMenuState menu) builder;
  final FloatingPlacement placement;
  final double width;

  @override
  State<SidebarMenu> createState() => SidebarMenuState();
}

class SidebarMenuState extends State<SidebarMenu> {
  final Object _tapRegion = Object();
  bool _open = false;
  bool _listeningKeys = false;
  int _openGeneration = 0;

  /// Where to open, in the child's coordinates; null for under it.
  Offset? _at;

  bool get isOpen => _open;

  @override
  void dispose() {
    _stopListeningKeys();
    if (_open) FloatingRegistry.closePopover(this);
    super.dispose();
  }

  void _startListeningKeys() {
    if (_listeningKeys) return;
    _listeningKeys = true;
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  void _stopListeningKeys() {
    if (!_listeningKeys) return;
    _listeningKeys = false;
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
  }

  /// Opens the menu, at [globalPosition] if given; toggles it when opened
  /// the same way again.
  void open([Offset? globalPosition]) {
    if (_open && globalPosition == null) {
      close();
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    _openGeneration++;
    setState(() {
      _open = true;
      _at = globalPosition == null || box == null
          ? null
          : box.globalToLocal(globalPosition);
    });
    _startListeningKeys();
    FloatingRegistry.openPopover(this, () {
      if (mounted) close();
    }, onKey: _handleKey);
  }

  KeyEventResult? _handleKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      close();
      return KeyEventResult.handled;
    }
    return null;
  }

  // Fallback for when focus is outside widgets that call
  // FloatingRegistry.handleKey: defer to a microtask so a focused list or
  // composer still gets to handle Escape first without clearing its selection.
  bool _handleHardwareKey(KeyEvent event) {
    if (_open &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      final generation = _openGeneration;
      scheduleMicrotask(() {
        if (mounted && _open && _openGeneration == generation) close();
      });
    }
    return false;
  }

  void close() {
    if (!_open) return;
    _stopListeningKeys();
    setState(() => _open = false);
    FloatingRegistry.closePopover(this);
  }

  void _select(SidebarMenuItem item) {
    close();
    item.onSelected();
  }

  @override
  Widget build(BuildContext context) {
    final at = _at;
    return FloatingLayer(
      visible: _open,
      placement: at == null
          ? widget.placement
          : (side: FloatingSide.bottom, align: FloatingAlign.start),
      gap: at == null ? 4 : 2,
      anchorRect: at == null
          ? null
          : (box) => Rect.fromLTWH(box.left + at.dx, box.top + at.dy, 0, 0),
      tapRegionGroupId: _tapRegion,
      onTapOutside: close,
      builder: _buildMenu,
      child: TapRegion(
        groupId: _tapRegion,
        child: widget.builder(context, this),
      ),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final items = widget.items();
    final colors = themeColors;
    return Container(
      width: widget.width,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors['menu.background'],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors['menu.border']),
        boxShadow: [
          BoxShadow(
            color: colors['widget.shadow'],
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items)
            if (item.divider)
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                color: colors['menu.separatorBackground'],
              )
            else
              _MenuRow(item: item, onTap: () => _select(item)),
        ],
      ),
    );
  }
}

class _MenuRow extends StatefulWidget {
  const _MenuRow({required this.item, required this.onTap});

  final SidebarMenuItem item;
  final VoidCallback onTap;

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final colors = themeColors;
    final color = item.destructive
        ? colors['errorForeground']
        : _hovered
        ? IdeMenuColors.selectionForeground
        : IdeMenuColors.foreground;
    final outline = _hovered && colors.highContrast
        ? IdeMenuColors.selectionBorder
        : null;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _hovered
                ? IdeMenuColors.selectionBackground
                : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          foregroundDecoration: outline == null
              ? null
              : BoxDecoration(
                  border: Border.all(color: outline),
                  borderRadius: BorderRadius.circular(5),
                ),
          child: Row(
            children: [
              if (item.leading case final leading?) ...[
                SizedBox.square(dimension: 14, child: Center(child: leading)),
                const SizedBox(width: 8),
              ] else if (item.icon case final icon?) ...[
                Icon(
                  icon,
                  size: 14,
                  color: item.destructive ? color : AppColors.textMuted,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 12.5),
                ),
              ),
              if (item.detail case final detail?) ...[
                const SizedBox(width: 8),
                Text(
                  detail,
                  style: TextStyle(color: AppColors.textFaint, fontSize: 11.5),
                ),
              ],
              if (item.checked) ...[
                const SizedBox(width: 6),
                Icon(Icons.check_rounded, size: 14, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
