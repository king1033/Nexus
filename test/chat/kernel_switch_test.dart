import 'dart:async';

import 'package:bao_remote/claude.dart' show ClaudeHistoryPage;
import 'package:baocode/chat/chat_history_view.dart';
import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/step_folds.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/kernel_types.dart' show KernelTurn;
import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/link/chat_codec.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../encoding_shots.dart';
import '../kernel_test.dart' show FakeCli;

Map<String, Object?> prompt(String id, String text) => {
  'type': 'user',
  'uuid': id,
  'message': {'role': 'user', 'content': text},
};

Map<String, Object?> reply(String id, String text, {bool agy = false}) => {
  'type': 'assistant',
  'uuid': 'row-$id',
  'message': {
    'id': agy ? 'msg_agy_$id' : 'msg_$id',
    'model': agy ? 'gemini' : 'sonnet',
    'content': [
      {'type': 'text', 'text': text},
    ],
  },
};

const fromClaude = (
  from: ChatRuntime.claudeCode,
  to: ChatRuntime.antigravityAcp,
);
const fromAgy = (from: ChatRuntime.antigravityAcp, to: ChatRuntime.claudeCode);

({ChatSession session, ClaudeCodeKernel kernel}) openSession(
  FutureOr<ClaudeHistoryPage> Function(String? before) read,
  FakeCli cli,
) {
  late final ClaudeCodeKernel kernel;
  late final KernelDescriptor descriptor;
  descriptor = KernelDescriptor(
    id: 'claude-code',
    label: 'Claude Code',
    icon: Icons.auto_awesome,
    description: '',
    create: (context) => kernel = ClaudeCodeKernel(
      descriptor,
      context,
      start: (_) async => cli,
      readHistoryPage: (_, {required turns, before}) async => read(before),
    ),
  );
  final session = ChatSession(
    kernel: descriptor,
    kernels: [descriptor],
    kernelContext: KernelContext(
      cwd: 'C:/fixture',
      resume: SessionRecord(
        id: 'session',
        title: 'Runtime transitions',
        updatedAt: DateTime(2026),
        cwd: 'C:/fixture',
      ),
    ),
    historyCount: 0,
  );
  addTearDown(session.dispose);
  return (session: session, kernel: kernel);
}

Map<String, ChatKernelSwitch?> switches(ChatSession session) => {
  for (var i = 0; i < session.itemCount; i++)
    if (session.itemAt(i) case UserMessageItem(
      :final text,
      :final kernelSwitch,
    ))
      text: kernelSwitch,
};

