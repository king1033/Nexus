import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/src/acp/agy_background_log.dart';
import 'package:flutter_test/flutter_test.dart';

const session = '12345678-0000-0000-0000-000000000001';
const command = 'fixture command';
final planner =
    '${jsonEncode({
      'type': 'PLANNER_RESPONSE',
      'tool_calls': [
        {
          'name': 'run_command',
          'args': {'CommandLine': jsonEncode(command)},
        },
      ],
    })}\n';

String running(String task) =>
    '${jsonEncode({'type': 'GENERIC', 'status': 'RUNNING', 'content': 'Tool is running as a background task with task id: $session/$task'})}\n';

void main() {
  late AgyBackgroundLog reader;
  late File log;

  setUp(() async {
    final brain = await Directory.systemTemp.createTemp('agy-background-log');
    addTearDown(() => brain.delete(recursive: true));
    reader = AgyBackgroundLog(brain.path, session);
    log = File(
      '${brain.path}/$session/.system_generated/logs/transcript.jsonl',
    );
    await log.parent.create(recursive: true);
  });

  Future<void> append(String text) =>
      log.writeAsString(text, mode: FileMode.append);

  test('the first log created during the prompt can report a task', () async {
    await reader.start();
    expect(await reader.poll(), isEmpty);
    await append(planner + running('new'));
    expect(await reader.poll(), [(command: command, task: '$session/new')]);
  });

  test(
    'finishing a planner line started before the baseline is ignored',
    () async {
      await append(planner.substring(0, 20));
      await reader.start();
      await append(planner.substring(20) + running('stale'));
      expect(await reader.poll(), isEmpty);
      await append(planner + running('new'));
      expect(await reader.poll(), [(command: command, task: '$session/new')]);
    },
  );

  for (final truncate in [true, false]) {
    test(
      '${truncate ? 'truncation' : 'rewrite'} discards the old planner pairing',
      () async {
        await append(
          '${jsonEncode({'type': 'old', 'content': 'baseline' * 80})}\n',
        );
        await reader.start();
        await append(planner);
        expect(await reader.poll(), isEmpty);
        final padding = truncate
            ? ''
            : '${jsonEncode({'type': 'other', 'content': 'replacement' * 100})}\n';
        await log.writeAsString(padding + planner + running('replacement'));
        expect(await reader.poll(), isEmpty);
        await append(running('unpaired') + planner + running('fresh'));
        expect(await reader.poll(), [
          (command: command, task: '$session/fresh'),
        ]);
      },
    );
  }

  test('ACP reports accept short and session-qualified IDs only', () {
    const prefix = 'Tool is running as a background task with task id:';
    expect(
      agyBackgroundTaskId('background task with task id: task-1', session),
      'task-1',
    );
    expect(
      agyBackgroundTaskId('$prefix $session/task-2\nExtra text', session),
      '$session/task-2',
    );
    expect(agyBackgroundTaskId('$prefix other/task-2', session), isNull);
    expect(agyBackgroundTaskId('$prefix $session/..', session), isNull);
  });
}
