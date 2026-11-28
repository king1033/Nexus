import 'dart:convert';
import 'dart:io';

import 'package:baocode/extensions/window/json_state_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory directory;
  late String path;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('json_state_store');
    path = p.join(directory.path, 'debug.json');
  });
  tearDown(() => directory.delete(recursive: true));

  test(
    'overlapping saves replace the file with one complete snapshot',
    () async {
      final snapshots = [
        for (var i = 0; i < 8; i++) jsonEncode({'id': i, 'data': '$i' * 4096}),
      ];
      await writeAtomically(path, '{}');
      await Future.wait([
        for (final snapshot in snapshots) writeAtomically(path, snapshot),
      ]);
      expect(await File(path).readAsString(), isIn(snapshots));
      expect(await directory.list().map((entry) => entry.path).toList(), [
        path,
      ]);
    },
  );

  test(
    'a rejected replacement leaves the destination and cleans staging',
    () async {
      await Directory(path).create();
      final marker = File(p.join(path, 'keep.txt'));
      await marker.writeAsString('keep');

      await expectLater(
        writeAtomically(path, '{}'),
        throwsA(isA<FileSystemException>()),
      );

      expect(await marker.readAsString(), 'keep');
      expect(await directory.list().map((entry) => entry.path).toList(), [
        path,
      ]);
    },
  );
}
