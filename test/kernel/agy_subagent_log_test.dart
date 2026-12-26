import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/src/acp/agy_subagent_log.dart';
import 'package:bao_remote/src/acp/swarm_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const child = '12345678-0000-0000-0000-000000000001';
  late Directory brain;
  late File log;

  setUp(() async {
    brain = await Directory.systemTemp.createTemp('agy-child-log');
    addTearDown(() => brain.delete(recursive: true));
    log = File('${brain.path}/$child/.system_generated/logs/transcript.jsonl');
    await log.parent.create(recursive: true);
  });

  test('a redirected child transcript cannot supply steps to another card', () async {
    final other = File('${brain.path}/different.jsonl');
    await other.writeAsString(
      '${jsonEncode({'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'content': 'other session'})}\n',
    );
    try {
      await Link(log.path).create(other.path);
    } on FileSystemException {
      markTestSkipped('This account cannot create links');
      return;
    }
    final frames = <List<SwarmWorkerStep>>[];
    final watch = AgySubagentLog(brain.path, child, (steps, _) {
      frames.add(steps);
    }, () {});
    addTearDown(watch.dispose);
    watch.start();
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(frames, isEmpty);
  });

  test(
    'a partial JSON frame waits for completion and a disposed watch is silent',
    () async {
      final row = jsonEncode({
        'type': 'PLANNER_RESPONSE',
        'status': 'RUNNING',
        'content': 'child reply',
      });
      final split = row.length ~/ 2;
      await log.writeAsString(row.substring(0, split));
      final arrived = Completer<List<SwarmWorkerStep>>();
      var frames = 0;
      final watch = AgySubagentLog(brain.path, child, (steps, _) {
        if (++frames == 1) arrived.complete(steps);
      }, () {});
      addTearDown(watch.dispose);
      watch.start();
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(arrived.isCompleted, isFalse);
      await log.writeAsString(
        '${row.substring(split)}\n',
        mode: FileMode.append,
      );
      expect(
        (await arrived.future.timeout(const Duration(seconds: 5)))
            .single
            .detail,
        'child reply',
      );
      watch.dispose();
      await log.writeAsString('$row\n', mode: FileMode.append);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(frames, 1);
    },
  );
}
