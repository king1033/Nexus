import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../channel/channel_setup.dart' show ChannelSetup;
import '../../icons/brand_logos.dart' show ClaudeColorLogo;
import '../../kernel/agent_kernel.dart';
import '../../kernel/kernel_types.dart';
import '../../l10n/l10n.dart';
import '../../models/model_provider.dart'
    show ProviderProtocol, builtinProviderId, parseModelRef;
import '../../models/model_providers.dart';
import '../../models/model_runtime.dart' show codexService;
import '../../models/model_welcome.dart';
import '../../settings/settings_dialog.dart'
    show SettingsOpener, SettingsSection;
import '../../theme/app_theme.dart';
import '../../theme/codicons.dart';
import '../chat_session.dart';
import '../resume_after_reset.dart';
import '../widgets/hover_builder.dart';
import 'composer_picker.dart';

/// User-defined order of the model picker's left category rail
/// (`chat.modelPickerRailOrder` in settings.json): the model provider IDs
/// (the built-in one included). Any rail not listed stays after the saved
/// ones in its default order.
abstract final class ModelPickerRailOrderSetting {
  static const settingKey = 'chat.modelPickerRailOrder';

  static List<String> parse(Object? value) {
    if (value is! List) return const [];
    final seen = <String>{};
    return [
      for (final entry in value)
        if (entry is String && entry.isNotEmpty && seen.add(entry)) entry,
    ];
  }

  /// Merges a newly ordered subset of [visibleIds] into [saved], keeping any
  /// temporarily hidden categories in their existing slots.
  static List<String> merge(List<String> saved, List<String> visibleIds) {
    final visibleSeen = <String>{};
    final visible = [
      for (final id in visibleIds)
        if (id.isNotEmpty && visibleSeen.add(id)) id,
    ];
    final savedSeen = <String>{};
    var cursor = 0;
    return [
      for (final id in saved)
        if (id.isNotEmpty && savedSeen.add(id))
          if (visibleSeen.contains(id)) visible[cursor++] else id,
      ...visible.sublist(cursor),
    ];
  }

  static List<String> Function() current = () => const [];
  static Listenable? changes;
  static void Function(List<String> order)? write;
}

/// The pill that picks [session]'s model, each model's settings (its
/// effort, its context) beside it: the composer's, and the one a plan is
/// started with. When the model catalog has two or more categories (the
/// built-in models plus each model provider's), a left rail switches
/// between them; a single category stays a single-pane model list. With no
/// model to run on, one that sets a model up ([showModelWelcome]); nothing
/// where the kernel picks no model.
class SessionModelPicker extends StatefulWidget {
  const SessionModelPicker({
    super.key,
    required this.session,
    this.pickerKey,
    this.tooltip,
    this.tapRegionGroupId,
    this.focusNode,
  });

  final ChatSession session;

  /// The picker's own, to open it from a keybinding.
  final GlobalKey<ComposerPickerState>? pickerKey;

  /// See [ComposerPicker.tooltip], [ComposerPicker.tapRegionGroupId] and
  /// [ComposerPicker.focusNode].
  final String? tooltip;
  final Object? tapRegionGroupId;
  final FocusNode? focusNode;

  @override
  State<SessionModelPicker> createState() => _SessionModelPickerState();
}

class _SessionModelPickerState extends State<SessionModelPicker> {
  bool _menuOpen = false;
  String? _viewedRailId;
  String _searchQuery = '';
  List<String>? _optimisticRailOrder;
  List<String>? _savedOrderAtReorder;

  // Memoized partition of model options and rail items so streaming rebuilds
  // do not re-scan the catalog or rebuild icon closures.
  List<KernelOption>? _cachedOptions;
  List<String>? _cachedRailOrder;
  Object? _cachedKernel;
  _PickerPartition? _cachedPartition;

  _PickerPartition _partition(
    List<KernelOption> options,
    List<String> railOrder,
  ) {
    final kernel = _session.kernel;
    final cached = _cachedPartition;
    if (cached != null &&
        identical(options, _cachedOptions) &&
        identical(kernel, _cachedKernel) &&
        listEquals(_cachedRailOrder, railOrder)) {
      return cached;
    }
    final byCategory = <String, List<KernelOption>>{};
    final groups = <String, KernelOptionGroup?>{};
    for (final option in options) {
      final id = option.group?.id ?? builtinProviderId;
      (byCategory[id] ??= []).add(option);
      groups.putIfAbsent(id, () => option.group);
    }
    var railItems = <ComposerPickerRailItem>[
      for (final id in byCategory.keys)
        ComposerPickerRailItem(
          id: id,
          label: id == builtinProviderId
              ? kernel.label
              : groups[id]?.label ?? id,
          icon: id == builtinProviderId ? kernel.icon : Icons.hub_outlined,
          iconBuilder: id == builtinProviderId
              ? (kernel.id == 'claude-code'
                    ? (size, _) => ClaudeColorLogo(size: size)
                    : null)
              : groups[id]?.iconBuilder,
        ),
    ];
    if (railOrder.isNotEmpty && railItems.length >= 2) {
      final byId = {for (final item in railItems) item.id: item};
      final seen = <String>{};
      railItems = [
        for (final id in railOrder)
          if (byId[id] case final item? when seen.add(id)) item,
        for (final item in railItems)
          if (seen.add(item.id)) item,
      ];
    }
    final partition = _PickerPartition(
      byCategory: byCategory,
      railItems: railItems,
      railIds: {for (final item in railItems) item.id},
    );
    _cachedOptions = options;
    _cachedRailOrder = railOrder;
    _cachedKernel = kernel;
    return _cachedPartition = partition;
  }

