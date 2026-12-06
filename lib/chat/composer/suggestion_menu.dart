import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ide/ide_hover.dart';
import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../theme/material_file_icons.dart';
import '../../theme/workbench_theme.dart' show themeColors;
import 'composer_mock_data.dart';

/// A ranked suggestion with the indexes of the query characters it matched.
class SuggestionMatch {
  const SuggestionMatch(this.suggestion, this.matched);

  final Suggestion suggestion;
  final List<int> matched;
}

List<SuggestionMatch> rankSuggestions(List<Suggestion> source, String query) {
  final scored = <(SuggestionMatch, int)>[];
  for (final suggestion in source) {
    final match = fuzzyMatch(suggestion.label, query);
    if (match != null) {
      scored.add((SuggestionMatch(suggestion, match.indexes), match.score));
    }
  }
  if (query.isNotEmpty) scored.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (match, _) in scored) match];
}

/// [source] (in groups, see [Suggestion.group]) that match [query]: the
/// groups in their order, each's best matches first.
List<SuggestionMatch> rankGroupedSuggestions(
  List<Suggestion> source,
  String query,
) {
  final groups = <String?, List<Suggestion>>{};
  for (final suggestion in source) {
    (groups[suggestion.group] ??= []).add(suggestion);
  }
  return [for (final group in groups.values) ...rankSuggestions(group, query)];
}

bool _isPath(Suggestion suggestion) =>
    suggestion.kind == SuggestionKind.file ||
    suggestion.kind == SuggestionKind.folder;

const _pathLabelStyle = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600);
const _pathDetailStyle = TextStyle(fontSize: 11.5);

