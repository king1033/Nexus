import 'dart:io';

import 'package:baocode/chat/auto_keep_changes_setting.dart';
import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/kernel_event.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/platform/data_dir.dart';
import 'package:baocode/settings/pages/general_page.dart';
import 'package:baocode/settings/pages/settings_widgets.dart';
import 'package:baocode/settings/user_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _FakeKernel with KernelEventSource implements AgentKernel {
  @override
  KernelDescriptor get descriptor => KernelDescriptor(
    id: 'fake-auto-keep',
    label: 'Fake',
    icon: Icons.bolt,
    description: 'Fake kernel',
    create: (_) => this,
  );

  @override
  KernelHealth get health => KernelHealth.idle;

  @override
  String? get sessionId => null;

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
  Future<void> get stopped => Future.value();

  @override
  void dispose() => closeEvents();
}

void main() {
  late bool Function() savedCurrent;
  late Listenable? savedChanges;

  setUp(() {
    savedCurrent = AutoKeepChangesSetting.current;
    savedChanges = AutoKeepChangesSetting.changes;
  });

  tearDown(() {
    AutoKeepChangesSetting.current = savedCurrent;
    AutoKeepChangesSetting.changes = savedChanges;
  });

  test('ChatSession clears pending changes when auto-keep turns on and keeps '
      'subsequent edits accepted after turning it off', () async {
    final notifier = ValueNotifier<bool>(false);
    addTearDown(notifier.dispose);
    AutoKeepChangesSetting.current = () => notifier.value;
    AutoKeepChangesSetting.changes = notifier;

    final root = p.absolute('auto-keep-project');
    final kernel = _FakeKernel();
    final session = ChatSession(
      kernel: kernel.descriptor,
      kernelContext: KernelContext(cwd: root),
      historyCount: 0,
      openReview: (_, {session}) async => null,
    );
    addTearDown(session.dispose);

    kernel.emit(
      FileEdited(
        kernel.nextSeq,
        const FileChange(path: 'a.dart', added: 2, removed: 0),
      ),
    );
    expect(session.fileChanges.map((c) => c.path), [p.join(root, 'a.dart')]);

    // Turning on clears existing pending changes.
    notifier.value = true;
    expect(session.fileChanges, isEmpty);

    // Edits while auto-keep is on stay accepted even after turning it off.
    kernel.emit(
      FileEdited(
        kernel.nextSeq,
        const FileChange(path: 'b.dart', added: 3, removed: 1),
      ),
    );
    expect(session.fileChanges, isEmpty);

    notifier.value = false;
    expect(session.fileChanges, isEmpty);

    // New edits after turning off are held for review again.
    kernel.emit(
      FileEdited(
        kernel.nextSeq,
        const FileChange(path: 'c.dart', added: 1, removed: 0),
      ),
    );
    expect(session.fileChanges.map((c) => c.path), [p.join(root, 'c.dart')]);
  });

  testWidgets('GeneralSettingsPage toggles chat.autoKeepChanges', (
    tester,
  ) async {
    final temp = await tester.runAsync(
      () => Directory.systemTemp.createTemp('baocode_auto_keep_'),
    );
    addTearDown(() => temp!.delete(recursive: true));
    final files = SettingsFiles(DataDirectory(temp!.path));
    await tester.runAsync(files.load);
    addTearDown(files.dispose);

    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GeneralSettingsPage(settings: files.settings)),
      ),
    );
    await tester.pumpAndSettle();

    final row = find.widgetWithText(
      SettingsSwitchRow,
      'Always Accept File Changes',
    );
    expect(row, findsOneWidget);
    expect(files.settings[AutoKeepChangesSetting.settingKey], isNull);

    final toggle = find.descendant(
      of: row,
      matching: find.byType(SettingsSwitch),
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    for (
      var i = 0;
      i < 50 && files.settings[AutoKeepChangesSetting.settingKey] != true;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(files.settings[AutoKeepChangesSetting.settingKey], isTrue);
    await tester.pumpAndSettle();

    await tester.tap(toggle);
    for (
      var i = 0;
      i < 50 && files.settings[AutoKeepChangesSetting.settingKey] != null;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(files.settings[AutoKeepChangesSetting.settingKey], isNull);
  });
}
