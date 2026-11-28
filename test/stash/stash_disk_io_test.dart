import 'dart:async';
import 'dart:io';

import 'package:baocode/stash/stash_disk_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('stash_disk'));
  tearDown(() => root.deleteSync(recursive: true));

  test('writes of one stash at once leave the last asked for, whole', () async {
    final disk = FileStashDisk(root.path);
    // Long enough that the writes would overlap.
    final texts = [for (var i = 0; i < 12; i++) '$i ${'x' * 200000}'];
    await Future.wait([for (final text in texts) disk.write(7, text)]);
    expect(await disk.read(7), texts.last);
    // No temporary file left behind.
    expect(root.listSync().map((entity) => p.basename(entity.path)), ['7.md']);
  });

  test('two disks can replace the same stash concurrently', () async {
    final one = FileStashDisk(root.path);
    final two = FileStashDisk(root.path);
    final a = 'a' * 300000;
    final b = 'b' * 300000;
    await one.write(3, 'original');
    for (var round = 0; round < (Platform.isWindows ? 150 : 1); round++) {
      await Future.wait([one.write(3, a), two.write(3, b)]);
      expect(await one.read(3), anyOf(a, b), reason: 'round $round');
    }
    expect(root.listSync().map((entity) => p.basename(entity.path)), ['3.md']);
  });

  test('a write that fails leaves the next one to go on', () async {
    final disk = FileStashDisk(root.path);
    // A folder where the file goes: the move in place fails.
    Directory(p.join(root.path, '5.md')).createSync();
    await expectLater(
      disk.write(5, 'first'),
      throwsA(isA<FileSystemException>()),
    );
    expect(
      root.listSync().where((entity) => entity.path.endsWith('.tmp')),
      isEmpty,
    );
    Directory(p.join(root.path, '5.md')).deleteSync();
    await disk.write(5, 'second');
    expect(await disk.read(5), 'second');
  });

  group('changes', () {
    late StreamController<FileSystemEvent> events;
    late FileStashDisk disk;
    late StreamSubscription<void> subscription;
    late int told;
    late String source;
    late Future<File> Function(File, String)? replace;

    setUp(() async {
      events = StreamController<FileSystemEvent>();
      replace = null;
      disk = FileStashDisk(root.path, (_) => events.stream, (file, path) {
        source = file.path;
        return replace?.call(file, path) ?? file.rename(path);
      });
      told = 0;
      subscription = disk.changes.listen((_) => told++);
      await pumpEventQueue();
    });

    tearDown(() async {
      await subscription.cancel();
      await events.close();
    });

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 400));

    String at(String name) => p.join(root.path, name);

    test("another's file moved in place (an agent's write on Windows) is "
        'told of', () async {
      events.add(FileSystemMoveEvent(at('2.md.tmp.42.1'), false, at('2.md')));
      await settle();
      expect(told, 1);
    });

    test('its own write moved in place is not, and the next of '
        "another's is", () async {
      await disk.write(4, 'mine');
      events.add(FileSystemMoveEvent(source, false, at('4.md')));
      await settle();
      expect(told, 0);
      events.add(FileSystemModifyEvent(at('4.md'), false, true));
      await settle();
      expect(told, 1);
    });

    test('a busy target retries without hiding a peer move', () async {
      final target = File(at('4.md'))..writeAsStringSync('old');
      final attempted = <String>[];
      replace = (file, path) async {
        attempted.add(file.path);
        if (attempted.length == 1) {
          events.add(FileSystemMoveEvent(at('peer.tmp'), false, path));
          await pumpEventQueue();
          throw FileSystemException(
            'Access denied',
            path,
            const OSError('', 5),
          );
        }
        return file.rename(path);
      };

      await disk.write(4, 'new');
      events.add(FileSystemMoveEvent(source, false, target.path));
      await settle();
      expect(attempted, [source, source]);
      expect(told, 1);
      expect(target.readAsStringSync(), 'new');
      expect(root.listSync().map((entity) => p.basename(entity.path)), [
        '4.md',
      ]);
    }, skip: !Platform.isWindows);

    test(
      'a persistent denial preserves the old note and notifies peer changes',
      () async {
        final target = File(at('4.md'))..writeAsStringSync('old');
        final failure = FileSystemException(
          'Access denied',
          target.path,
          const OSError('', 5),
        );
        var attempts = 0;
        replace = (file, path) async {
          attempts++;
          throw failure;
        };

        await expectLater(disk.write(4, 'not saved'), throwsA(same(failure)));
        expect(attempts, Platform.isWindows ? 6 : 1);
        expect(target.readAsStringSync(), 'old');
        expect(root.listSync().map((entity) => p.basename(entity.path)), [
          '4.md',
        ]);
        events.add(FileSystemModifyEvent(target.path, false, true));
        await settle();
        expect(told, 1);

        replace = null;
        await disk.write(4, 'next');
        expect(target.readAsStringSync(), 'next');
      },
    );

    test('an unrelated rename error is not retried', () async {
      var attempts = 0;
      final failure = FileSystemException(
        'Invalid name',
        at('4.md'),
        const OSError('', 123),
      );
      replace = (file, path) async {
        attempts++;
        throw failure;
      };
      await expectLater(disk.write(4, 'not saved'), throwsA(same(failure)));
      expect(attempts, 1);
      expect(root.listSync(), isEmpty);
    });

    test('other files are not', () async {
      events
        ..add(FileSystemCreateEvent(at('.stash.json'), false))
        ..add(FileSystemMoveEvent(at('a.tmp'), false, at('notes.txt')));
      await settle();
      expect(told, 0);
    });
  });
}
