import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baocode/diagnostics/app_event_watch.dart';
import 'package:baocode/diagnostics/diagnostics_bundle.dart';
import 'package:baocode/platform/error_log.dart';
import 'package:baocode/platform/event_log.dart';
import 'package:baocode/update/version.dart';

void main() {
  late Directory folder;
  final time = DateTime(2026, 10, 16, 12, 33, 19);
  const nativeExit =
      '2026-10-16T12:34:00.123 [exit] crashed: SIGSEGV at libapp.so+0x10\n';
  final opened = <EventLog>[];
  setUp(() => folder = Directory.systemTemp.createTempSync('event_log'));
  tearDown(() {
    for (final log in opened) {
      log.close();
    }
    opened.clear();
    EventLog.current = null;
    folder.deleteSync(recursive: true);
  });

  EventLog log({
    int maxBytes = 1024 * 1024,
    String directory = 'logs',
    DateTime? at,
    String? Function(DateTime)? crashSince,
  }) {
    final events = EventLog(
      '${folder.path}/$directory',
      maxBytes: maxBytes,
      clock: () => at ?? time,
      crashSince: crashSince,
    );
    opened.add(events);
    return events;
  }

  test('a run starts with the version and the system, each event timed '
      'under its category', () {
    final events = log()
      ..record('window', '-> showStash')
      ..record('theme', 'Dark+ (dark)');

    final lines = File(events.path).readAsLinesSync();
    expect(
      lines.first,
      startsWith(
        '--- BaoCode $appVersionString · ${Platform.operatingSystem} ',
      ),
    );
    expect(lines.first, endsWith('pid $pid ---'));
    expect(lines.skip(1), [
      '2026-10-16T12:33:19.000 [window] -> showStash',
      '2026-10-16T12:33:19.000 [theme] Dark+ (dark)',
    ]);
  });

  test('a run goes on after the last one in the same file', () {
    log()
      ..record('app', 'first run')
      ..close();
    final next = log()..record('app', 'second run');

    final text = File(next.path).readAsStringSync();
    expect(RegExp('--- BaoCode').allMatches(text), hasLength(2));
    expect(text.indexOf('first run'), lessThan(text.indexOf('second run')));
  });

  test('past its size the file moves aside and a new one keeps the latest', () {
    final events = log(maxBytes: 300);
    for (var i = 0; i < 12; i++) {
      events.record('views', 'event number $i');
    }

    final current = File(events.path).readAsStringSync();
    final previous = File(events.previousPath).readAsStringSync();
    expect(current, contains('event number 11'));
    expect(previous, isNot(contains('event number 11')));
    expect(File(events.path).lengthSync(), lessThanOrEqualTo(300));
    expect(File(events.previousPath).lengthSync(), lessThanOrEqualTo(300));
    // Both are uploaded with the diagnostics.
    expect(listDiagnosticsLogs('${folder.path}/logs').map((log) => log.name), [
      'events.1.log',
      'events.log',
    ]);
  });

  test('a run that said how it ended: nothing said of it next time', () {
    log()
      ..record('app', 'started')
      ..record(EventLog.exitCategory, 'quit')
      ..close();
    final next = log()..record('app', 'started');

    final text = File(next.path).readAsStringSync();
    expect(text, isNot(contains('the run before')));
  });

  test('a run that ended without a word: the next says so, as it starts', () {
    log()
      ..record('app', 'started')
      ..close();
    final next = log()..record('app', 'started again');

    final lines = File(next.path).readAsLinesSync();
    final second = lines.lastIndexWhere((line) => line.startsWith('--- '));
    expect(
      lines[second + 1],
      '2026-10-16T12:33:19.000 [app] the run before (pid $pid) ended '
      'without saying how, after 2026-10-16T12:33:19.000: killed '
      '(kill -9, out of memory), a crash, or the system going down',
    );
    expect(lines[second + 2], endsWith('[app] started again'));
  });

  test("with the crash report the system kept, where there is one", () {
    log()
      ..record('app', 'started')
      ..close();
    DateTime? asked;
    final next = log(
      at: DateTime(2026, 10, 16, 12, 40),
      crashSince: (since) {
        asked = since;
        return 'BaoCode-2026-10-16-123320.ips: EXC_BAD_ACCESS (SIGSEGV)';
      },
    )..record('app', 'started again');

    expect(asked, time);
    expect(
      File(next.path).readAsStringSync(),
      contains(
        'ended without saying how, after 2026-10-16T12:33:19.000: crash '
        'report BaoCode-2026-10-16-123320.ips: EXC_BAD_ACCESS (SIGSEGV)\n',
      ),
    );
  });

  test('a line the native side wrote counts as how the run ended', () {
    final events = log()..record('app', 'started');
    final file = File(events.path);
    file.writeAsStringSync(nativeExit, mode: FileMode.append);
    events.close();
    log().record('app', 'started again');

    expect(file.readAsStringSync(), isNot(contains('the run before')));
  });

  test('a later Dart write preserves an external append on Windows', () {
    final events = log()..record('app', 'started');
    final file = File(events.path);
    final before = file.readAsStringSync();
    file.writeAsStringSync(nativeExit, mode: FileMode.append);
    events.record('app', 'late event');

    expect(
      file.readAsStringSync(),
      '$before$nativeExit${time.toIso8601String()} [app] late event\n',
    );
    events.close();
    log().record('app', 'started again');
    expect(file.readAsStringSync(), isNot(contains('the run before')));
  }, skip: !Platform.isWindows);

  test('rotation counts an external Windows append and keeps its exit', () {
    final sizing = log(directory: 'sizing')..record('app', 'started');
    final last = '${time.toIso8601String()} [app] late event\n';
    final events = log(
      maxBytes: File(sizing.path).lengthSync() + utf8.encode(last).length,
    )..record('app', 'started');
    final file = File(events.path);
    file.writeAsStringSync(nativeExit, mode: FileMode.append);
    events.record('app', 'late event');

    expect(file.readAsStringSync(), last);
    expect(File(events.previousPath).readAsStringSync(), endsWith(nativeExit));
    events.close();
    log().record('app', 'started again');
    expect(file.readAsStringSync(), isNot(contains('the run before')));
  }, skip: !Platform.isWindows);

  test('an archived exit is ignored after the next run header', () {
    final first = log()
      ..record('app', 'first run')
      ..record(EventLog.exitCategory, 'quit')
      ..close();
    final second = log(maxBytes: File(first.path).lengthSync())
      ..record('app', 'second run')
      ..close();
    expect(
      File(second.previousPath).readAsStringSync(),
      contains('[exit] quit'),
    );
    expect(File(second.path).readAsStringSync(), startsWith('--- BaoCode'));

    final third = log()..record('app', 'third run');
    expect(File(third.path).readAsStringSync(), contains('the run before'));
  });

  test('a first run says nothing of one before', () {
    final events = log()..record('app', 'started');
    expect(
      File(events.path).readAsStringSync(),
      isNot(contains('the run before')),
    );
  });

  test('an error written to errors.log shows on the timeline too', () {
    final events = EventLog.current = log();
    ErrorLog('${folder.path}/logs')
        .record(StateError('no view\nmore detail'), null, source: 'uncaught');

    expect(
      File(events.path).readAsStringSync(),
      contains('[error] [uncaught] Bad state: no view\n'),
    );
  });

  test('without an event log, nothing is written', () {
    appEvent('app', 'nowhere');
    expect(Directory('${folder.path}/logs').existsSync(), isFalse);
  });

  test('flush and close before the first event do not create the log', () {
    final events = log();
    events.flush();
    events.close();
    expect(File(events.path).existsSync(), isFalse);
  });

  test(
    'close releases the handle and the next event appends without a header',
    () {
      final events = log()..record('app', 'before close');
      events.close();
      events.flush();
      events.close();
      events.record('app', 'after reopen');
      events.flush();

      final text = File(events.path).readAsStringSync();
      expect(RegExp('--- BaoCode').allMatches(text), hasLength(1));
      expect(
        text,
        endsWith(
          '[app] before close\n${time.toIso8601String()} '
          '[app] after reopen\n',
        ),
      );
    },
  );

  test('a non-writable log directory is retried at the next event', () {
    final events = log();
    final blocker = File(events.directory)..writeAsStringSync('not a folder');
    expect(() => events.record('app', 'not written'), returnsNormally);
    blocker.deleteSync();
    events.record('app', 'after recovery');

    final text = File(events.path).readAsStringSync();
    expect(text, contains('[app] after recovery\n'));
    expect(text, isNot(contains('not written')));
  });

  test('rotation counts UTF-8 bytes rather than UTF-16 code units', () {
    const first = 'first event';
    const last = '中文事件日志内容';
    final sizing = log(directory: 'sizing')..record('app', first);
    final prefixBytes = File(sizing.path).lengthSync();
    final lastBytes = utf8.encode('${time.toIso8601String()} [app] $last\n');
    final limit = prefixBytes + lastBytes.length - 1;
    final events = log(maxBytes: limit)
      ..record('app', first)
      ..record('app', last);

    expect(File(events.previousPath).lengthSync(), prefixBytes);
    expect(File(events.path).readAsBytesSync(), lastBytes);
  });

  testWidgets('the views are told as drawn: their size and what their last '
      'frame painted', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text('drawn'),
      ),
    );

    final states = appViewStates();
    final size = tester.view.physicalSize;
    expect(
      states,
      startsWith(
        'view ${tester.view.viewId} '
        '${size.width.round()}x${size.height.round()}'
        '@${tester.view.devicePixelRatio} laid out',
      ),
    );
    expect(states, isNot(contains('not drawn')));
    expect(states, matches(RegExp(r', [1-9]\d* pictures; frames on')));
  });
}
