import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:bao_remote/acp.dart';
import 'package:bao_remote/claude.dart';
import 'package:bao_remote/local.dart' show ClaudeSessions;
import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/kernel/transcript.dart';
import 'package:baocode/chat/chat_screen.dart';
import 'package:baocode/chat/chat_session.dart';
import 'package:baocode/chat/widgets/agent_step.dart'
    show AgentStep, StopButton;
import 'package:baocode/ide/ide_input.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:baocode/usage/usage_ledger.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../kernel_test.dart' show FakeCli;

void main() {
  testWidgets(
    'the cold overview fits a narrow pane and stays with its session',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(380, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const name = 'coordinator-for-the-parser-fixture-and-encoding-review';
      const title =
          'Parser fixture compatibility and encoding verification on Windows';
      final oldPeer = ClaudeHistoryPage.fromJson({'entries': []});
      late final KernelDescriptor descriptor;
      descriptor = KernelDescriptor(
        id: 'claude-code',
        label: 'Agent',
        icon: Icons.auto_awesome,
        description: '',
        create: (context) => ClaudeCodeKernel(
          descriptor,
          context,
          start: (_) async => FakeCli(),
          readHistoryPage: (session, {required turns, before}) async =>
              session.id == 'old-peer'
              ? oldPeer
              : const ClaudeHistoryPage(
                  [],
                  swarm: SwarmSnapshot(
                    swarmId: 'restored',
                    title: title,
                    members: [
                      SwarmMember(
                        name: name,
                        conversationId: 'coordinator-id',
                        role: SwarmMemberRole.coordinator,
                        status: SwarmMemberStatus.killed,
                      ),
                    ],
                  ),
                ),
        ),
      );
      ChatSession open(String id) => ChatSession(
        historyCount: 0,
        kernel: descriptor,
        kernels: [descriptor],
        kernelContext: KernelContext(
          resume: SessionRecord(
            id: id,
            title: id,
            cwd: '.',
            updatedAt: DateTime.utc(2026),
          ),
        ),
      );
      final swarm = open('swarm-session');
      final legacy = open('old-peer');
      addTearDown(swarm.dispose);
      addTearDown(legacy.dispose);
      Future<void> show(ChatSession session) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            home: ChatScreen(
              key: ObjectKey(session),
              session: session,
              embedded: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final entry = find.text('Swarm overview');
      await show(swarm);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text('@$name'), findsOneWidget);
      expect(find.text('Terminated'), findsOneWidget);
      expect(find.text('No posts yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await show(legacy);
      expect(entry, findsNothing);
      expect(find.text(title), findsNothing);
      await show(swarm);
      expect(entry, findsOneWidget);
      expect(find.text(title), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('an open ordinary child view receives new disk steps in place', (
    tester,
  ) async {
    final cli = FakeCli();
    late final KernelDescriptor descriptor;
    descriptor = KernelDescriptor(
      id: 'claude-code',
      label: 'Agent',
      icon: Icons.auto_awesome,
      description: '',
      create: (context) =>
          ClaudeCodeKernel(descriptor, context, start: (_) async => cli),
    );
    final session = ChatSession(kernel: descriptor, kernels: [descriptor]);
    addTearDown(session.dispose);
    final shots = Platform.environment['NEXUS_PHASE5C_SHOTS'];
    const preview = ValueKey('subagent-live-preview');
    if (shots != null && Platform.isWindows) {
      await tester.runAsync(() async {
        final font = FontLoader('Snapshot')
          ..addFont(
            File(r'C:\Windows\Fonts\segoeui.ttf')
                .readAsBytes()
                .then(ByteData.sublistView),
          );
        await font.load();
        await (FontLoader(
          'codicon',
        )..addFont(rootBundle.load('assets/codicons/codicon.ttf'))).load();
      });
    }
    final theme = buildAppTheme();
    await tester.pumpWidget(
      MaterialApp(
        theme: shots == null
            ? theme
            : theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'Snapshot'),
              ),
        builder: (_, child) => RepaintBoundary(key: preview, child: child),
        home: ChatScreen(session: session, embedded: true),
      ),
    );
    session.send(const ComposerMessage(text: 'Review the parser'));
    await tester.pump(const Duration(milliseconds: 100));
    const parent = 'toolu_agy_reader';
    cli.push({
      'type': 'assistant',
      'message': {
        'id': 'spawn',
        'content': [
          {
            'type': 'tool_use',
            'id': parent,
            'name': 'Agent',
            'input': {
              'description': 'Inspect the parser',
              'subagent_type': 'Reader',
              'prompt': 'Review the parser implementation',
            },
          },
        ],
      },
    });
    await tester.pump(const Duration(milliseconds: 100));
    final card = find.byType(AgentStep);
    expect(card, findsOneWidget);
    await tester.tap(card);
    await tester.pump(const Duration(milliseconds: 350));
    Map<String, Object?> update(String text) => {
      'type': 'system',
      'subtype': 'subagent_transcript',
      'tool_use_id': parent,
      'steps': [
        const SwarmWorkerStep(
          index: 1,
          kind: 'tool',
          title: 'Read parser.dart',
          target: 'parser.dart',
          toolName: 'read_file',
        ).toJson(),
        SwarmWorkerStep(index: 2, kind: 'reply', title: text).toJson(),
      ],
    };
    cli.push(update('Checking parser coverage.'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Checking parser coverage.'), findsOneWidget);
    cli.push(update('Parser coverage confirmed.'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Checking parser coverage.'), findsNothing);
    expect(find.text('Parser coverage confirmed.'), findsOneWidget);
    expect(find.textContaining('parser.dart'), findsWidgets);
    if (shots != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(preview),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ImageByteFormat.png);
        File(p.join(shots, 'subagent-live.png'))
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.pumpWidget(const SizedBox());
  });

  test(
    'reopens paged Swarm history and merges live updates in place',
    () async {
      DateTime stamp(int minute) => DateTime.utc(2026, 1, 1, 9, minute);
      Map<String, Object?> prompt(String id, int minute) => {
        'type': 'user',
        'uuid': id,
        'timestamp': stamp(minute).toIso8601String(),
        'message': {'role': 'user', 'content': id},
      };
      SwarmMessage post(int seq, int minute) => SwarmMessage(
        seq: seq,
        agent: 'parser',
        text: 'report-$seq',
        timestamp: stamp(minute),
      );
      SwarmSnapshot swarm({bool live = false}) => SwarmSnapshot(
        swarmId: 's',
        title: 'Parser',
        members: [
          SwarmMember(
            name: 'parser',
            conversationId: 'parser-id',
            role: SwarmMemberRole.worker,
            status: SwarmMemberStatus.waiting,
            steps: [
              SwarmWorkerStep(
                index: 1,
                kind: 'tool',
                title: 'Read parser',
                time: stamp(5).toIso8601String(),
              ),
              SwarmWorkerStep(
                index: 2,
                kind: 'reply',
                title: live ? 'Live reply' : 'Saved reply',
              ),
            ],
          ),
        ],
        messages: [post(1, 6), post(2, 10), post(3, 15), if (live) post(4, 25)],
      );
      final cli = FakeCli();
      final earlierPage = Completer<ClaudeHistoryPage>();
      final kernel = ClaudeCodeKernel(
        MockKernels.claudeCode,
        KernelContext(
          cwd: '/p',
          resume: SessionRecord(
            id: 's',
            title: 'Parser',
            updatedAt: stamp(20),
            cwd: '/p',
          ),
        ),
        start: (_) async => cli,
        readHistoryPage: (_, {required turns, before}) async => before == null
            ? ClaudeHistoryPage(
                [prompt('ten', 10), prompt('twenty', 20)],
                earlier: 'ten',
                swarm: swarm(),
              )
            : earlierPage.future,
      );
      addTearDown(kernel.dispose);
      final transcript = Transcript();
      kernel.events.listen(transcript.apply);
      List<String> ids() => [for (final (id, _) in transcript.liveItems) id];
      await pumpEventQueue();
      expect(ids(), ['ten', 'swarm-post:s:2', 'swarm-post:s:3', 'twenty']);
      expect(transcript.swarm?.messages.map((post) => post.seq), [1, 2, 3]);
      final loadingEarlier = kernel.loadEarlier();
      kernel.send(const KernelTurn(id: 'live', text: 'continue'));
      await pumpEventQueue();
      void update() => cli.push({
        'type': 'system',
        'subtype': 'swarm_update',
        'swarm': swarm(live: true).toJson(),
      });
      update();
      await pumpEventQueue();
      expect(ids(), contains('swarm-post:s:4'));
      expect(ids(), isNot(contains('swarm-post:s:1')));
      expect(ids(), isNot(contains('swarm-worker:parser')));
      final latestSwarm = transcript.swarm;
      expect(latestSwarm?.messages.last.seq, 4);
      earlierPage.complete(
        ClaudeHistoryPage([
          prompt('start', 0),
          prompt('seven', 7),
        ], swarm: swarm()),
      );
      await loadingEarlier;
      await pumpEventQueue();
      expect(transcript.swarm, same(latestSwarm));
      expect(ids().take(8), [
        'start',
        'swarm-worker:parser',
        'swarm-post:s:1',
        'seven',
        'ten',
        'swarm-post:s:2',
        'swarm-post:s:3',
        'twenty',
      ]);
      final worker = transcript.itemAt(
        transcript.indexOf('swarm-worker:parser')!,
      ) as AgentItem;
      expect(worker.children.whereType<ToolCallItem>(), hasLength(1));
      expect(
        worker.children.whereType<AssistantTextItem>().single.text,
        'Live reply',
      );
      final before = ids();
      update();
      await pumpEventQueue();
      expect(ids(), before);
    },
  );

  test(
    'Swarm matches only identified tools one-to-one without dropping live work',
    () async {
      final cli = FakeCli();
      final kernel = ClaudeCodeKernel(
        MockKernels.claudeCode,
        const KernelContext(cwd: '/p'),
        start: (_) async => cli,
      );
      addTearDown(kernel.dispose);
      final transcript = Transcript();
      kernel.events.listen(transcript.apply);
      kernel.send(const KernelTurn(id: 'start', text: 'Start working'));
      await pumpEventQueue();

      const worker = 'swarm-worker:parser';
      void snapshot(List<SwarmWorkerStep> steps, {String id = 'parser-id'}) =>
          cli.push({
            'type': 'system',
            'subtype': 'swarm_update',
            'swarm': SwarmSnapshot(
              swarmId: 's',
              title: 'Parser tools',
              members: [
                SwarmMember(
                  name: 'parser',
                  conversationId: id,
                  role: SwarmMemberRole.worker,
                  status: SwarmMemberStatus.working,
                  steps: steps,
                ),
              ],
              messages: const [],
            ).toJson(),
          });
      void live(String id, String path, String? key) => cli.push({
        'type': 'assistant',
        'parent_tool_use_id': worker,
        'message': {
          'id': 'message-$id',
          'content': [
            {
              'type': 'tool_use',
              'id': id,
              'name': 'Read',
              'input': {'file_path': path},
              'agy_tool_key': key,
            },
          ],
        },
      });
      List<ToolCallItem> tools() =>
          (transcript.itemAt(transcript.indexOf(worker)!) as AgentItem).children
              .whereType<ToolCallItem>()
              .toList();

      snapshot(const []);
      await pumpEventQueue();
      live('tool-1', '/p/a.dart', 'a-key');
      live('tool-2', '/p/a.dart', 'a-key');
      live('tool-3', '/p/b.dart', 'b-key');
      await pumpEventQueue();
      expect(tools().map((tool) => tool.path), [
        '/p/a.dart',
        '/p/a.dart',
        '/p/b.dart',
      ]);

      const match = SwarmWorkerStep(
        index: 1,
        kind: 'tool',
        title: 'Read a.dart',
        path: '/p/a.dart',
        toolKey: 'a-key',
      );
      const oldPeer = SwarmWorkerStep(
        index: 2,
        kind: 'tool',
        title: 'Read b.dart',
        path: '/p/b.dart',
      );
      for (var poll = 0; poll < 2; poll++) {
        snapshot(const [match, oldPeer]);
        await pumpEventQueue();
        expect(tools().map((tool) => tool.path), [
          '/p/a.dart',
          '/p/b.dart',
          '/p/a.dart',
          '/p/b.dart',
        ]);
        expect(tools().first.kind, ToolKind.read);
        expect(tools()[1].kind, ToolKind.other);
      }

      snapshot(const [match], id: 'replacement-worker');
      await pumpEventQueue();
      expect(tools(), hasLength(1));
      expect(tools().single.kind, ToolKind.other);
    },
  );

  test(
    'saved ACP child steps remain inside the correct older Agent card',
    () async {
      final root = await Directory.systemTemp.createTemp('agy-child-history-');
      addTearDown(() => root.delete(recursive: true));
      const tool = 'toolu_agy_child';
      const child = '12345678-0000-0000-0000-000000000002';
      const orphan = '12345678-0000-0000-0000-000000000003';
      final brain = p.join(root.path, 'brain');
      void childLog(String id, String reply) {
        final log = File(
          p.join(brain, id, '.system_generated', 'logs', 'transcript.jsonl'),
        );
        log.parent.createSync(recursive: true);
        log.writeAsStringSync(
          '${jsonEncode({
            'type': 'PLANNER_RESPONSE',
            'status': 'DONE',
            'step_index': 1,
            'thinking': 'Child analysis',
            'content': reply,
            'tool_calls': [
              {
                'name': 'read_file',
                'args': {'Path': 'fixture.dart'},
              },
            ],
          })}\n',
        );
      }

      childLog(child, 'Saved child answer');
      childLog(orphan, 'Discarded branch answer');
      Map<String, Object?> entry(
        String id,
        String? parent,
        String role,
        Object content, {
        Map<String, Object?> extra = const {},
      }) => {
        'uuid': id,
        'parentUuid': parent,
        'type': role == 'assistant' ? 'assistant' : 'user',
        'message': {
          'role': role,
          if (role == 'assistant') 'id': 'm-$id',
          'content': content,
        },
        ...extra,
      };
      List<Map<String, Object?>> result(String text) => [
        {'type': 'tool_result', 'tool_use_id': tool, 'content': text},
      ];
      final history = File(p.join(root.path, 'session.jsonl'));
      history.writeAsStringSync(
        [
          entry('first', null, 'user', 'Delegate'),
          entry('call', 'first', 'assistant', [
            {
              'type': 'tool_use',
              'name': 'Agent',
              'id': tool,
              'input': {'description': 'Helper'},
            },
          ]),
          entry(
            'discarded',
            'call',
            'user',
            result('wrong branch'),
            extra: {'agySubagentConversationId': orphan},
          ),
          entry('second', 'call', 'user', 'Continue'),
          entry(
            'result',
            'second',
            'user',
            result('No child prose in main log'),
            extra: {'agySubagentConversationId': child},
          ),
        ].map(jsonEncode).join('\n'),
      );
      final kernel = ClaudeCodeKernel(
        MockKernels.claudeCode,
        KernelContext(
          cwd: root.path,
          resume: SessionRecord(
            id: 's',
            title: 'Child replay',
            updatedAt: DateTime(2026),
            cwd: root.path,
            path: history.path,
          ),
        ),
        start: (_) async => FakeCli(),
        readHistoryPage: (_, {required turns, before}) async {
          final page = await ClaudeSessions.readPage(
            history.path,
            turns: 1,
            before: before,
            indexDir: p.join(root.path, 'index'),
            swarmBrainDir: brain,
          );
          return page;
        },
      );
      addTearDown(kernel.dispose);
      final transcript = Transcript();
      kernel.events.listen(transcript.apply);
      for (var i = 0; i < 200 && transcript.indexOf('second') == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(transcript.indexOf('second'), isNotNull);
      expect(transcript.indexOf(tool), isNull);
      await kernel.loadEarlier();
      await pumpEventQueue();
      final card = transcript.itemAt(transcript.indexOf(tool)!) as AgentItem;
      expect(
        card.children.whereType<ThinkingItem>().single.text,
        'Child analysis',
      );
      expect(card.children.whereType<ToolCallItem>(), hasLength(1));
      expect(
        card.children.whereType<AssistantTextItem>().single.text,
        'Saved child answer',
      );
      expect(
        transcript.liveItems
            .map((row) => row.$2)
            .whereType<AssistantTextItem>(),
        isEmpty,
      );
    },
  );

  testWidgets('opens a worker, sends to that worker and returns to chat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1050, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ledger = UsageLedger(MemoryUsageStorage())..enabled = false;
    final previous = UsageLedger.current;
    UsageLedger.current = ledger;
    addTearDown(() {
      UsageLedger.current = previous;
      ledger.dispose();
    });
    final cli = FakeCli();
    late final KernelDescriptor descriptor;
    descriptor = KernelDescriptor(
      id: 'claude-code',
      label: 'Agent',
      icon: Icons.auto_awesome,
      description: '',
      create: (context) =>
          ClaudeCodeKernel(descriptor, context, start: (_) async => cli),
    );
    final session = ChatSession(
      kernel: descriptor,
      kernels: [descriptor],
      historyCount: 0,
    );
    addTearDown(session.dispose);
    final shots = Platform.environment['NEXUS_PHASE5C_SHOTS'];
    const preview = ValueKey('swarm-preview');
    if (shots != null && Platform.isWindows) {
      await tester.binding.setSurfaceSize(const Size(720, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() async {
        final font = FontLoader('Snapshot')
          ..addFont(
            File(r'C:\Windows\Fonts\segoeui.ttf')
                .readAsBytes()
                .then(ByteData.sublistView),
          );
        await font.load();
        await (FontLoader(
          'codicon',
        )..addFont(rootBundle.load('assets/codicons/codicon.ttf'))).load();
      });
    }
    final theme = buildAppTheme();
    await tester.pumpWidget(
      MaterialApp(
        theme: shots == null
            ? theme
            : theme.copyWith(
                textTheme: theme.textTheme.apply(fontFamily: 'Snapshot'),
              ),
        builder: (_, child) => RepaintBoundary(key: preview, child: child),
        home: ChatScreen(session: session, embedded: true),
      ),
    );
    const overviewKey = ValueKey('swarm-overview-scroll');
    final entry = find.text('Swarm overview');
    expect(entry, findsNothing);
    session.send(const ComposerMessage(text: 'Start a Swarm'));
    await tester.pump(const Duration(milliseconds: 100));
    void update(SwarmMemberStatus status) => cli.push({
      'type': 'system',
      'subtype': 'swarm_update',
      'swarm': SwarmSnapshot(
        swarmId: 'swarm-fixture',
        title: 'Parser checks',
        members: [
          SwarmMember(
            name: 'parser',
            conversationId: 'parser-conversation',
            role: SwarmMemberRole.worker,
            status: status,
            currentActivity: 'Reviewing parser fixtures',
            brief: 'Check the parser',
            steps: const [
              SwarmWorkerStep(
                index: 1,
                kind: 'reply',
                title: 'Ready for another example.',
              ),
              SwarmWorkerStep(
                index: 1,
                kind: 'tool',
                title: 'Read fixture.dart',
              ),
            ],
          ),
        ],
        messages: const [
          SwarmMessage(
            seq: 1,
            agent: 'coordinator',
            kind: 'brief',
            text: 'Internal member assignment',
          ),
          SwarmMessage(
            seq: 2,
            agent: 'coordinator',
            channel: 'qa',
            text: 'The fixture is ready to review.',
          ),
        ],
      ).toJson(),
    });
    update(SwarmMemberStatus.working);
    cli.push({'type': 'result', 'subtype': 'success', 'duration_ms': 100});
    await tester.pumpAndSettle();
    expect(find.byKey(overviewKey), findsNothing);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    Finder inOverview(String text) =>
        find.descendant(of: find.byKey(overviewKey), matching: find.text(text));
    expect(inOverview('Working'), findsOneWidget);
    expect(inOverview('Reviewing parser fixtures'), findsOneWidget);
    expect(inOverview('The fixture is ready to review.'), findsOneWidget);
    expect(inOverview('Internal member assignment'), findsNothing);
    update(SwarmMemberStatus.waiting);
    cli.push({'type': 'system', 'subtype': 'swarm_update', 'swarm': {}});
    await tester.pumpAndSettle();
    expect(inOverview('Working'), findsNothing);
    expect(inOverview('Waiting'), findsOneWidget);
    final card = find.byType(AgentStep);
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byType(StopButton)),
      findsNothing,
    );
    if (shots != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(preview),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ImageByteFormat.png);
        File(p.join(shots, 'swarm-overview.png'))
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.tap(inOverview('@parser'));
    await tester.pumpAndSettle();
    final input = find.byWidgetPredicate(
      (widget) => widget is IdeInputBox && widget.placeholder == '@parser',
    );
    expect(input, findsOneWidget);
    expect(find.text('Ready for another example.'), findsOneWidget);
    expect(find.textContaining('Read fixture.dart'), findsWidgets);
    if (shots != null) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(preview),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ImageByteFormat.png);
        File(p.join(shots, 'swarm-worker-compose.png'))
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }
    await tester.enterText(
      find.descendant(of: input, matching: find.byType(EditableText)),
      '@parser-2 is waiting',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 250));
    expect(input, findsNothing);
    expect(
      cli.users.last['message'].toString(),
      contains('@parser @parser-2 is waiting'),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
