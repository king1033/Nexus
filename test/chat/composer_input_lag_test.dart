import 'dart:io';

import 'package:bao_markdown/bao_markdown.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/composer/composer.dart';
import 'package:baocode/chat/composer/composer_controller.dart';
import 'package:baocode/diagnostics/input_lag.dart';
import 'package:baocode/platform/event_log.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('composer_input_lag');
    EventLog.current = EventLog(folder.path);
  });
  tearDown(() {
    InputLag.debugReset();
    EventLog.current?.close();
    EventLog.current = null;
    folder.deleteSync(recursive: true);
  });

  List<String> lines() {
    final file = File(EventLog.current!.path);
    if (!file.existsSync()) return const [];
    return [
      for (final line in file.readAsLinesSync())
        if (line.contains(' [input] ')) line,
    ];
  }

  testWidgets('an edit slow to show is written, the draft kept its part; '
      'a quick one is not', (tester) async {
    final session = ChatSession(historyCount: 0);
    addTearDown(session.dispose);
    var elapsed = 0;
    InputLag.debugReset(elapsedMicroseconds: () => elapsed);
    var draftMicros = 99000;
    session.draft.onSaved = () => elapsed += draftMicros;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ChatComposer(session: session, draft: session.draft),
        ),
      ),
    );
    await tester.pump();
    final controller =
        tester.widget<MarkdownEditor>(find.byType(MarkdownEditor)).controller
            as ComposerController;

    controller.replace(0, 0, 'a');
    await tester.pump();
    expect(lines(), isEmpty);

    draftMicros = 100000;
    controller.replace(1, 1, 'b');
    await tester.pump();
    expect(
      lines().single,
      contains(
        '[input] chat input: a change shown after 100 ms; '
        'before the frame 100 ms (draft 100, edit 100), '
        'the frame 0 ms; text 2 chars, 1 lines; ',
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  });
}
