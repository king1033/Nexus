import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../customize/customization_store.dart';
import '../../customize/plugin_ui_slots.dart';
import '../../ide/ide_hover.dart';
import '../../theme/app_theme.dart';

/// Read-only labels in the input dock, loaded through the project host's store.
class PluginSlotBar extends StatefulWidget {
  const PluginSlotBar({super.key, required this.store, required this.project});

  final CustomizationStore store;
  final String? project;

  @override
  State<PluginSlotBar> createState() => _PluginSlotBarState();
}

class _PluginSlotBarState extends State<PluginSlotBar> {
  late final AppLifecycleListener _lifecycle;
  List<PluginPromptLabel> _labels = const [];
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _reload);
    _reload();
  }

  @override
  void didUpdateWidget(PluginSlotBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store ||
        oldWidget.project != widget.project) {
      _labels = const [];
      _reload();
    }
  }

  void _reload() => unawaited(_load());

  Future<void> _load() async {
    final generation = ++_generation;
    List<PluginPromptLabel> labels;
    try {
      labels = await widget.store.promptLabels(project: widget.project);
    } on Exception {
      labels = const [];
    }
    if (mounted && generation == _generation) {
      setState(() => _labels = labels);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_labels.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          for (final label in _labels)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: IdeHover(
                message: '${label.plugin} · ${label.text}',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.bubbleFill,
                      border: Border.all(color: AppColors.bubbleBorder()),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      child: Text(
                        '${label.plugin} · ${label.text}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
