import 'dart:async';
import 'dart:convert';
import 'dart:io';

// The backend is imported directly until its public ACP exports are wired in.
// ignore: implementation_imports
import 'package:bao_remote/src/acp/swarm_model.dart';
// ignore: implementation_imports
import 'package:bao_remote/src/acp/swarm_watcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('ignores a board link outside the host brain directory', () async {
    final root = await Directory.systemTemp.createTemp('swarm-linked-board-');
    addTearDown(() => root.delete(recursive: true));
    final brain = p.join(root.path, 'brain');
    final swarm = Directory(
      p.join(brain, 'coordinator', '.system_generated', 'swarm'),
    )..createSync(recursive: true);
    File(p.join(swarm.path, 'members.json')).writeAsStringSync(
      jsonEncode({'title': 'Allowed roster', 'members': <String, Object?>{}}),
    );
    final outside = File(p.join(root.path, 'outside.jsonl'))
      ..writeAsStringSync(
        '${jsonEncode({'seq': 1, 'agent': 'worker', 'text': 'unrelated'})}\n',
      );
    try {
      await Link(p.join(swarm.path, 'board.jsonl')).create(outside.path);
    } on FileSystemException {
      markTestSkipped('This account cannot create links');
      return;
    }
    final snapshot = readSwarmSnapshotSync(brain, 'coordinator');
    expect(snapshot?.title, 'Allowed roster');
    expect(snapshot?.messages, isEmpty);
  });

  group('SwarmModel & parsers', () {
    test('parses mentions, numbered shard groups, @all, and @#channel', () {
      final roster = {'coordinator', 'fix-1', 'fix-2', 'verifier'};
      final r = parseMentions(
        '@fix please verify with @VERIFIER and @#parser, also @all check #4',
        roster,
      );
      expect(r.mentions, containsAll(['fix-1', 'fix-2', 'verifier']));
      expect(r.channels, ['parser']);
      expect(r.isAll, isTrue);
    });

    test('builds SwarmSnapshot from real Antigravity swarm disk layout', () {
      final membersJson = jsonEncode({
        'title': 'Parallel parser refactor',
        'members': {
          'coordinator': {
            'conversation_id': 'conv-coord',
            'role': 'coordinator',
            'phase': 'RUNNING',
            'wake_mode': 'mentions',
            'last_read_seq': 4,
            'killed': false,
            'model': 'gemini-4-neon-high',
          },
          'parser': {
            'conversation_id': 'conv-parser',
            'role': 'worker',
            'phase': 'RUNNING',
            'wake_mode': 'working',
            'workspace_mode': 'share',
            'last_read_seq': 3,
            'killed': false,
            'model': 'gemini-4-neon-high',
          },
          'verifier': {
            'conversation_id': 'conv-verifier',
            'role': 'worker',
            'phase': 'RUNNING',
            'wake_mode': 'mentions',
            'last_read_seq': 2,
            'killed': false,
            'model': 'claude-opus-5-5-high',
          },
          'old-worker': {
            'conversation_id': 'conv-old',
            'role': 'worker',
            'phase': 'KILLED',
            'killed': true,
            'model': 'gemini-3.8-flash-low',
          },
        },
      });
      final boardJsonl = [
        jsonEncode({
          'seq': 1,
          'agent': 'coordinator',
          'text': '@parser Refactor lib/parser.dart and post [done].',
          'time': '2026-11-28 18:30:00',
          'kind': 'brief',
        }),
        jsonEncode({
          'seq': 2,
          'agent': 'coordinator',
          'text': '@verifier Wait for @parser and verify tests.',
          'time': '2026-11-28 18:30:01',
          'kind': 'brief',
        }),
        jsonEncode({
          'seq': 3,
          'agent': 'parser',
          'text': '@verifier [done] Refactored parser, see #1. All unit tests pass.',
          'time': '2026-11-28 18:32:10',
        }),
        jsonEncode({
          'seq': 4,
          'agent': 'verifier',
          'text': '@coordinator [done] Verified #3, zero regressions.',
          'time': '2026-11-28 18:33:05',
        }),
      ].join('\n');
      final planJson = jsonEncode({
        'goal': {
          'title': 'Refactor parser safely',
          'line': 'Split lexing, update AST, verify tests.',
        },
        'tasks': {'parser': 'Refactor parser.dart', 'verifier': 'Verify diff'},
        'threads': [
          {
            'id': 't-parse',
            'title': 'Parser core',
            'goal': 'Clean AST output',
            'tasks': ['parser', 'verifier'],
          },
        ],
      });

      final parserTranscript = [
        jsonEncode({
          'step_index': 1,
          'type': 'PLANNER_RESPONSE',
          'status': 'DONE',
          'model': 'gemini-4-neon-high',
          'input_tokens': 12400,
          'output_tokens': 320,
          'tool_calls': [
            {
              'name': 'edit_file',
              'args': {'Path': '"/repo/lib/parser.dart"'},
            },
          ],
        }),
      ].join('\n');

      final snap = buildSwarmSnapshot(
        swarmId: 'conv-coord',
        membersJson: membersJson,
        boardJsonl: boardJsonl,
        planJson: planJson,
        transcripts: {
          'conv-parser': summarizeWorkerTranscript(parserTranscript),
        },
      );

      expect(snap, isNotNull);
      expect(snap!.title, 'Parallel parser refactor');
      expect(snap.headSeq, 4);
      expect(snap.members.length, 4);
      expect(snap.activeCount, 1); // parser is actively working
      expect(snap.killedCount, 1);
      expect(
        snap.memberNamed('parser')!.currentActivity,
        'Editing parser.dart',
      );
      expect(snap.memberNamed('parser')!.workspaceMode, 'share');
      expect(snap.memberNamed('verifier')!.unreadCount, 2);
      expect(snap.plan?.goalTitle, 'Refactor parser safely');
      expect(snap.edges.length, 4);
      expect(snap.edgesUpTo(2).length, 2);

      // JSON round-trip preserves all fields.
      final roundTrip = SwarmSnapshot.fromJson(snap.toJson());
      expect(roundTrip.title, snap.title);
      expect(roundTrip.messages.length, snap.messages.length);
      expect(roundTrip.members.length, snap.members.length);
      expect(roundTrip.edges.length, snap.edges.length);
      expect(roundTrip.plan?.threads.first.title, 'Parser core');
    });

    test('SwarmWatcher emits snapshot when swarm files appear on disk', () async {
      final tmp = await Directory.systemTemp.createTemp('swarm-watch-test-');
      addTearDown(() => tmp.delete(recursive: true));
      final swarmId = '11111111-2222-3333-4444-555555555555';
      final received = <SwarmSnapshot>[];
      final watcher = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(milliseconds: 50),
        onSnapshot: received.add,
      )..start();
      addTearDown(watcher.dispose);

      final swarmDir = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'swarm'),
      );
      await swarmDir.create(recursive: true);
      await File(p.join(swarmDir.path, 'members.json')).writeAsString(
        jsonEncode({
          'title': 'Live Watch Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      await File(p.join(swarmDir.path, 'board.jsonl')).writeAsString(
        '${jsonEncode({'seq': 1, 'agent': 'coordinator', 'text': '@all starting', 'time': '2026-11-28 18:45:00'})}\n',
      );
      watcher.checkNow();
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(received, isNotEmpty);
      expect(received.last.title, 'Live Watch Swarm');
      expect(received.last.messages.length, 1);
    });

    test('SwarmWatcher incrementally parses appended transcripts, partial lines, truncation, and state overrides', () async {
      final tmp = await Directory.systemTemp.createTemp('swarm-inc-test-');
      addTearDown(() => tmp.delete(recursive: true));
      const swarmId = 'swarm-inc-coord';
      const workerConvId = 'swarm-inc-worker-1';

      final swarmDir = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'swarm'),
      )..createSync(recursive: true);
      final workerLogsDir = Directory(
        p.join(tmp.path, workerConvId, '.system_generated', 'logs'),
      )..createSync(recursive: true);

      final membersFile = File(p.join(swarmDir.path, 'members.json'));
      final boardFile = File(p.join(swarmDir.path, 'board.jsonl'));
      final transcriptFile = File(
        p.join(workerLogsDir.path, 'transcript.jsonl'),
      );

      membersFile.writeAsStringSync(
        jsonEncode({
          'title': 'Incremental Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'phase': 'RUNNING',
              'wake_mode': 'mentions',
              'killed': false,
            },
            'worker-1': {
              'conversation_id': workerConvId,
              'role': 'worker',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      boardFile.writeAsStringSync(
        '${jsonEncode({'seq': 1, 'agent': 'coordinator', 'text': '@worker-1 start', 'kind': 'brief'})}\n',
      );

      final step1 = jsonEncode({
        'step_index': 1,
        'type': 'PLANNER_RESPONSE',
        'status': 'DONE',
        'input_tokens': 100,
        'output_tokens': 25,
        'tool_calls': [
          {
            'name': 'read_file',
            'args': {'Path': '"/repo/a.dart"'},
          },
        ],
      });
      final step2 = jsonEncode({
        'step_index': 2,
        'type': 'GENERIC',
        'status': 'DONE',
        'content': 'file body ok',
      });
      final step3 = jsonEncode({
        'step_index': 3,
        'type': 'PLANNER_RESPONSE',
        'status': 'DONE',
        'input_tokens': 200,
        'output_tokens': 50,
        'content': 'All done!',
        'tool_calls': const <Object>[],
      });

      // Write step 1 + a half-written step 2 (no trailing newline yet).
      transcriptFile.writeAsStringSync('$step1\n${step2.substring(0, 15)}');

      final received = <SwarmSnapshot>[];
      final watcher = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: received.add,
      )..start();
      addTearDown(watcher.dispose);

      expect(received, hasLength(1));
      var w1 = received.last.memberNamed('worker-1')!;
      expect(w1.status, SwarmMemberStatus.working);
      expect(w1.stepsCount, 1);
      expect(w1.totalTokens, 125);
      expect(w1.steps, hasLength(1));
      expect(w1.steps.single.detail, isNull);
      final toolKey = w1.steps.single.toolKey;
      expect(toolKey, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(
        readSwarmSnapshotSync(
          tmp.path,
          swarmId,
        )?.memberNamed('worker-1')?.steps.single.toolKey,
        toolKey,
      );

      // Idle checkNow() with no disk changes must short-circuit with no emit.
      watcher.checkNow();
      expect(received, hasLength(1));

      // Finish writing step 2 (still without trailing newline) -> visible immediately.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      transcriptFile.writeAsStringSync(
        step2.substring(15),
        mode: FileMode.append,
      );
      watcher.checkNow();
      expect(received, hasLength(2));
      w1 = received.last.memberNamed('worker-1')!;
      expect(w1.steps, hasLength(1));
      expect(w1.steps.single.detail, 'file body ok');

      // Append newline + step 3 + a new board message.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      transcriptFile.writeAsStringSync('\n$step3\n', mode: FileMode.append);
      boardFile.writeAsStringSync(
        '${jsonEncode({'seq': 2, 'agent': 'worker-1', 'text': '@coordinator [done] finished'})}\n',
        mode: FileMode.append,
      );
      watcher.checkNow();
      expect(received, hasLength(3));
      w1 = received.last.memberNamed('worker-1')!;
      expect(w1.status, SwarmMemberStatus.waiting);
      expect(w1.stepsCount, 2);
      expect(w1.totalTokens, 375);
      expect(w1.steps, hasLength(2));
      expect(w1.steps.last.kind, 'reply');
      expect(received.last.messages, hasLength(2));

      // markStopped transitions immediately without disk change.
      watcher.markStopped('worker-1', const Duration(seconds: 5));
      watcher.checkNow();
      expect(received, hasLength(4));
      expect(
        received.last.memberNamed('worker-1')!.status,
        SwarmMemberStatus.stopped,
      );

      // Truncate/rewrite transcript smaller -> resets accumulator cleanly.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      transcriptFile.writeAsStringSync('$step1\n');
      watcher.updateActiveSince(
        DateTime.now().subtract(const Duration(minutes: 1)),
      );
      watcher.checkNow();
      expect(received, hasLength(5));
      w1 = received.last.memberNamed('worker-1')!;
      expect(w1.stepsCount, 1);
      expect(w1.totalTokens, 125);
    });

    test('summarizeWorkerTranscript compacts long transcripts while keeping exact token totals and recent 120 steps', () {
      final lines = <String>[];
      for (var i = 1; i <= 260; i++) {
        lines.add(
          jsonEncode({
            'step_index': i,
            'type': 'PLANNER_RESPONSE',
            'status': 'DONE',
            'input_tokens': 10,
            'output_tokens': 5,
            'tool_calls': [
              {
                'name': 'read_file',
                'args': {'Path': '"/repo/file_$i.dart"'},
              },
            ],
          }),
        );
        lines.add(
          jsonEncode({
            'step_index': i * 1000,
            'type': 'GENERIC',
            'status': 'DONE',
            'content': 'output $i',
          }),
        );
      }
      final summary = summarizeWorkerTranscript(lines.join('\n'));
      expect(summary.hasTranscript, isTrue);
      expect(summary.isWorking, isTrue);
      expect(summary.stepsCount, 260);
      expect(summary.totalTokens, 260 * 15);
      expect(summary.steps, hasLength(120));
      expect(summary.steps.first.index, 141);
      expect(summary.steps.last.index, 260);
      expect(summary.steps.last.detail, 'output 260');
    });

    test('summarizeWorkerTranscript includes cache_read_tokens and SwarmWatcher emits incremental worker usage', () async {
      SwarmWatcher.clearDiskCache();
      final tmp = await Directory.systemTemp.createTemp('swarm-usage-');
      addTearDown(() => tmp.delete(recursive: true));
      addTearDown(SwarmWatcher.clearDiskCache);

      const swarmId = 'swarm-usage-coord';
      const backendConv = 'swarm-usage-backend';
      final swarmDir = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'swarm'),
      )..createSync(recursive: true);
      final coordLogs = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'logs'),
      )..createSync(recursive: true);
      final backendLogs = Directory(
        p.join(tmp.path, backendConv, '.system_generated', 'logs'),
      )..createSync(recursive: true);

      File(p.join(swarmDir.path, 'members.json')).writeAsStringSync(
        jsonEncode({
          'title': 'Usage Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'model': 'gemini-4-neon-high',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
            'backend': {
              'conversation_id': backendConv,
              'role': 'worker',
              'model': 'gemini-4-carbon-medium',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      File(p.join(swarmDir.path, 'board.jsonl')).writeAsStringSync(
        '${jsonEncode({'seq': 1, 'agent': 'coordinator', 'kind': 'brief', 'text': '@backend build backend'})}\n',
      );
      // Coordinator transcript must never be emitted via onWorkerUsage.
      File(p.join(coordLogs.path, 'transcript.jsonl')).writeAsStringSync(
        '${jsonEncode({'step_index': 1, 'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'created_at': '2026-12-04T08:00:00Z', 'model': 'gemini-4-neon-high', 'input_tokens': 5000, 'cache_read_tokens': 10000, 'output_tokens': 200, 'content': 'Dispatching.'})}\n',
      );
      final backendTranscript = File(
        p.join(backendLogs.path, 'transcript.jsonl'),
      );
      backendTranscript.writeAsStringSync(
        '${jsonEncode({
          'step_index': 1,
          'type': 'PLANNER_RESPONSE',
          'status': 'DONE',
          'created_at': '2026-12-04T08:00:05Z',
          'model': 'gemini-4-carbon-medium',
          'input_tokens': 2000,
          'cache_read_tokens': 30000,
          'output_tokens': 150,
          'tool_calls': [
            {
              'name': 'read_file',
              'args': {'Path': '/p/a.dart'},
            },
          ],
        })}\n',
      );

      final summary = summarizeWorkerTranscript(
        backendTranscript.readAsStringSync(),
      );
      expect(summary.totalTokens, 2000 + 30000 + 150);
      expect(summary.steps.single.cacheReadTokens, 30000);

      final emitted = <SwarmWorkerUsageEvent>[];
      final snapshots = <SwarmSnapshot>[];
      final watcher = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: snapshots.add,
        onWorkerUsage: emitted.addAll,
      )..start();
      addTearDown(watcher.dispose);

      expect(snapshots, hasLength(1));
      expect(
        snapshots.single.memberNamed('backend')!.totalTokens,
        2000 + 30000 + 150,
      );
      expect(emitted, hasLength(1));
      expect(emitted.single.memberName, 'backend');
      expect(emitted.single.conversationId, backendConv);
      expect(emitted.single.brief, '@backend build backend');
      expect(emitted.single.usage.stepIndex, 1);
      expect(emitted.single.usage.inputTokens, 2000);
      expect(emitted.single.usage.cacheReadTokens, 30000);
      expect(emitted.single.usage.outputTokens, 150);

      // Re-polling without new lines or reopening watcher does not re-emit.
      watcher.checkNow();
      expect(emitted, hasLength(1));

      // Appending a second step emits only the new step.
      backendTranscript.writeAsStringSync(
        '${jsonEncode({'step_index': 3, 'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'created_at': '2026-12-04T08:00:20Z', 'model': 'gemini-4-carbon-medium', 'input_tokens': 500, 'cache_read_tokens': 32150, 'output_tokens': 80, 'content': 'Done'})}\n',
        mode: FileMode.append,
      );
      watcher.checkNow();
      expect(emitted, hasLength(2));
      expect(emitted.last.usage.stepIndex, 3);
      expect(emitted.last.usage.cacheReadTokens, 32150);

      // Reopening on warm cache does not re-emit already reported steps.
      watcher.dispose();
      final reopenedEmitted = <SwarmWorkerUsageEvent>[];
      final watcher2 = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: (_) {},
        onWorkerUsage: reopenedEmitted.addAll,
      )..start();
      addTearDown(watcher2.dispose);
      expect(reopenedEmitted, isEmpty);

      // Simulating a cold process restart (cleared cache) with recordUsageSince
      // skips historical steps and emits only steps created at/after cutoff.
      watcher2.dispose();
      SwarmWatcher.clearDiskCache();
      final resumedEmitted = <SwarmWorkerUsageEvent>[];
      final watcher3 = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        recordUsageSince: DateTime.parse('2026-12-04T08:01:00Z'),
        onSnapshot: (_) {},
        onWorkerUsage: resumedEmitted.addAll,
      )..start();
      addTearDown(watcher3.dispose);
      expect(resumedEmitted, isEmpty);

      backendTranscript.writeAsStringSync(
        '${jsonEncode({'step_index': 5, 'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'created_at': '2026-12-04T08:01:05Z', 'model': 'gemini-4-carbon-medium', 'input_tokens': 300, 'cache_read_tokens': 33000, 'output_tokens': 60, 'content': 'Follow-up done'})}\n',
        mode: FileMode.append,
      );
      watcher3.checkNow();
      expect(resumedEmitted, hasLength(1));
      expect(resumedEmitted.single.usage.stepIndex, 5);
      expect(resumedEmitted.single.usage.cacheReadTokens, 33000);
    });

    test('SwarmWatcher.startAsync cold-loads off isolate and reuses cached disk state on reopen', () async {
      final tmp = await Directory.systemTemp.createTemp('swarm-async-test-');
      addTearDown(() => tmp.delete(recursive: true));
      const swarmId = 'swarm-async-coord';
      final swarmDir = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'swarm'),
      )..createSync(recursive: true);
      File(p.join(swarmDir.path, 'members.json')).writeAsStringSync(
        jsonEncode({
          'title': 'Async Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      File(p.join(swarmDir.path, 'board.jsonl')).writeAsStringSync(
        '${jsonEncode({'seq': 1, 'agent': 'coordinator', 'text': '@all ready'})}\n',
      );

      final first = <SwarmSnapshot>[];
      final ready = Completer<void>();
      final watcher1 = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: (snap) {
          first.add(snap);
          if (!ready.isCompleted) ready.complete();
        },
      )..startAsync();
      await ready.future.timeout(const Duration(seconds: 5));
      expect(first, hasLength(1));
      expect(first.single.title, 'Async Swarm');
      expect(first.single.messages, hasLength(1));
      watcher1.dispose();

      // Reopening the same swarm hits the warm disk cache immediately.
      final reopened = <SwarmSnapshot>[];
      final watcher2 = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: reopened.add,
      )..startAsync();
      addTearDown(watcher2.dispose);
      expect(reopened, hasLength(1));
      expect(reopened.single.title, 'Async Swarm');
      expect(reopened.single.messages, hasLength(1));
    });

    test('SwarmWatcher offloads to Isolate.run when rosterNamesChanged resets a non-empty board', () async {
      final tmp = await Directory.systemTemp.createTemp('swarm-roster-iso-');
      addTearDown(() => tmp.delete(recursive: true));
      addTearDown(SwarmWatcher.clearDiskCache);
      const swarmId = 'swarm-roster-iso-coord';
      final swarmDir = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'swarm'),
      )..createSync(recursive: true);
      final membersFile = File(p.join(swarmDir.path, 'members.json'));
      final boardFile = File(p.join(swarmDir.path, 'board.jsonl'));

      membersFile.writeAsStringSync(
        jsonEncode({
          'title': 'Roster Offload Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      boardFile.writeAsStringSync(
        '${jsonEncode({'seq': 1, 'agent': 'coordinator', 'text': '@late-worker please take over'})}\n',
      );

      final received = <SwarmSnapshot>[];
      Completer<void>? nextSnap;
      final watcher = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: (snap) {
          received.add(snap);
          final pending = nextSnap;
          if (pending != null && !pending.isCompleted) {
            pending.complete();
          }
        },
      )..start();
      addTearDown(watcher.dispose);

      expect(received, hasLength(1));
      expect(watcher.isolateOffloadCount, 0);
      expect(received.single.messages.single.mentions, isEmpty);

      // Adding a new roster member changes rosterNames -> boardReader.reset()
      // offloads the full board re-read/re-parse to Isolate.run.
      await Future<void>.delayed(const Duration(milliseconds: 5));
      membersFile.writeAsStringSync(
        jsonEncode({
          'title': 'Roster Offload Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
            'late-worker': {
              'conversation_id': 'conv-late-worker',
              'role': 'worker',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      nextSnap = Completer<void>();
      watcher.checkNow();
      expect(watcher.isolateOffloadCount, 1);
      expect(watcher.isSyncInFlight, isTrue);

      await nextSnap.future.timeout(const Duration(seconds: 5));
      expect(watcher.isSyncInFlight, isFalse);
      expect(received, hasLength(2));
      expect(received.last.memberNamed('late-worker'), isNotNull);
      expect(received.last.messages.single.mentions, ['late-worker']);
    });

    test('SwarmWatcher offloads large unread delta (> 256 KiB), coalesces overlapping polls, and drops results on dispose', () async {
      final tmp = await Directory.systemTemp.createTemp('swarm-delta-iso-');
      addTearDown(() => tmp.delete(recursive: true));
      addTearDown(SwarmWatcher.clearDiskCache);
      const swarmId = 'swarm-delta-iso-coord';
      final swarmDir = Directory(
        p.join(tmp.path, swarmId, '.system_generated', 'swarm'),
      )..createSync(recursive: true);
      final membersFile = File(p.join(swarmDir.path, 'members.json'));
      final boardFile = File(p.join(swarmDir.path, 'board.jsonl'));

      membersFile.writeAsStringSync(
        jsonEncode({
          'title': 'Large Delta Swarm',
          'members': {
            'coordinator': {
              'conversation_id': swarmId,
              'role': 'coordinator',
              'phase': 'RUNNING',
              'wake_mode': 'working',
              'killed': false,
            },
          },
        }),
      );
      boardFile.writeAsStringSync(
        '${jsonEncode({'seq': 1, 'agent': 'coordinator', 'text': 'init'})}\n',
      );

      final received = <SwarmSnapshot>[];
      final watcher = SwarmWatcher(
        brainDir: tmp.path,
        swarmId: swarmId,
        pollInterval: const Duration(hours: 1),
        onSnapshot: received.add,
      )..start();
      addTearDown(watcher.dispose);

      expect(received, hasLength(1));
      expect(watcher.isolateOffloadCount, 0);

      // Append > 256 KiB to board.jsonl so the single-poll delta exceeds the
      // offload threshold.
      final padding = 'x' * 4096;
      final burst = StringBuffer();
      for (var seq = 2; seq <= 70; seq++) {
        burst.writeln(
          jsonEncode({
            'seq': seq,
            'agent': 'coordinator',
            'text': '$seq:$padding',
          }),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
      boardFile.writeAsStringSync('$burst', mode: FileMode.append);
      watcher.checkNow();
      expect(watcher.isolateOffloadCount, 1);
      expect(watcher.isSyncInFlight, isTrue);

      // Trigger an overlapping checkNow() with another appended message while
      // the first isolate is in flight: must coalesce without spawning a second
      // concurrent isolate, then pick up seq 71 once the first isolate returns.
      boardFile.writeAsStringSync(
        '${jsonEncode({'seq': 71, 'agent': 'coordinator', 'text': 'tail-while-inflight'})}\n',
        mode: FileMode.append,
      );
      watcher.checkNow();
      expect(watcher.isolateOffloadCount, 1);

      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((received.last.headSeq < 71 || watcher.isSyncInFlight) &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(received.last.headSeq, 71);
      expect(received.last.messages, hasLength(71));
      expect(received.last.messages.last.text, 'tail-while-inflight');

      // Dispose while a second large-delta offload is in flight: stale result
      // must be dropped with zero onSnapshot callbacks after dispose.
      final burst2 = StringBuffer();
      for (var seq = 72; seq <= 140; seq++) {
        burst2.writeln(
          jsonEncode({
            'seq': seq,
            'agent': 'coordinator',
            'text': '$seq:$padding',
          }),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
      boardFile.writeAsStringSync('$burst2', mode: FileMode.append);
      final countBeforeDispose = received.length;
      watcher.checkNow();
      expect(watcher.isSyncInFlight, isTrue);
      watcher.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(received.length, countBeforeDispose);
    });

    test('parses thinking + batched tool_calls 1-to-1', () {
      final jsonl = [
        jsonEncode({
          'step_index': 2,
          'type': 'PLANNER_RESPONSE',
          'status': 'DONE',
          'model': 'gemini-4-neon-high',
          'input_tokens': 1000,
          'output_tokens': 200,
          'thinking': '先读取 swarm_model.dart，再运行相关测试。',
          'tool_calls': [
            {
              'name': 'read_file',
              'args': {
                'Path': '"/Users/me/lib/swarm/swarm_model.dart"',
                'StartLine': '1',
                'EndLine': '800',
              },
            },
            {
              'name': 'run_command',
              'args': {
                'CommandLine':
                    '"flutter test test/swarm/swarm_model_test.dart"',
                'toolSummary': '"Run swarm tests"',
              },
            },
          ],
        }),
        jsonEncode({
          'step_index': 3,
          'type': 'GENERIC',
          'status': 'DONE',
          'content': 'Created At: 2026-11-28\nShowing lines 1-800',
        }),
        jsonEncode({
          'step_index': 4,
          'type': 'GENERIC',
          'status': 'DONE',
          'content': 'Created At: 2026-11-28\nAll tests passed!',
        }),
      ].join('\n');

      final steps = parseWorkerTranscriptSteps(jsonl);
      expect(steps, hasLength(3));
      expect(steps[0].kind, 'thought');
      expect(steps[0].detail, contains('先读取 swarm_model.dart'));
      expect(steps[1].kind, 'tool');
      expect(steps[1].toolName, 'read_file');
      expect(steps[1].path, '/Users/me/lib/swarm/swarm_model.dart');
      expect(steps[1].target, 'swarm_model.dart');
      expect(steps[1].range, 'L1-800');
      expect(steps[1].detail, 'Showing lines 1-800');
      expect(steps[2].kind, 'tool');
      expect(steps[2].toolName, 'run_command');
      expect(steps[2].target, 'flutter test test/swarm/swarm_model_test.dart');
      expect(steps[2].detail, 'All tests passed!');

      // Stale transcripts (written before current agy process started) are not
      // reported as zombie working.
      final staleSummary = summarizeWorkerTranscript(jsonl, stale: true);
      expect(staleSummary.isWorking, isFalse);
      expect(staleSummary.stale, isTrue);

      // User stop override transitions working -> stopped immediately.
      final stoppedSnap = buildSwarmSnapshot(
        swarmId: 's2',
        membersJson: jsonEncode({
          'title': 'Audit',
          'members': {
            'model-auditor': {
              'conversation_id': 'c1',
              'role': 'worker',
              'wake_mode': 'working',
            },
          },
        }),
        boardJsonl: '',
        transcripts: {'c1': summarizeWorkerTranscript(jsonl)},
        stoppedMembers: const {'model-auditor'},
      )!;
      expect(stoppedSnap.members.single.status, SwarmMemberStatus.stopped);
    });
  });
}
