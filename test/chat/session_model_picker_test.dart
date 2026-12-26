import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/composer/session_model_picker.dart';
import 'package:baocode/chat/floating/floating_registry.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/l10n/app_localizations.dart';
import 'package:baocode/models/model_provider.dart' show builtinProviderId;
import 'package:baocode/settings/settings_dialog.dart'
    show SettingsOpener, SettingsSection;
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _builtinGroup = KernelOptionGroup(builtinProviderId, 'Claude Code');
const _agyGroup = KernelOptionGroup('agy-main', 'Antigravity');
const _gwGroup = KernelOptionGroup('gw', 'Gateway');

KernelOption _builtin(String id, String label) => KernelOption(
  id,
  label,
  Icons.auto_awesome_rounded,
  '',
  group: _builtinGroup,
);

KernelOption _providerOpt(KernelOptionGroup group, String id, String label) =>
    KernelOption(id, label, Icons.hub_outlined, '', group: group);

class _FakeModelSetting implements ModelSetting {
  _FakeModelSetting(this.optionsByModel, {this.selectedByModel = const {}});

  final Map<String, List<KernelOption>> optionsByModel;
  final Map<String, String> selectedByModel;

  @override
  List<KernelOption> optionsFor(String model) =>
      optionsByModel[model] ?? const [];

  @override
  String? get selected => null;

  @override
  String? selectedFor(String model) => selectedByModel[model];

  @override
  void select(String model, String id) {}

  @override
  bool get toggle => false;
}

class _FakeKernel
    with KernelEventSource
    implements AgentKernel, SelectsModel, SelectsEffort {
  _FakeKernel(
    this.descriptor,
    List<KernelOption> options, {
    String? selected,
    Map<String, List<KernelOption>> effortOptions = const {},
    Map<String, String> selectedEffort = const {},
  }) : _effort = _FakeModelSetting(
         effortOptions,
         selectedByModel: selectedEffort,
       ) {
    model = LocalChoice(
      options,
      selected: selected,
      onChanged: (id) {
        selectedHistory.add(id);
        emitInfoChanged();
      },
    );
  }

  final List<String> selectedHistory = [];
  final _FakeModelSetting _effort;

  @override
  final KernelDescriptor descriptor;

  @override
  late final LocalChoice model;

  @override
  ModelSetting get effort => _effort;

  @override
  KernelHealth get health => KernelHealth.ready;

  @override
  String? get sessionId => null;

  @override
  Future<void> get stopped => Future.value();

  void setOptions(List<KernelOption> next, {String? selected}) {
    model.options = next;
    if (selected != null) model.reported = selected;
    emitInfoChanged();
  }

  @override
  void send(KernelTurn turn) {}

  @override
  void answer(String requestId, InteractionAnswer answer) {}

  @override
  void cancel() {}

  @override
  void restart() {}

  @override
  void prepare() {}

  @override
  void release() {}

  @override
  void dispose() => closeEvents();
}

class _Harness {
  _Harness({
    required this.kernel,
    required this.session,
    required this.openedSettings,
  });

  final _FakeKernel kernel;
  final ChatSession session;
  final List<SettingsSection> openedSettings;
}