  ChatSession get _session => widget.session;

  @override
  void didUpdateWidget(covariant SessionModelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      _menuOpen = false;
      _viewedRailId = null;
      _searchQuery = '';
      _optimisticRailOrder = null;
      _savedOrderAtReorder = null;
    }
  }

  /// The model's non-default settings joined by ` · ` (empty when none).
  List<String> _settingLabels(String modelId) => [
    for (final setting in _session.modelSettings(modelId))
      if (setting.selected case final selected?
          when setting.kind != KernelChoiceKind.context ||
              selected != setting.options.first)
        selected.label,
  ];

  /// The model with its settings, e.g. "Opus · 1M · High": the context
  /// only when it is not the standard one; its upstream before it only
  /// when another upstream has a model of its name. The one answering in
  /// its place ([fallback]) in its stead.
  String _label(
    KernelOption model,
    List<KernelOption> options, {
    String? fallback,
  }) => [
    if (fallback == null)
      if (model.group case final group?
          when options.any(
            (other) =>
                other.label == model.label && other.group?.id != group.id,
          ))
        group.label,
    fallback ?? model.label,
    ..._settingLabels(model.id),
  ].join(' · ');

  /// Beside a model of the account's plan, last: whether an agent stopped
  /// at its usage limit goes on by itself once it resets. Not where it
  /// cannot be set.
  ModelSettingChoice? _resumeAfterLimit(BuildContext context, String model) {
    final write = ResumeAfterResetSetting.write;
    if (write == null || !_session.continuesAfterLimit(model)) return null;
    final on = KernelOption(
      'on',
      context.l10n.resumeAfterLimitToggle,
      Icons.schedule_send_rounded,
      '',
    );
    final enabled = ResumeAfterResetSetting.current();
    return ModelSettingChoice(
      kind: null,
      options: [on],
      selected: enabled ? on : null,
      toggle: true,
      onSelected: (_) => write(!enabled),
    );
  }

  /// Beside a model of ChatGPT accounts, last: whether an account out of
  /// quota uses up a reset credit of its own by itself.
  ModelSettingChoice? _autoResetCredits(BuildContext context, String model) {
    final providers = ModelProviders.current;
    final provider = providers.provider(parseModelRef(model)?.provider);
    // Reset credits are ChatGPT's.
    if (provider == null || provider.protocol != ProviderProtocol.codex) {
      return null;
    }
    final on = KernelOption(
      'on',
      context.l10n.autoResetCreditsToggle,
      Icons.restart_alt_rounded,
      '',
    );
    final enabled = provider.autoResetCredits;
    return ModelSettingChoice(
      kind: null,
      options: [on],
      selected: enabled ? on : null,
      toggle: true,
      onSelected: (_) => unawaited(() async {
        final now = providers.provider(provider.id) ?? provider;
        await providers.save(now.copyWith(autoResetCredits: !enabled));
        // Turned on: one out of quota already uses its credit now.
        if (!enabled) {
          await codexService.refreshUsage(
            providers.provider(provider.id) ?? now,
          );
        }
      }()),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Its switches turned, as settings.json says; plus the rail order.
    listenable: Listenable.merge([
      ?ResumeAfterResetSetting.changes,
      ?ModelPickerRailOrderSetting.changes,
      ModelProviders.current,
    ]),
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    final model = _session.models;
    final l10n = context.l10n;
    if (model == null) {
      if (!_session.health.noModel) return const SizedBox.shrink();
      return _SetUpPill(
        label: l10n.modelSetUp,
        onTap: () => unawaited(showModelWelcome(context)),
      );
    }
    final savedRailOrder = ModelPickerRailOrderSetting.current();
    if (_optimisticRailOrder != null &&
        (listEquals(savedRailOrder, _optimisticRailOrder) ||
            (_savedOrderAtReorder != null &&
                !listEquals(savedRailOrder, _savedOrderAtReorder)))) {
      _optimisticRailOrder = null;
      _savedOrderAtReorder = null;
    }
    final railOrder = _optimisticRailOrder ?? savedRailOrder;
    final partition = _partition(model.options, railOrder);
    final railItems = partition.railItems;
    final hasRail = railItems.length >= 2;
    final railIds = partition.railIds;
    if (!hasRail) _searchQuery = '';

    final selectedCategory = model.selected.group?.id ?? builtinProviderId;
    final activeRailId = railIds.contains(selectedCategory)
        ? selectedCategory
        : (railItems.firstOrNull?.id ?? builtinProviderId);
    final viewedRailId = _menuOpen && railIds.contains(_viewedRailId)
        ? _viewedRailId!
        : activeRailId;

    // Another answering in the picked one's place: its name, cautioned,
    // the picked one a click away.
    final fallback = _session.fallbackModel;
    final picked = model.selected.label;
    final pillLabel = _label(model.selected, model.options, fallback: fallback);

    final footers = <ComposerPickerFooter>[
      if (fallback != null)
        (
          label: l10n.modelsFallbackSwitchBack(picked),
          icon: Icons.undo_rounded,
          onTap: _session.endModelFallback,
        ),
      if (SettingsOpener.maybeOf(context) case final open?)
        (
          label: ChannelSetup.channelBuild
              ? l10n.channelAccountTitle
              : l10n.modelsManage,
          icon: Icons.tune_rounded,
          onTap: () => open(SettingsSection.models),
        ),
    ];

    final searchingAll = hasRail && _searchQuery.trim().isNotEmpty;
    final List<KernelOption> paneOptions;
    final bool alwaysShowGroups;
    if (searchingAll) {
      paneOptions = [
        for (final item in railItems) ...?partition.byCategory[item.id],
      ];
      alwaysShowGroups = paneOptions.any((option) => option.group != null);
    } else if (hasRail) {
      paneOptions = partition.byCategory[viewedRailId] ?? const [];
      alwaysShowGroups = paneOptions.any(
        (option) => option.group != null && option.group!.id != viewedRailId,
      );
    } else {
      paneOptions = model.options;
      alwaysShowGroups = paneOptions.any(
        (option) =>
            option.group != null && option.group!.id != builtinProviderId,
      );
    }

    return ComposerPicker(
      key: widget.pickerKey,
      resetScope: widget.session,
      options: paneOptions,
      selected: model.selected,
      label: pillLabel,
      foreground: fallback == null ? null : AppColors.caution,
      // Each its name alone, one line; its maker's logo and its upstream's
      // heading tell the rest.
      describes: false,
      settingsOf: (option) => [
        ..._session.modelSettings(option.id),
        ?_resumeAfterLimit(context, option.id),
        ?_autoResetCredits(context, option.id),
      ],
      tooltip: fallback == null
          ? widget.tooltip
          : l10n.modelsFallbackHint(picked, fallback),
      menuWidth: 340,
      railWidth: 180,
      searchPlaceholder: l10n.modelsSearch,
      onQueryChanged: hasRail
          ? (query) {
              if (_searchQuery == query) return;
              setState(() => _searchQuery = query);
            }
          : null,
      alwaysShowGroups: alwaysShowGroups,
      footers: footers,
      railItems: hasRail ? railItems : const [],
      activeRailId: hasRail && railIds.contains(activeRailId)
          ? activeRailId
          : null,
      viewedRailId: hasRail ? viewedRailId : null,
      onRailViewed: hasRail
          ? (id) {
              if (_viewedRailId == id && _searchQuery.isEmpty) return;
              setState(() {
                _viewedRailId = id;
                _searchQuery = '';
              });
            }
          : null,
      onRailReordered: hasRail
          ? (visibleIds) {
              final saved = ModelPickerRailOrderSetting.current();
              final merged = ModelPickerRailOrderSetting.merge(
                _optimisticRailOrder ?? saved,
                visibleIds,
              );
              setState(() {
                _optimisticRailOrder = merged;
                _savedOrderAtReorder = saved;
              });
              ModelPickerRailOrderSetting.write?.call(merged);
            }
          : null,
      onMenuOpenChanged: (open) {
        if (hasRail) {
          setState(() {
            _menuOpen = open;
            _viewedRailId = open ? activeRailId : null;
            _searchQuery = '';
          });
        } else {
          _menuOpen = open;
          if (!open) _viewedRailId = null;
          _searchQuery = '';
        }
      },
      tapRegionGroupId: widget.tapRegionGroupId,
      focusNode: widget.focusNode,
      onSelected: model.onSelected,
    );
  }
}

/// In the model's place while there is none: as its pill, in the accent,
/// a click away from setting one up.
class _SetUpPill extends StatelessWidget {
  const _SetUpPill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent;
    return HoverBuilder(
      cursor: SystemMouseCursors.click,
      builder: (context, hovered) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: hovered ? .2 : .12),
            border: Border.all(color: accent.withValues(alpha: .4)),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Codicons.sparkle, size: 13, color: accent),
              const SizedBox(width: 4),
              Text(label, style: TextStyle(color: accent, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerPartition {
  const _PickerPartition({
    required this.byCategory,
    required this.railItems,
    required this.railIds,
  });

  final Map<String, List<KernelOption>> byCategory;
  final List<ComposerPickerRailItem> railItems;
  final Set<String> railIds;
}
