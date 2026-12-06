import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:bao_remote/src/acp/agy_task_output.dart';
import 'package:flutter_test/flutter_test.dart';

const session = '12345678-0000-0000-0000-000000000001';
const otherSession = '12345678-0000-0000-0000-000000000002';

void main() {
  late Directory brain;
  late File log;

  setUp(() async {
    brain = await Directory.systemTemp.createTemp('agy-task-output');
    addTearDown(() => brain.delete(recursive: true));
    log = File('${brain.path}/$session/.system_generated/tasks/task-1.log');
    await log.parent.create(recursive: true);
  });

  test('only bounded plain text from a canonical task log is read', () async {
    final read = agyTaskOutputReader(brain.path, session, '$session/task-1')!;
    expect(await read(), isNull);
    await log.writeAsString(
      'old text\n${'旧' * (40 * 1024)}\n\x1b[31m新\x1b[0m\r\nline\x00\n',
    );
    final output = (await read())!;
    expect(utf8.encode(output).length, lessThanOrEqualTo(32 * 1024));
    expect(output, '新\nline\n');
    await log.writeAsString('rewritten\n');
    expect(await read(), 'rewritten\n');
    await log.writeAsString('你' * (32 * 1024));
    final longLine = (await read())!;
    expect(longLine, isNotEmpty);
    expect(longLine.replaceAll('你', ''), isEmpty);
    expect(utf8.encode(longLine).length, lessThanOrEqualTo(32 * 1024));
    expect(
      agyTaskOutputReader(brain.path, session, '$otherSession/task-1'),
      isNull,
    );
    expect(agyTaskOutputReader(brain.path, session, '../task-1'), isNull);
  });

  test('a task log link to another session is ignored', () async {
    final other = File(
      '${brain.path}/$otherSession/.system_generated/tasks/task-1.log',
    );
    await other.parent.create(recursive: true);
    await other.writeAsString('another session');
    try {
      await Link(log.path).create(other.path);
    } on FileSystemException {
      markTestSkipped('This account cannot create links');
      return;
    }
    expect(await agyTaskOutputReader(brain.path, session, 'task-1')!(), isNull);
  });

  test(
    'completion waits for an in-flight snapshot then performs one final read',
    () async {
      final first = Completer<String?>();
      final finalRead = Completer<String?>();
      final emitted = <String>[];
      var reads = 0;
      final watch = AgyTaskOutputWatch(
        () => ++reads == 1 ? first.future : finalRead.future,
        emitted.add,
      );
      addTearDown(watch.dispose);
      watch.start();
      final finished = watch.finish();
      expect(reads, 1);
      first.complete('early');
      finalRead.complete('final');
      await finished;
      expect(reads, 2);
      expect(emitted, ['early', 'final']);
    },
  );

  test(
    'a disconnected watch ignores a late read and does not read again',
    () async {
      final slow = Completer<String?>();
      final emitted = <String>[];
      var reads = 0;
      final watch = AgyTaskOutputWatch(() {
        reads++;
        return slow.future;
      }, emitted.add)..start();
      watch.dispose();
      slow.complete('late');
      await watch.finish();
      expect(reads, 1);
      expect(emitted, isEmpty);
    },
  );
}