double _measure(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

String _elidePath(BuildContext context, String path, double width) {
  if (_measure(context, path, _pathDetailStyle) <= width) return path;
  for (final separator in RegExp(r'[\\/]').allMatches(path)) {
    final candidate = '…${path.substring(separator.start)}';
    if (_measure(context, candidate, _pathDetailStyle) <= width) {
      return candidate;
    }
  }
  final characters = path.characters.toList(growable: false);
  var from = 1;
  var to = characters.length;
  while (from < to) {
    final middle = (from + to) ~/ 2;
    final candidate = '…${characters.skip(middle).join()}';
    if (_measure(context, candidate, _pathDetailStyle) <= width) {
      to = middle;
    } else {
      from = middle + 1;
    }
  }
  return '…${characters.skip(from).join()}';
}

/// Keyboard-driven popup for @mentions and /commands. The composer owns the
/// highlighted index; this widget only renders and reports pointer input.
///
/// Suggestions with a [Suggestion.group] are listed under its heading (a
/// conversation's project folder), where it changes: the headings are not
/// for picking, so the arrows go from suggestion to suggestion over them.
class SuggestionMenu extends StatefulWidget {
  const SuggestionMenu({
    super.key,
    required this.title,
    required this.matches,
    required this.highlighted,
    required this.onHighlight,
    required this.onSelect,
  });

  final String title;
  final List<SuggestionMatch> matches;
  final int highlighted;
  final ValueChanged<int> onHighlight;
  final ValueChanged<int> onSelect;

  static const _minWidth = 360.0;
  static const _maxWidth = 600.0;

  double _width(BuildContext context, double available) {
    final ceiling = math.min(available, _maxWidth);
    var width = math.min(ceiling, _minWidth);
    for (final match in matches) {
      if (width >= ceiling) break;
      final suggestion = match.suggestion;
      if (!_isPath(suggestion)) continue;
      final label = _measure(context, suggestion.label, _pathLabelStyle);
      final detail = _measure(context, suggestion.detail, _pathDetailStyle);
      // Border and list padding, row controls, and the gap between texts.
      width = math.max(width, label + detail + 76);
    }
    return math.min(width.ceilToDouble(), ceiling);
  }

  static const _rowHeight = 30.0;
  static const _headingHeight = 26.0;
  static const _maxVisibleRows = 8;

  @override
  State<SuggestionMenu> createState() => _SuggestionMenuState();
}

class _SuggestionMenuState extends State<SuggestionMenu> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(SuggestionMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlighted != widget.highlighted) _revealHighlighted();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// The rows: each suggestion, by its index, after the heading of its
  /// group where that changes.
  List<({int index, String? heading})> get _entries {
    final entries = <({int index, String? heading})>[];
    String? group;
    for (final (index, match) in widget.matches.indexed) {
      final next = match.suggestion.group;
      if (next != null && next != group) {
        entries.add((index: index, heading: next));
      }
      group = next;
      entries.add((index: index, heading: null));
    }
    return entries;
  }

  static double _heightOf(({int index, String? heading}) entry) =>
      entry.heading == null
      ? SuggestionMenu._rowHeight
      : SuggestionMenu._headingHeight;

  void _revealHighlighted() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    var top = 0.0;
    for (final entry in _entries) {
      if (entry.heading == null && entry.index == widget.highlighted) break;
      top += _heightOf(entry);
    }
    // The first of a group shows with its heading.
    final heading = _entries.any(
      (e) => e.heading != null && e.index == widget.highlighted,
    );
    final bottom = top + SuggestionMenu._rowHeight;
    if (heading) top -= SuggestionMenu._headingHeight;
    if (top < position.pixels) {
      _scrollController.jumpTo(top);
    } else if (bottom > position.pixels + position.viewportDimension) {
      _scrollController.jumpTo(bottom - position.viewportDimension);
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: LayoutBuilder(
      builder: (context, constraints) =>
          _buildMenu(context, constraints.maxWidth),
    ),
  );

  Widget _buildMenu(BuildContext context, double availableWidth) {
    final entries = _entries;
    final height = entries.isEmpty
        ? SuggestionMenu._rowHeight
        : entries.fold(0.0, (sum, entry) => sum + _heightOf(entry));
    final colors = themeColors;
    // The editor's suggest widget, as the chat input's completions upstream.
    return Container(
      width: widget._width(context, availableWidth),
      decoration: BoxDecoration(
        color: colors['editorSuggestWidget.background'],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors['editorSuggestWidget.border']),
        boxShadow: [
          BoxShadow(
            color: colors['widget.shadow'],
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 3),
            child: Text(
              widget.title,
              style: TextStyle(
                color: AppColors.textFaint,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          // Up to its natural height, less when the window has no room
          // (the floating layer caps it).
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    height.clamp(
                      0,
                      SuggestionMenu._maxVisibleRows *
                          SuggestionMenu._rowHeight,
                    ) +
                    8,
              ),
              child: widget.matches.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n.composerNoResults,
                        style: TextStyle(
                          color: AppColors.textFaint,
                          fontSize: 12.5,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      itemExtentBuilder: (index, _) => index < entries.length
                          ? _heightOf(entries[index])
                          : null,
                      itemCount: entries.length,
                      itemBuilder: (context, at) {
                        final (:index, :heading) = entries[at];
                        if (heading != null) return _GroupHeading(heading);
                        return _SuggestionRow(
                          match: widget.matches[index],
                          highlighted: index == widget.highlighted,
                          onHover: () => widget.onHighlight(index),
                          onTap: () => widget.onSelect(index),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.match,
    required this.highlighted,
    required this.onHover,
    required this.onTap,
  });

  final SuggestionMatch match;
  final bool highlighted;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _buildRow(context, constraints.maxWidth),
  );

  Widget _buildRow(BuildContext context, double width) {
    final suggestion = match.suggestion;
    final isPath = _isPath(suggestion);
    final isCommand = suggestion.kind == SuggestionKind.command;
    final colors = themeColors;
    final outline = highlighted
        ? colors.get('editorSuggestWidget.focusOutline')
        : null;
    final label = Text.rich(
      _highlightedLabel(
        isCommand ? '/${suggestion.label}' : suggestion.label,
        isCommand ? 1 : 0,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final contentWidth = math.max(0.0, width - (highlighted ? 54 : 36));
    final labelRoom = suggestion.detail.isEmpty
        ? contentWidth
        : math.max(
            0.0,
            math.min(contentWidth - 8, math.max(80.0, contentWidth * .65)),
          );
    final labelWidth = isPath
        ? _measure(context, suggestion.label, _pathLabelStyle)
        : 0.0;
    final detailRoom = math.max(
      0.0,
      contentWidth - math.min(labelRoom, labelWidth) - 8,
    );
    final detail = isPath && suggestion.detail.isNotEmpty
        ? _elidePath(context, suggestion.detail, detailRoom)
        : suggestion.detail;
    // The editor keeps the focus while the arrows move the highlight: the
    // row says it is the one Enter takes.
    final row = Semantics(
      button: true,
      selected: highlighted,
      excludeSemantics: true,
      label: [
        isCommand ? '/${suggestion.label}' : suggestion.label,
        if (suggestion.detail.isNotEmpty) suggestion.detail,
        ?suggestion.group,
      ].join(', '),
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onHover: (_) {
          if (!highlighted) onHover();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: highlighted
                  ? colors['editorSuggestWidget.selectedBackground']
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
                SizedBox(
                  width: 18,
                  child: switch (suggestion.kind) {
                    SuggestionKind.file => FileIcon(suggestion.label, size: 15),
                    SuggestionKind.folder => FolderIcon(
                      suggestion.label,
                      size: 15,
                    ),
                    _ => Icon(
                      suggestion.kind == SuggestionKind.session
                          ? Icons.chat_bubble_outline_rounded
                          : suggestion.icon,
                      size: 14,
                      color: highlighted
                          ? colors['editorSuggestWidget.selectedIconForeground']
                          : AppColors.textMuted,
                    ),
                  },
                ),
                const SizedBox(width: 6),
                if (suggestion.detail.isEmpty || contentWidth < 60)
                  Expanded(child: label)
                else ...[
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: labelRoom),
                    child: label,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _pathDetailStyle.copyWith(
                        color: AppColors.textFaint,
                      ),
                    ),
                  ),
                ],
                // An icon rather than '↵': no bundled font has that glyph,
                // and on the web the fallback font is fetched on first use.
                if (highlighted)
                  Icon(
                    Icons.keyboard_return_rounded,
                    size: 12,
                    color: AppColors.textFaint,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (isPath &&
        (labelWidth > labelRoom ||
            detail != suggestion.detail ||
            (suggestion.detail.isNotEmpty && contentWidth < 60))) {
      return IdeHover(
        message: suggestion.value,
        excludeFromSemantics: true,
        child: row,
      );
    }
    return row;
  }

  TextSpan _highlightedLabel(String label, int offset) {
    final hits = {for (final index in match.matched) index + offset};
    final colors = themeColors;
    return TextSpan(
      style: TextStyle(
        color:
            colors[highlighted
                ? 'editorSuggestWidget.selectedForeground'
                : 'editorSuggestWidget.foreground'],
        fontSize: 12.5,
      ),
      children: [
        for (var i = 0; i < label.length; i++)
          TextSpan(
            text: label[i],
            style: hits.contains(i)
                ? TextStyle(
                    color:
                        colors[highlighted
                            ? 'editorSuggestWidget.focusHighlightForeground'
                            : 'editorSuggestWidget.highlightForeground'],
                    fontWeight: FontWeight.w600,
                  )
                : null,
          ),
      ],
    );
  }
}

/// Over a group's suggestions: its project's folder.
class _GroupHeading extends StatelessWidget {
  const _GroupHeading(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
      child: Row(
        children: [
          SizedBox(width: 18, child: FolderIcon(name, size: 14)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textFaint,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
