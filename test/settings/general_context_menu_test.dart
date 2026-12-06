import 'package:baocode/ide/file_encoding.dart';
import 'package:baocode/ide/terminal/terminal_clipboard.dart';
import 'package:baocode/platform/context_menu.dart';
import 'package:baocode/settings/pages/general_page.dart';
import 'package:baocode/settings/pages/settings_widgets.dart' show SettingsRow;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../encoding_shots.dart';

/// Settings → General's context menu row: what it shows of the menu, and
/// what its buttons ask.
class _Menu implements ContextMenuInstaller {
  _Menu({this.status_ = ContextMenuStatus.off, this.failure});

  ContextMenuStatus status_;
  final String? failure;
  final List<Object> calls = [];

  @override
  Future<ContextMenuStatus> status() async => status_;

  @override
  Future<void> install(ContextMenuLabels labels) async {
    calls.add(labels);
    if (failure case final failure?) throw ContextMenuException(failure);
    status_ = ContextMenuStatus.on;
  }

  @override
  Future<void> uninstall() async {
    calls.add('uninstall');
    status_ = ContextMenuStatus.off;
  }

  @override
  Future<void> Function()? get openSystemSettings =>
      () async => calls.add('settings');
}

Future<_Menu> _pump(WidgetTester tester, _Menu menu) async {
  tester.view.physicalSize = const Size(1000, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ContextMenu.debugInstaller = menu;
  await tester.pumpWidget(
    const MaterialApp(home: Scaffold(body: GeneralSettingsPage())),
  );
  await tester.pumpAndSettle();
  return menu;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
}

Finder _contextMenuState(String label, String state) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(SettingsRow)),
  matching: find.text(state),
);

Future<void> _scrollToContextMenu(WidgetTester tester, String label) async {
  await tester.scrollUntilVisible(
    find.text(label),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  testWidgets('default file encoding and auto-guess are configurable', (
    tester,
  ) async {
    await loadEncodingShotFonts(tester);
    final encoding = FileEncodingSettings.defaultEncoding;
    final autoGuess = FileEncodingSettings.autoGuess;
    final previous = (encoding.value, autoGuess.value);
    addTearDown(() {
      encoding.value = previous.$1;
      autoGuess.value = previous.$2;
    });
    encoding.value = 'utf8';
    autoGuess.value = true;
    await _pump(tester, _Menu());
    final title = find.text('Default File Encoding');
    final guess = find.text('Auto Guess Encoding');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    expect(guess, findsOneWidget);
    final a = tester.getRect(title);
    final b = tester.getRect(guess);
    await encodingShot(
      tester,
      'encoding-settings',
      region: Rect.fromLTRB(0, a.top - 35, 1000, b.bottom + 46),
    );
    await _tap(tester, 'UTF-8');
    await tester.pumpAndSettle();
    expect(find.text('UTF-8 with BOM'), findsOneWidget);
    await _tap(tester, 'UTF-8 with BOM');
    await tester.pumpAndSettle();
    expect(encoding.value, 'utf8bom');
    await _tap(tester, 'Auto Guess Encoding');
    await tester.pumpAndSettle();
    expect(autoGuess.value, isFalse);
  });

  testWidgets('terminal copy on selection can be changed in General', (
    tester,
  ) async {
    await loadEncodingShotFonts(tester);
    final setting = TerminalCopyOnSelection.on;
    final previous = setting.value;
    addTearDown(() => setting.value = previous);
    setting.value = false;
    await _pump(tester, _Menu());
    const label = 'Terminal: Copy on Selection';
    final title = find.text(label);
    await _tap(tester, label);
    await tester.pumpAndSettle();
    expect(setting.value, isTrue);
    final titleRect = tester.getRect(title);
    await encodingShot(
      tester,
      '3d-terminal-copy-setting',
      region: Rect.fromLTRB(0, titleRect.top - 32, 1000, titleRect.bottom + 52),
    );
    await _tap(tester, label);
    await tester.pumpAndSettle();
    expect(setting.value, isFalse);
  }, variant: windows);

  testWidgets('macOS: Finder\'s, turned on with its items named, off, and '
      'System Settings\' extensions a button away', (tester) async {
    final menu = await _pump(tester, _Menu());
    const label = 'Finder Context Menu';
    await _scrollToContextMenu(tester, label);
    expect(find.text(label), findsOneWidget);
    expect(_contextMenuState(label, 'Off'), findsOneWidget);

    await _tap(tester, 'Turn On');
    await tester.pumpAndSettle();
    expect(menu.calls, [(agent: 'Open with Nexus', ide: 'Open with Fast Ide')]);
    expect(_contextMenuState(label, 'On'), findsOneWidget);

    await _tap(tester, 'Turn Off');
    await tester.pumpAndSettle();
    expect(menu.calls.last, 'uninstall');
    expect(_contextMenuState(label, 'Off'), findsOneWidget);

    await _tap(tester, 'System Settings…');
    await tester.pump();
    expect(menu.calls.last, 'settings');
  }, variant: mac);

  testWidgets('Windows: Explorer\'s; what failed is told under it', (
    tester,
  ) async {
    await _pump(tester, _Menu(failure: 'Access is denied.'));
    const label = 'File Explorer Context Menu';
    await _scrollToContextMenu(tester, label);
    expect(find.text(label), findsOneWidget);
    await _tap(tester, 'Turn On');
    await tester.pumpAndSettle();
    expect(
      find.text('Could not change the context menu: Access is denied.'),
      findsOneWidget,
    );
    expect(_contextMenuState(label, 'Off'), findsOneWidget);
  }, variant: windows);

  testWidgets('a build without the Finder extension says so, its buttons '
      'off', (tester) async {
    await _pump(tester, _Menu(status_: ContextMenuStatus.unsupported));
    const label = 'Finder Context Menu';
    await _scrollToContextMenu(tester, label);
    expect(
      find.text('This build of the app has no Finder extension.'),
      findsOneWidget,
    );
    await _tap(tester, 'Turn On');
    await tester.pumpAndSettle();
    expect(_contextMenuState(label, 'On'), findsNothing);
  }, variant: mac);
}
