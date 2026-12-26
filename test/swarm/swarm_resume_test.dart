import 'package:bao_remote/acp.dart';
import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/kernel/transcript.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kernel_test.dart' show FakeCli;

const _members = [
  SwarmMember(
    name: 'coordinator',
    conversationId: 'agy-swarm-2',
    role: SwarmMemberRole.coordinator,
    status: SwarmMemberStatus.waiting,
  ),
  SwarmMember(
    name: 'worker-a',
    conversationId: '22222222-2222-2222-2222-222222222222',
    role: SwarmMemberRole.worker,
    status: SwarmMemberStatus.waiting,
  ),
];

SwarmSnapshot _snapshot(
  List<SwarmMessage> messages, {
  String swarmId = 'agy-swarm-2',
  String title = 'Resumed Swarm',
}) => SwarmSnapshot(
  swarmId: swarmId,
  title: title,
  members: _members,
  messages: messages,
);

SwarmMessage _brief(DateTime at) => SwarmMessage(
  seq: 1,
  agent: 'coordinator',
  kind: 'brief',
  text: '@worker-a ship it',
  timestamp: at,
  mentions: const ['worker-a'],
);

SwarmMessage _post(int seq, String text, DateTime at) => SwarmMessage(
  seq: seq,
  agent: 'worker-a',
  text: '@coordinator $text',
  timestamp: at,
  mentions: const ['coordinator'],
);

void main() {
  test('resumed session without restored swarm treats first live swarm_update '
      'as history and only emits subsequent posts', () async {
    final old = DateTime.utc(2026, 12, 25, 10);
    final initial = _snapshot([
      _brief(old),
      _post(2, 'Historical reply', old.add(const Duration(minutes: 1))),
    ]);
    final updated = _snapshot([
      ...initial.messages,
      _post(3, 'New live reply', old.add(const Duration(minutes: 2))),
    ]);

    final cli = FakeCli();
    final session = SessionRecord(
      id: 'claude-sess-2',
      title: 'Swarm',
      updatedAt: DateTime.utc(2026),
      cwd: '/tmp/app',
      path: '/tmp/app/claude-sess-2.jsonl',
    );
    final kernel = ClaudeCodeKernel(
      MockKernels.claudeCode,
      KernelContext(cwd: '/tmp/app', resume: session),
      start: (_) async => cli,
      readHistory: (_) async => const [],
    );
    addTearDown(kernel.dispose);
    final transcript = Transcript();
    kernel.events.listen(transcript.apply);
    kernel.prepare();
    await pumpEventQueue();

    cli.push({
      'type': 'system',
      'subtype': 'swarm_update',
      'swarm': initial.toJson(),
    });
    await pumpEventQueue();

    List<UserMessageItem> agentBubbles() => [
      for (var i = 0; i < transcript.length; i++)
        if (transcript.itemAt(i) case final UserMessageItem msg
            when msg.fromAgent != null)
          msg,
    ];
    expect(agentBubbles(), isEmpty);
    expect(transcript.swarm?.title, 'Resumed Swarm');

    cli.push({
      'type': 'system',
      'subtype': 'swarm_update',
      'swarm': updated.toJson(),
    });
    await pumpEventQueue();

    expect(agentBubbles().map((m) => m.text).toList(), [
      '@coordinator New live reply',
    ]);
  });

  test(
    'resumed session that already sent a turn suppresses only posts older '
    'than the first turn, leaving a fresh reply and a new swarm live',
    () async {
      final old = DateTime.now().toUtc().subtract(const Duration(hours: 1));
      final fresh = DateTime.now().toUtc().add(const Duration(seconds: 1));
      final historical = _snapshot([
        _brief(old),
        _post(2, 'Old reply', old.add(const Duration(seconds: 10))),
      ]);
      final withFresh = _snapshot([
        ...historical.messages,
        _post(3, 'Fresh reply', fresh),
      ]);

      final cli = FakeCli();
      final kernel = ClaudeCodeKernel(
        MockKernels.claudeCode,
        KernelContext(
          cwd: '/tmp/app',
          resume: SessionRecord(
            id: 'claude-sess-3',
            title: 'Swarm',
            updatedAt: DateTime.utc(2026),
            cwd: '/tmp/app',
          ),
        ),
        start: (_) async => cli,
        readHistory: (_) async => const [],
      );
      addTearDown(kernel.dispose);
      final transcript = Transcript();
      kernel.events.listen(transcript.apply);
      kernel.prepare();
      await pumpEventQueue();
      kernel.send(const KernelTurn(id: 'u1', text: 'continue'));
      await pumpEventQueue();

      cli.push({
        'type': 'system',
        'subtype': 'swarm_update',
        'swarm': withFresh.toJson(),
      });
      await pumpEventQueue();
      List<UserMessageItem> agentBubbles() => [
        for (var i = 0; i < transcript.length; i++)
          if (transcript.itemAt(i) case final UserMessageItem msg
              when msg.fromAgent != null)
            msg,
      ];
      expect(agentBubbles().map((m) => m.text).toList(), [
        '@coordinator Fresh reply',
      ]);

      // A swarm started after resuming has no messages older than the turn:
      // all of its posts show live.
      final cli2 = FakeCli();
      final kernel2 = ClaudeCodeKernel(
        MockKernels.claudeCode,
        KernelContext(
          cwd: '/tmp/app',
          resume: SessionRecord(
            id: 'claude-sess-4',
            title: 'Swarm',
            updatedAt: DateTime.utc(2026),
            cwd: '/tmp/app',
          ),
        ),
        start: (_) async => cli2,
        readHistory: (_) async => const [],
      );
      addTearDown(kernel2.dispose);
      final transcript2 = Transcript();
      kernel2.events.listen(transcript2.apply);
      kernel2.prepare();
      await pumpEventQueue();
      kernel2.send(const KernelTurn(id: 'u1', text: 'start swarm'));
      await pumpEventQueue();
      cli2.push({
        'type': 'system',
        'subtype': 'swarm_update',
        'swarm': _snapshot(
          [
            _brief(fresh),
            _post(2, 'Started now', fresh.add(const Duration(seconds: 1))),
          ],
          swarmId: 'agy-swarm-new',
          title: 'New Swarm',
        ).toJson(),
      });
      await pumpEventQueue();
      final bubbles2 = [
        for (var i = 0; i < transcript2.length; i++)
          if (transcript2.itemAt(i) case final UserMessageItem msg
              when msg.fromAgent != null)
            msg.text,
      ];
      expect(bubbles2, ['@coordinator Started now']);
    },
  );
}
