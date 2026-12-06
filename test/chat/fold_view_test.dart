import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baocode/chat/chat_feed.dart';
import 'package:baocode/chat/chat_find.dart';
import 'package:baocode/chat/chat_history_view.dart';
import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/composer/composer_draft.dart';
import 'package:baocode/chat/widgets/fold_line.dart';
import 'package:baocode/chat/widgets/copy_button.dart';
import 'package:baocode/chat/widgets/live_selectable_text.dart';
import 'package:baocode/chat/widgets/turn_footer.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:baocode/ide/ide_hover.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import '../encoding_shots.dart';

/// A conversation held in a list, changed by hand.
class _Feed extends ChangeNotifier implements ChatFeed {
  _Feed(this.items, {this.streaming = false});

  List<ChatItem> items;
  bool streaming;

  void update(List<ChatItem> next, {required bool streaming}) {
    items = next;
    this.streaming = streaming;
    notifyListeners();
  }

  @override
  int get itemCount => items.length;

  @override
  ChatItem itemAt(int index) => items[index];

  @override
  bool get isStreaming => streaming;

  @override
  bool get isUnprompted => false;

  @override
  bool get canEditMessages => false;

  @override
  ({int index, ComposerDraft draft})? get editing => null;

  @override
  set editing(({int index, ComposerDraft draft})? value) {}

  @override
  void editMessage(int index, ComposerMessage message, {UserPlace? from}) {}

  @override
  VoidCallback? moveToBackgroundAt(int index) => null;

  @override
  VoidCallback? stopAt(int index) => null;
}

const _edit = CodeDiffItem(
  fileName: 'main.dart',
  directory: 'lib',
  lines: [
    DiffLine(DiffLineType.removed, 3, 'old'),
    DiffLine(DiffLineType.added, 3, 'new'),
  ],
);

/// A turn: a thought, a read and a search (a run), words, an edit, one more
/// read, and its answer.
List<ChatItem> _turn({Duration? worked, String words = 'Found it.'}) => [
  UserMessageItem(text: 'Fix the bug', worked: worked),
  const ThinkingItem(text: 'Where is it?', tokens: 4, seconds: 3),
  const ToolCallItem(kind: ToolKind.read, target: 'a.dart'),
  const TerminalItem(command: 'grep -rn foo lib', output: 'lib/a.dart:1'),
  AssistantTextItem(words),
  _edit,
  const ToolCallItem(kind: ToolKind.read, target: 'b.dart'),
  const AssistantTextItem('Done, fixed.'),
];

Future<void> _pump(WidgetTester tester, ChatFeed feed) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: ChatHistoryView(feed: feed)),
    ),
  );
  await tester.pump();
}

