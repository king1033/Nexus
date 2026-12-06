import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/link/link_host.dart';
import 'package:baocode/main.dart';
import 'package:baocode/settings/app_locale.dart';
import 'package:baocode/settings/app_settings.dart';
import 'package:baocode/workspace/quit_confirmation.dart';
import 'package:baocode/workspace/workspace.dart';

/// The app with an agent at work (with nothing at work, a quit is not
/// asked about: see `AppWindows.confirmQuit`).
Future<Workspace> _pumpApp(
  WidgetTester tester, {
  AppSettings Function(Workspace)? settings,
}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final workspace = Workspace.mock();
  await tester.pumpWidget(
    BaoCodeApp(workspace: workspace, settings: settings?.call(workspace)),
  );
  await tester.pump();
  workspace.selected.session.send(const ComposerMessage(text: 'Go on'));
  await tester.pump();
  return workspace;
}

/// The agent stopped, and its timers run out.
Future<void> _stop(WidgetTester tester, Workspace workspace) async {
  workspace.selected.session.stop();
  await tester.pump(const Duration(seconds: 1));
}

class _ExitLink extends LinkHost {
  _ExitLink(Workspace workspace) : super(workspace: workspace);

  final released = Completer<void>();
  int calls = 0;

  @override
  Future<void> prepareForExit() {
    calls++;
    return released.future;
  }
}

void main() {
  testWidgets('cancel leaves the link alone; confirmed exit awaits cleanup', (
    tester,
  ) async {
    late _ExitLink link;
    final workspace = await _pumpApp(
      tester,
      settings: (workspace) {
        link = _ExitLink(workspace);
        addTearDown(link.dispose);
        return AppSettings(locale: AppLocale(), link: link);
      },
    );
    final cancelled = tester.binding.handleRequestAppExit();
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(await cancelled, AppExitResponse.cancel);
    expect(link.calls, 0);

    var finished = false;
    final confirmed = tester.binding.handleRequestAppExit().then((response) {
      finished = true;
      return response;
    });
    await tester.pump();
    await tester.tap(find.text('Quit'));
    await tester.pump();
    expect(link.calls, 1);
    expect(finished, isFalse);
    link.released.complete();
    expect(await confirmed, AppExitResponse.exit);
    await _stop(tester, workspace);
  });

  testWidgets('a quit asks first; Cancel keeps the app', (tester) async {
    final workspace = await _pumpApp(tester);
    final response = tester.binding.handleRequestAppExit();
    await tester.pump();
    expect(find.text('Quit Nexus?'), findsOneWidget);
    expect(
      find.text('Running agents and terminals will be stopped.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(await response, AppExitResponse.cancel);
    expect(find.text('Quit Nexus?'), findsNothing);
    await _stop(tester, workspace);
  });

  testWidgets('Quit quits', (tester) async {
    final workspace = await _pumpApp(tester);
    final response = tester.binding.handleRequestAppExit();
    await tester.pump();
    await tester.tap(find.text('Quit'));
    await tester.pump();
    expect(await response, AppExitResponse.exit);
    await _stop(tester, workspace);
  });

  testWidgets('a second request while asking does not quit', (tester) async {
    final workspace = await _pumpApp(tester);
    final first = tester.binding.handleRequestAppExit();
    await tester.pump();
    expect(await tester.binding.handleRequestAppExit(), AppExitResponse.cancel);
    expect(find.text('Quit Nexus?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(await first, AppExitResponse.cancel);
    await _stop(tester, workspace);
  });

  testWidgets('Quit chosen again while asking (the tray) quits', (
    tester,
  ) async {
    final workspace = await _pumpApp(tester);
    final first = tester.binding.handleRequestAppExit();
    await tester.pump();
    expect(QuitConfirmation.asking, isTrue);

    QuitConfirmation.quitAnyway();
    expect(await first, AppExitResponse.exit);
    expect(QuitConfirmation.asking, isFalse);
    // The question left up answers nothing now.
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await _stop(tester, workspace);
  });

  testWidgets('a quit already chosen (Quit Now) is not asked about', (
    tester,
  ) async {
    final workspace = await _pumpApp(tester);
    QuitConfirmation.skipNext();
    expect(await tester.binding.handleRequestAppExit(), AppExitResponse.exit);
    expect(find.text('Quit Nexus?'), findsNothing);
    await _stop(tester, workspace);
  });
}