Future<_Harness> _pumpPicker(
  WidgetTester tester, {
  required List<KernelOption> options,
  String? selected,
  double pillLeft = 400,
  double pillBottom = 20,
  Size viewSize = const Size(1000, 700),
  Map<String, List<KernelOption>> effortOptions = const {},
  Map<String, String> selectedEffort = const {},
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = viewSize;
  addTearDown(tester.view.reset);

  late _FakeKernel kernel;
  late final KernelDescriptor descriptor;
  descriptor = KernelDescriptor(
    id: 'claude-code',
    label: 'Claude Code',
    icon: Icons.auto_awesome_rounded,
    description: '',
    create: (_) => kernel = _FakeKernel(
      descriptor,
      options,
      selected: selected,
      effortOptions: effortOptions,
      selectedEffort: selectedEffort,
    ),
  );
  final session = ChatSession(
    kernel: descriptor,
    kernels: [descriptor],
    kernelContext: const KernelContext(cwd: '/tmp/project'),
    historyCount: 0,
  );
  addTearDown(session.dispose);

  final focus = FocusNode();
  addTearDown(focus.dispose);
  final openedSettings = <SettingsSection>[];

  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SettingsOpener(
        open: openedSettings.add,
        child: Scaffold(
          body: Stack(
            children: [
              Positioned(
                left: pillLeft,
                bottom: pillBottom,
                child: Focus(
                  focusNode: focus,
                  onKeyEvent: (_, event) =>
                      FloatingRegistry.handleKey(event) ??
                      KeyEventResult.ignored,
                  child: ListenableBuilder(
                    listenable: session,
                    builder: (context, _) =>
                        SessionModelPicker(session: session, focusNode: focus),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return _Harness(
    kernel: kernel,
    session: session,
    openedSettings: openedSettings,
  );
}

Rect _menuCardRect(WidgetTester tester) {
  final overlay = find.byType(TapRegion);
  final containers = tester
      .widgetList<Container>(
        find.descendant(of: overlay, matching: find.byType(Container)),
      )
      .where((c) {
        final dec = c.decoration;
        return dec is BoxDecoration &&
            dec.borderRadius == BorderRadius.circular(8) &&
            dec.border != null;
      })
      .toList();
  expect(containers, isNotEmpty);
  return tester.getRect(find.byWidget(containers.first));
}

bool _inMenu(WidgetTester tester, String text) {
  final card = _menuCardRect(tester);
  return find.text(text).evaluate().any((element) {
    final box = element.renderObject as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return card.contains(rect.center);
  });
}

void main() {
  tearDown(() {
    ModelPickerRailOrderSetting.current = () => const [];
    ModelPickerRailOrderSetting.changes = null;
    ModelPickerRailOrderSetting.write = null;
  });

  testWidgets('a single category stays a single-pane list', (tester) async {
    final harness = await _pumpPicker(
      tester,
      options: [_builtin('opus', 'Opus'), _builtin('sonnet', 'Sonnet')],
    );
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    expect(find.text('Claude Code'), findsNothing);
    expect(find.text('Manage Models…'), findsOneWidget);
    expect(_menuCardRect(tester).width, 340);
    // Context and settings entries remain in the model menu's side pane.
    await tester.tap(find.text('Manage Models…'));
    await tester.pumpAndSettle();
    expect(harness.openedSettings, [SettingsSection.models]);
  });

  testWidgets('one provider group alone stays single-pane with its heading', (
    tester,
  ) async {
    await _pumpPicker(
      tester,
      options: [
        _providerOpt(_agyGroup, 'm1', 'Agy One'),
        _providerOpt(_agyGroup, 'm2', 'Agy Two'),
      ],
    );
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    // Its heading names it; there is no rail to switch categories.
    expect(_inMenu(tester, 'Antigravity'), isTrue);
    expect(_inMenu(tester, 'Agy One'), isTrue);
    expect(_inMenu(tester, 'Agy Two'), isTrue);
  });

  testWidgets(
    'clicking a category switches the pane without changing the picked model; '
    'the pill disambiguates same-name providers',
    (tester) async {
      final harness = await _pumpPicker(
        tester,
        options: [
          _builtin('pro', 'Pro'),
          _providerOpt(_gwGroup, 'g-pro', 'Pro'),
          _providerOpt(_agyGroup, 'agy-1', 'Agy One'),
        ],
        selected: 'pro',
      );
      // Same model name in two providers: the pill names its provider.
      expect(find.textContaining('Claude Code · Pro'), findsOneWidget);
      await tester.tap(find.byType(SessionModelPicker));
      await tester.pumpAndSettle();

      expect(find.text('Claude Code'), findsOneWidget);
      expect(find.text('Gateway'), findsOneWidget);
      expect(find.text('Antigravity'), findsOneWidget);
      expect(find.text('Pro'), findsOneWidget);
      expect(find.text('Agy One'), findsNothing);

      // Hovering a rail row does not switch; clicking does, immediately.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('Antigravity')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Agy One'), findsNothing);

      await tester.tap(find.text('Antigravity'));
      await tester.pump();
      expect(find.text('Agy One'), findsOneWidget);
      expect(find.text('Pro'), findsNothing);
      // No checkmark in a category holding none of the picked model.
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      // Switching category never picked a model.
      expect(harness.kernel.selectedHistory, isEmpty);
      expect(harness.session.models!.selected.id, 'pro');

      // Picking another category's model picks it, and the pill names its
      // provider only when another has the same name.
      await tester.tap(find.text('Agy One'));
      await tester.pumpAndSettle();
      expect(harness.kernel.selectedHistory, ['agy-1']);
      expect(harness.session.models!.selected.id, 'agy-1');
      expect(find.text('Agy One'), findsOneWidget);

      // Gateway's same-named model is disambiguated in the pill.
      harness.kernel.setOptions([
        _builtin('pro', 'Pro'),
        _providerOpt(_gwGroup, 'g-pro', 'Pro'),
        _providerOpt(_agyGroup, 'agy-1', 'Agy One'),
      ], selected: 'g-pro');
      await tester.pump();
      expect(find.textContaining('Gateway · Pro'), findsOneWidget);
    },
  );

  testWidgets('top search covers every category and opens the mixed list', (
    tester,
  ) async {
    final harness = await _pumpPicker(
      tester,
      options: [
        _builtin('opus', 'Opus'),
        _providerOpt(_agyGroup, 'agy-1', 'Agy One'),
        _providerOpt(_gwGroup, 'gpt-5', 'GPT Five'),
      ],
      selected: 'opus',
    );
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    expect(find.text('Agy One'), findsNothing);

    await tester.tap(find.byType(EditableText));
    await tester.enterText(find.byType(EditableText), 'One');
    await tester.pump();
    expect(_inMenu(tester, 'Agy One'), isTrue);
    expect(_inMenu(tester, 'Opus'), isFalse);
    expect(_inMenu(tester, 'GPT Five'), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(harness.kernel.selectedHistory, ['agy-1']);

    // Opening again starts fresh, viewing the active category.
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    expect(_inMenu(tester, 'Agy One'), isTrue);
    expect(_inMenu(tester, 'Opus'), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
  });

  testWidgets('keyboard picks a model inside the viewed category', (
    tester,
  ) async {
    final harness = await _pumpPicker(
      tester,
      options: [
        _builtin('opus', 'Opus'),
        _builtin('sonnet', 'Sonnet'),
        _providerOpt(_agyGroup, 'agy-1', 'Agy One'),
      ],
      selected: 'opus',
    );
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(harness.kernel.selectedHistory, ['sonnet']);
  });

  testWidgets(
    'the category rail keeps a fixed height and fixed row positions',
    (tester) async {
      await _pumpPicker(
        tester,
        options: [
          for (var i = 0; i < 20; i++) _builtin('b$i', 'Builtin $i'),
          for (var i = 0; i < 5; i++) _providerOpt(_agyGroup, 'a$i', 'Agy $i'),
          _providerOpt(_gwGroup, 'g1', 'GPT Five'),
        ],
        selected: 'g1',
      );
      await tester.tap(find.byType(SessionModelPicker));
      await tester.pumpAndSettle();
      final initial = _menuCardRect(tester);
      expect(initial.width, 180 + 1 + 340);
      final builtinPos = tester.getCenter(find.text('Claude Code'));
      final agyPos = tester.getCenter(find.text('Antigravity'));
      expect(_inMenu(tester, 'GPT Five'), isTrue);

      await tester.tap(find.text('Claude Code'));
      await tester.pump();
      expect(_inMenu(tester, 'Builtin 0'), isTrue);
      expect(_menuCardRect(tester).top, initial.top);
      expect(_menuCardRect(tester).height, initial.height);
      expect(tester.getCenter(find.text('Claude Code')), builtinPos);
      expect(tester.getCenter(find.text('Antigravity')), agyPos);

      // A category whose options vanish while viewed falls back cleanly.
      await tester.tap(find.text('Gateway'));
      await tester.pump();
      expect(_inMenu(tester, 'GPT Five'), isTrue);
    },
  );

  testWidgets('an empty viewed category follows the remaining catalog', (
    tester,
  ) async {
    final harness = await _pumpPicker(
      tester,
      options: [
        _builtin('opus', 'Opus'),
        _providerOpt(_agyGroup, 'agy-1', 'Agy One'),
      ],
      selected: 'agy-1',
    );
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    expect(_inMenu(tester, 'Agy One'), isTrue);
    // Provider models arrive asynchronously: its group leaves while viewing it.
    harness.kernel.setOptions([_builtin('opus', 'Opus')], selected: 'opus');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_inMenu(tester, 'Opus'), isTrue);
    expect(find.text('Antigravity'), findsNothing);
  });

  testWidgets('dragging rail rows reorders them and persists the order', (
    tester,
  ) async {
    final stored = ValueNotifier<List<String>>(const [
      'hidden-category',
      builtinProviderId,
      'agy-main',
      'gw',
    ]);
    ModelPickerRailOrderSetting.current = () => stored.value;
    ModelPickerRailOrderSetting.changes = stored;
    ModelPickerRailOrderSetting.write = (order) => stored.value = order;
    addTearDown(stored.dispose);
    await _pumpPicker(
      tester,
      options: [
        _builtin('opus', 'Opus'),
        _providerOpt(_agyGroup, 'agy-1', 'Agy One'),
        _providerOpt(_gwGroup, 'gpt-5', 'GPT Five'),
      ],
      selected: 'opus',
    );
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    List<String> railOrder() {
      final labels = ['Claude Code', 'Antigravity', 'Gateway'];
      labels.sort(
        (a, b) => tester
            .getTopLeft(find.text(a))
            .dy
            .compareTo(tester.getTopLeft(find.text(b)).dy),
      );
      return labels;
    }

    expect(railOrder(), ['Claude Code', 'Antigravity', 'Gateway']);

    // A tiny 2px wobble during a click still switches categories.
    final mouse = await tester.startGesture(
      tester.getCenter(find.text('Antigravity')),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(1, 2));
    await tester.pump();
    await mouse.up();
    await tester.pumpAndSettle();
    expect(_inMenu(tester, 'Agy One'), isTrue);
    expect(railOrder(), ['Claude Code', 'Antigravity', 'Gateway']);

    // Dragging Gateway above Claude Code moves it to the top, leaves the menu
    // open on the viewed category, and keeps the hidden category's slot.
    final gwStart = tester.getCenter(find.text('Gateway'));
    final agyCenter = tester.getCenter(find.text('Antigravity'));
    final topTarget = tester.getTopLeft(find.text('Claude Code'));
    final drag = await tester.startGesture(
      gwStart,
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(Offset(gwStart.dx, gwStart.dy - 10));
    await tester.pump();
    await drag.moveTo(Offset(gwStart.dx, agyCenter.dy));
    await tester.pump(const Duration(milliseconds: 250));
    await drag.moveTo(Offset(gwStart.dx, topTarget.dy - 10));
    await tester.pump(const Duration(milliseconds: 250));
    await drag.up();
    await tester.pumpAndSettle();

    expect(railOrder(), ['Gateway', 'Claude Code', 'Antigravity']);
    expect(stored.value, [
      'hidden-category',
      'gw',
      builtinProviderId,
      'agy-main',
    ]);
    expect(_inMenu(tester, 'Agy One'), isTrue);

    // Reopening keeps the persisted order; clicking a rail still works.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    expect(railOrder(), ['Gateway', 'Claude Code', 'Antigravity']);
    await tester.tap(find.text('Antigravity'));
    await tester.pump();
    expect(_inMenu(tester, 'Agy One'), isTrue);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('switching the session dismisses the open picker overlay', (
    tester,
  ) async {
    final descriptorA = KernelDescriptor(
      id: 'claude-code',
      label: 'Claude Code',
      icon: Icons.auto_awesome_rounded,
      description: '',
      create: (_) => _FakeKernel(
        KernelDescriptor(
          id: 'claude-code',
          label: 'Claude Code',
          icon: Icons.auto_awesome_rounded,
          description: '',
          create: (_) => throw UnimplementedError(),
        ),
        [_builtin('opus', 'Opus')],
        selected: 'opus',
      ),
    );
    late _FakeKernel kernelB;
    final descriptorB = KernelDescriptor(
      id: 'claude-code',
      label: 'Claude Code',
      icon: Icons.auto_awesome_rounded,
      description: '',
      create: (_) => kernelB = _FakeKernel(
        KernelDescriptor(
          id: 'claude-code',
          label: 'Claude Code',
          icon: Icons.auto_awesome_rounded,
          description: '',
          create: (_) => throw UnimplementedError(),
        ),
        [_builtin('sonnet', 'Sonnet')],
        selected: 'sonnet',
      ),
    );
    final sessionA = ChatSession(
      kernel: descriptorA,
      kernels: [descriptorA],
      historyCount: 0,
    );
    final sessionB = ChatSession(
      kernel: descriptorB,
      kernels: [descriptorB],
      historyCount: 0,
    );
    addTearDown(sessionA.dispose);
    addTearDown(sessionB.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget app(ChatSession session) => MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: Center(
          child: Focus(
            focusNode: focus,
            onKeyEvent: (_, event) =>
                FloatingRegistry.handleKey(event) ?? KeyEventResult.ignored,
            child: SessionModelPicker(
              key: const ValueKey('picker'),
              session: session,
              focusNode: focus,
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app(sessionA));
    await tester.pump();
    await tester.tap(find.byType(SessionModelPicker));
    await tester.pumpAndSettle();
    expect(_inMenu(tester, 'Opus'), isTrue);
    await tester.pumpWidget(app(sessionB));
    await tester.pump();
    expect(find.text('Opus'), findsNothing);
    // The menu is gone; only the closed pill names the new session's model.
    expect(find.text('Sonnet'), findsOneWidget);
    expect(find.text('Manage Models…'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Opus'), findsNothing);
    expect(kernelB.sessionId, isNull);
  });

  test('rail order setting parses and merges hidden categories in place', () {
    expect(ModelPickerRailOrderSetting.parse(null), isEmpty);
    expect(ModelPickerRailOrderSetting.parse(['gw', '', 'gw', 3, 'agy']), [
      'gw',
      'agy',
    ]);
    expect(
      ModelPickerRailOrderSetting.merge(
        ['gw', 'gone', 'agy'],
        ['agy', 'gw', 'new'],
      ),
      ['agy', 'gone', 'gw', 'new'],
    );
  });
}