/// Taps [line] and lets what it opens or closes grow or shrink.
Future<void> _toggle(WidgetTester tester, Finder line) async {
  await tester.tap(line);
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _text(String text) => find.textContaining(text, findRichText: true);

void main() {
  testWidgets('folding a turn above the cached rows leaves no blank tail', (
    tester,
  ) async {
    await loadEncodingShotFonts(tester);
    final body = List.filled(
      6,
      'An earlier result with several paragraphs.',
    ).join('\n\n');
    final work = [
      for (var i = 0; i < 10; i++)
        ToolCallItem(
          kind: ToolKind.message,
          target: '@worker-$i',
          detail: 'step $i',
        ),
    ];
    final answer = AssistantTextItem('First answer\n\n$body\n\n$body');
    final feed = _Feed([
      UserMessageItem(text: 'First turn'),
      ...work,
      answer,
      const LiveStatusItem('Planning', visible: false),
    ], streaming: true);
    await _pump(tester, feed);
    final scroll = tester
        .widget<SuperListView>(find.byType(SuperListView))
        .controller!;
    scroll.jumpTo(0);
    await tester.pump();

    // Keep the first turn expanded while reading elsewhere. Walk the next
    // tall turn so its row extents are known and the first turn is evicted.
    final done = <ChatItem>[
      UserMessageItem(text: 'First turn', worked: const Duration(minutes: 1)),
      ...work,
      answer,
    ];
    final second = <ChatItem>[
      UserMessageItem(text: 'Second turn', worked: const Duration(seconds: 30)),
      for (var i = 0; i < 12; i++)
        UserMessageItem(text: 'Worker $i:\n\n$body', fromAgent: '@worker-$i'),
      for (var i = 0; i < 15; i++)
        ToolCallItem(
          kind: ToolKind.message,
          target: '@worker',
          detail: 'step $i',
        ),
    ];
    feed.update(done, streaming: false);
    await tester.pump();
    feed.update([...done, ...second], streaming: false);
    await tester.pump();
    for (double y = 400; y < scroll.position.maxScrollExtent - 100; y += 400) {
      scroll.jumpTo(y);
      await tester.pump();
    }
    scroll.jumpTo(scroll.position.maxScrollExtent - 100);
    await tester.pump();

    // Starting a new turn folds the first turn above the laid-out rows.
    feed.update([
      ...done,
      ...second,
      UserMessageItem(text: 'Third turn'),
      const AssistantTextItem('Started the Windows build'),
      const ToolCallItem(
        kind: ToolKind.message,
        target: '@worker',
        detail: 'build',
      ),
      LiveStatusItem('Working', startedAt: DateTime.now()),
    ], streaming: true);
    await tester.pump();
    await tester.pump();
    final render = tester.renderObject<RenderSliverMultiBoxAdaptor>(
      find.byType(SuperSliverList),
    );
    final last = render.lastChild!;
    final layout = last.parentData! as SliverMultiBoxAdaptorParentData;
    final end = layout.layoutOffset! + last.size.height;
    expect(render.geometry!.scrollExtent, closeTo(end, 1));
    expect(_text('Started the Windows build'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await encodingShot(tester, '4b-fold-tail-settled');
  });

  testWidgets('an assistant-only reply offers its own copy and fork', (
    tester,
  ) async {
    final feed = _Feed([const AssistantTextItem('Follow-up answer')]);
    int? forked;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ChatHistoryView(
            feed: feed,
            forkAfter: (index) =>
                () => forked = index,
          ),
        ),
      ),
    );
    await tester.pump();
    final footer = tester.widget<TurnFooter>(find.byType(TurnFooter));
    expect(footer.answer, 'Follow-up answer');
    footer.onFork!();
    expect(forked, 0);
  });

  testWidgets('a prompt and each completed follow-up keep separate footers', (
    tester,
  ) async {
    const done = <ChatItem>[
      UserMessageItem(text: 'Run the task', worked: Duration(seconds: 2)),
      AssistantTextItem('Started.', finalReply: true),
      AssistantTextItem('The task finished.'),
      AssistantTextItem(
        'All checks passed.\n[next-button:Show the checks]',
        finalReply: true,
        unprompted: true,
        worked: Duration(seconds: 8),
        usage: TurnUsage(outputTokens: 41),
      ),
    ];
    final feed = _Feed(done);
    final forked = <int>[];
    final shot = GlobalKey();
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = call.arguments['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        builder: (context, child) => RepaintBoundary(key: shot, child: child),
        home: Scaffold(
          body: ChatHistoryView(
            feed: feed,
            forkAfter: (index) =>
                () => forked.add(index),
          ),
        ),
      ),
    );
    await tester.pump();
    const answers = ['Started.', 'The task finished.\n\nAll checks passed.'];
    List<TurnFooter> footers() =>
        tester.widgetList<TurnFooter>(find.byType(TurnFooter)).toList();
    expect(footers().map((footer) => footer.answer), answers);
    expect(footers().map((footer) => footer.worked), [
      const Duration(seconds: 2),
      const Duration(seconds: 8),
    ]);
    expect(footers().last.usage?.outputTokens, 41);
    if (Platform.environment['SHOTS'] case final out?) {
      await tester.runAsync(() async {
        final boundary =
            shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final layer = boundary.debugLayer! as OffsetLayer;
        final image = await layer.toImage(Offset.zero & boundary.size);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/follow-up-footer.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.tap(find.byType(CopyButton).last);
    await tester.pump();
    expect(copied, answers.last);
    final forkButtons = find.byWidgetPredicate(
      (widget) => widget is IdeHover && widget.message == 'Fork from here',
    );
    expect(forkButtons, findsNWidgets(2));
    await tester.tap(forkButtons.first);
    await tester.tap(forkButtons.last);
    expect(forked, [1, 3]);
    feed.update([
      ...done,
      const AssistantTextItem('Still working'),
    ], streaming: true);
    await tester.pump();
    expect(footers().map((footer) => footer.answer), answers);
  });

  testWidgets('compaction dividers leave preceding reply footers in place', (
    tester,
  ) async {
    const worked = Duration(seconds: 2);
    final feed = _Feed(const [
      UserMessageItem(text: 'Run the task', worked: worked),
      AssistantTextItem('Ordinary answer.'),
      NoticeItem(NoticeKind.compaction, 'Automatic compaction'),
      AssistantTextItem(
        'Follow-up answer.',
        finalReply: true,
        unprompted: true,
      ),
      NoticeItem(NoticeKind.compaction, 'Follow-up compaction'),
      UserMessageItem(text: '/compact', worked: worked),
      NoticeItem(NoticeKind.compaction, 'Manual compaction'),
    ]);
    await _pump(tester, feed);

    final footers = find.byType(TurnFooter);
    expect(
      tester.widgetList<TurnFooter>(footers).map((footer) => footer.answer),
      ['Ordinary answer.', 'Follow-up answer.'],
    );
    expect(
      tester.getBottomLeft(footers.first).dy,
      lessThan(tester.getTopLeft(find.text('Automatic compaction')).dy),
    );
    expect(
      tester.getBottomLeft(footers.last).dy,
      lessThan(tester.getTopLeft(find.text('Follow-up compaction')).dy),
    );
    expect(find.text('Manual compaction'), findsOneWidget);
  });

  testWidgets('a finished turn folds its work before its answer', (
    tester,
  ) async {
    await _pump(tester, _Feed(_turn(worked: const Duration(seconds: 65))));

    expect(_text('Worked for 1m 5s · 1 file +1 -1'), findsOneWidget);
    expect(_text('Done, fixed.'), findsOneWidget);
    expect(_text('Found it.'), findsNothing);
    expect(_text('main.dart'), findsNothing);

    // Open: its words and edit, its run folded on its own.
    await _toggle(tester, find.byType(WorkFoldLine));
    expect(_text('Found it.'), findsOneWidget);
    expect(_text('main.dart'), findsOneWidget);
    expect(_text('b.dart'), findsOneWidget);
    expect(
      _text('Read 1 file, searched 1 pattern · thought 3s'),
      findsOneWidget,
    );
    expect(_text('a.dart'), findsNothing);

    await _toggle(tester, find.byType(StepsFoldLine));
    expect(_text('a.dart'), findsOneWidget);
    expect(_text('grep -rn foo lib'), findsOneWidget);

    await _toggle(tester, find.byType(WorkFoldLine));
    expect(_text('Found it.'), findsNothing);
    expect(_text('a.dart'), findsNothing);
    expect(_text('Done, fixed.'), findsOneWidget);
  });

  testWidgets('what a fold opening shows grows from nothing; closed, it '
      'shrinks away and the list lets its rows go', (tester) async {
    await _pump(tester, _Feed(_turn(worked: const Duration(seconds: 65))));
    final rows = find.byType(ChatFindRow, skipOffstage: false);
    final closed = rows.evaluate().length;

    await tester.tap(find.byType(WorkFoldLine));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    double height() => tester
        .getSize(
          find.ancestor(
            of: _text('Found it.'),
            matching: find.byType(ChatFindRow),
          ),
        )
        .height;
    final growing = height();
    await tester.pump(const Duration(milliseconds: 300));
    expect(growing, greaterThan(0));
    expect(growing, lessThan(height()));
    expect(rows.evaluate().length, greaterThan(closed));

    await _toggle(tester, find.byType(WorkFoldLine));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(rows.evaluate().length, closed);
  });

  testWidgets('a run under way shows the step it is on once it has run a '
      'moment, then folds', (tester) async {
    final feed = _Feed([
      const UserMessageItem(text: 'Fix the bug'),
      const ToolCallItem(kind: ToolKind.read, target: 'a.dart'),
      const ThinkingItem(text: 'Hm.', tokens: 2, seconds: 2),
      const ToolCallItem(
        kind: ToolKind.grep,
        target: 'needle',
        status: ToolStatus.running,
      ),
      const LiveStatusItem('Planning next move', visible: false),
    ], streaming: true);
    await _pump(tester, feed);
    expect(_text('Read 1 file, searched 1 pattern'), findsOneWidget);
    expect(_text('a.dart'), findsNothing);
    // Not in a blink: it might be done before it is seen.
    expect(_text('needle'), findsNothing);
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump();
    expect(_text('needle'), findsOneWidget);

    // Done: the turn's work folds before its answer.
    feed.update([
      const UserMessageItem(text: 'Fix the bug', worked: Duration(seconds: 9)),
      const ToolCallItem(kind: ToolKind.read, target: 'a.dart'),
      const ThinkingItem(text: 'Hm.', tokens: 2, seconds: 2),
      const ToolCallItem(kind: ToolKind.grep, target: 'needle'),
      const AssistantTextItem('It was the needle.'),
    ], streaming: false);
    await tester.pump();
    expect(_text('Worked for 9s'), findsOneWidget);
    expect(_text('needle'), findsOneWidget, reason: 'in the answer only');
    expect(_text('It was the needle.'), findsOneWidget);
    expect(_text('Read 1 file'), findsNothing);
  });

  testWidgets('a step under way done in a blink never shows; one that '
      'showed stays a moment once done', (tester) async {
    List<ChatItem> turn(ToolStatus last) => [
      const UserMessageItem(text: 'Fix the bug'),
      const ToolCallItem(kind: ToolKind.read, target: 'a.dart'),
      ToolCallItem(kind: ToolKind.grep, target: 'needle', status: last),
      const LiveStatusItem('Planning next move', visible: false),
    ];
    final feed = _Feed(turn(ToolStatus.running), streaming: true);
    await _pump(tester, feed);
    await tester.pump(const Duration(milliseconds: 100));
    feed.update(turn(ToolStatus.succeeded), streaming: true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_text('needle'), findsNothing);

    // Run again, long enough to show; done, kept, then folded.
    feed.update(turn(ToolStatus.running), streaming: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump();
    expect(_text('needle'), findsOneWidget);
    feed.update(turn(ToolStatus.succeeded), streaming: true);
    await tester.pump();
    expect(_text('needle'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 701));
    await tester.pump();
    expect(_text('needle'), findsNothing);
  });

  testWidgets('a thought of a blink stays closed; a longer one opens as it '
      'streams', (tester) async {
    List<ChatItem> turn({int? seconds}) => [
      const UserMessageItem(text: 'Fix the bug'),
      ThinkingItem(text: 'Where is the needle', tokens: 4, seconds: seconds),
      const LiveStatusItem('Planning next move', visible: false),
    ];
    final feed = _Feed(turn(), streaming: true);
    // Its words as they stream.
    final words = find.byType(LiveSelectableText);
    await _pump(tester, feed);
    expect(words, findsNothing);
    feed.update(turn(seconds: 0), streaming: true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(words, findsNothing);
    expect(_text('Where is the needle'), findsNothing);

    feed.update([
      ...turn(seconds: 0).take(2),
      ...turn().skip(1),
    ], streaming: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 301));
    await tester.pump(const Duration(milliseconds: 400));
    expect(words, findsOneWidget);
  });

  testWidgets('a step shown on its own stays a moment as a run takes it', (
    tester,
  ) async {
    final feed = _Feed([
      const UserMessageItem(text: 'Fix the bug'),
      const ToolCallItem(kind: ToolKind.read, target: 'a.dart'),
      const LiveStatusItem('Planning next move', visible: false),
    ], streaming: true);
    await _pump(tester, feed);
    expect(_text('a.dart'), findsOneWidget);
    feed.update([
      const UserMessageItem(text: 'Fix the bug'),
      const ToolCallItem(kind: ToolKind.read, target: 'a.dart'),
      const ToolCallItem(kind: ToolKind.read, target: 'b.dart'),
      const LiveStatusItem('Planning next move', visible: false),
    ], streaming: true);
    await tester.pump();
    expect(_text('Read 2 files'), findsOneWidget);
    expect(_text('a.dart'), findsOneWidget, reason: 'not gone in a blink');
    await tester.pump(const Duration(milliseconds: 701));
    await tester.pump();
    expect(_text('a.dart'), findsNothing);
  });

  testWidgets('a turn ending while the user reads above folds once they '
      'are back at the bottom', (tester) async {
    final long = List.filled(60, 'A line of what was found.').join('\n\n');
    final feed = _Feed([
      ..._turn(words: long).take(7),
      const LiveStatusItem('Planning next move', visible: false),
    ], streaming: true);
    await _pump(tester, feed);
    final list = find.byType(SuperListView);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    pointer.hover(tester.getCenter(list));
    for (var i = 0; i < 40; i++) {
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -200)));
      // The wheel's notch eased out (120 ms).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(_text('Fix the bug'), findsWidgets);

    feed.update(
      _turn(worked: const Duration(seconds: 30), words: long),
      streaming: false,
    );
    await tester.pump();
    expect(_text('Worked for 30s'), findsOneWidget);
    expect(find.byType(StepsFoldLine), findsOneWidget, reason: 'kept open');

    for (var i = 0; i < 80; i++) {
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 400)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump();
    expect(_text('Worked for 30s'), findsOneWidget);
    expect(find.byType(StepsFoldLine), findsNothing);
    expect(_text('Done, fixed.'), findsOneWidget);
  });

  testWidgets('copying a fold copies its line', (tester) async {
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await _pump(tester, _Feed(_turn(worked: const Duration(seconds: 65))));
    await tester.tap(_text('Done, fixed.'));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pump();
    expect(
      copied,
      'Fix the bug\nWorked for 1m 5s · 1 file +1 -1\nDone, fixed.',
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