void main() {
  testWidgets(
    'replays both directions, including a turn split over two pages',
    (tester) async {
      await loadEncodingShotFonts(
        tester,
        windowsFonts: {'Nexus CJK Test': 'msyh.ttc'},
      );
      tester.view.physicalSize = const Size(960, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final earlier = Completer<ClaudeHistoryPage>();
      final (:session, kernel: _) = openSession(
        (before) => before == null
            ? ClaudeHistoryPage([
                reply('2', 'Preview is ready.', agy: true),
                prompt('3', 'Summarize the verification.'),
                reply('3', 'No pending checks.'),
              ], earlier: 'u2')
            : earlier.future,
        FakeCli(),
      );
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildAppTheme().copyWith(
            textTheme: buildAppTheme().textTheme.apply(
              fontFamilyFallback: ['Nexus CJK Test'],
            ),
          ),
          home: Scaffold(body: ChatHistoryView(feed: session)),
        ),
      );
      await tester.pump();
      expect(switches(session), {'Summarize the verification.': fromAgy});
      final load = session.loadEarlier();
      earlier.complete(
        ClaudeHistoryPage([
          prompt('1', 'Collect the requirements.'),
          reply('1', 'Scope is fixed.'),
          prompt('2', 'Create the preview.'),
        ]),
      );
      await load;
      await tester.pumpAndSettle();
      expect(switches(session), {
        'Collect the requirements.': null,
        'Create the preview.': fromClaude,
        'Summarize the verification.': fromAgy,
      });
      expect(find.text('内核已切换：Claude Code → Antigravity ACP'), findsOneWidget);
      expect(find.text('内核已切换：Antigravity ACP → Claude Code'), findsOneWidget);
      await encodingShot(tester, 'kernel-switch-history');
    },
  );

  testWidgets('live marker waits for the first real top-level reply', (
    tester,
  ) async {
    final cli = FakeCli();
    final (:session, :kernel) = openSession(
      (_) => ClaudeHistoryPage([
        prompt('old', 'Old prompt'),
        reply('old', 'Old reply'),
      ]),
      cli,
    );
    await tester.pump();
    kernel.send(const KernelTurn(id: 'next', text: 'New prompt'));
    await tester.pump();
    expect(cli.users, hasLength(1));
    expect(switches(session)['New prompt'], isNull);

    cli.push({
      ...reply('worker', 'Child reply', agy: true),
      'parent_tool_use_id': 'task',
    });
    cli.push({...reply('error', 'Rejected', agy: true), 'error': 'rate_limit'});
    await tester.pump();
    expect(switches(session)['New prompt'], isNull);

    cli.push(reply('real', 'Real reply', agy: true));
    cli.push(reply('again', 'Continued reply', agy: true));
    cli.push({'type': 'result', 'subtype': 'success'});
    await tester.pump();
    expect(switches(session)['New prompt'], fromClaude);

    kernel.send(const KernelTurn(id: 'same', text: 'Same runtime'));
    await tester.pump();
    cli.push(reply('same', 'Another model on the same runtime', agy: true));
    cli.push({'type': 'result', 'subtype': 'success'});
    await tester.pump();
    expect(switches(session), containsPair('Same runtime', null));
    final rewind = kernel.rewind(itemId: 'next', index: 2, turns: 2);
    await tester.pump();
    expect(await rewind, isTrue);
    expect(switches(session), {'Old prompt': null});

    kernel.send(const KernelTurn(id: 'after-rewind', text: 'After rewind'));
    await tester.pump();
    cli.push(reply('after-rewind', 'New transition', agy: true));
    cli.push({'type': 'result', 'subtype': 'success'});
    await tester.pump();
    expect(switches(session)['After rewind'], fromClaude);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('prepending a split turn keeps its visible work open', (
    tester,
  ) async {
    final earlier = Completer<ClaudeHistoryPage>();
    Map<String, Object?> at(int seconds, Map<String, Object?> entry) => {
      ...entry,
      'timestamp': DateTime.utc(2026, 12, 4, 1, 0, seconds).toIso8601String(),
    };
    Map<String, Object?> tool(String id) => {
      'type': 'assistant',
      'uuid': 'row-$id',
      'message': {
        'id': 'msg_$id',
        'content': [
          {
            'type': 'tool_use',
            'id': id,
            'name': 'Read',
            'input': {'file_path': 'C:/fixture/$id.txt'},
          },
        ],
      },
    };
    final (:session, kernel: _) = openSession(
      (before) => before == null
          ? ClaudeHistoryPage([
              at(2, reply('step', 'Visible intermediate work')),
              at(3, tool('tail')),
              at(4, reply('result', 'Final result')),
              at(5, prompt('later', 'Later question')),
              at(6, reply('later', 'Later reply')),
            ], earlier: 'seam')
          : earlier.future,
      FakeCli(),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: ChatHistoryView(feed: session)),
      ),
    );
    await tester.pump();
    final visible = find.textContaining(
      'Visible intermediate work',
      findRichText: true,
    );
    expect(visible, findsOneWidget);
    final load = session.loadEarlier();
    earlier.complete(
      ClaudeHistoryPage([
        at(0, prompt('start', 'Start a task')),
        at(1, tool('head')),
      ]),
    );
    await load;
    await tester.pumpAndSettle();
    final seam = session.prependedCount;
    final folds = StepFolds.of(session.itemCount, session.itemAt, live: false);
    expect(folds.workAt(seam)?.start, lessThan(seam));
    expect(visible, findsOneWidget);
  });

  test('prompt wire metadata is optional and ignores unknown runtimes', () {
    final wire = ChatCodec.encode(
      const UserMessageItem(text: 'Next', kernelSwitch: fromClaude),
    );
    expect(
      (ChatCodec.decode(wire) as UserMessageItem).kernelSwitch,
      fromClaude,
    );
    final bad = {
      ...wire,
      'kernelSwitch': {'from': 'other', 'to': 'antigravityAcp'},
    };
    expect((ChatCodec.decode(bad) as UserMessageItem).kernelSwitch, isNull);
    expect(
      (ChatCodec.decode({
        't': 'user',
        'text': 'Old',
      }) as UserMessageItem).kernelSwitch,
      isNull,
    );
  });
}
