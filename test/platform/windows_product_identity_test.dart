@TestOn('windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:baocode/platform/data_dir.dart';
import 'package:baocode/window/code_args.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('Nexus ignores the BaoCode data variable and pointer', () {
    final root = Directory.systemTemp.createTempSync('nexus-identity-');
    addTearDown(() => root.deleteSync(recursive: true));
    final old = Directory(p.join(root.path, 'baocode'))..createSync();
    final next = Directory(p.join(root.path, 'custom'))..createSync();
    final oldPointer = File(p.join(root.path, '.baocode', 'config-dir.json'));
    oldPointer.parent.createSync();
    oldPointer.writeAsStringSync(jsonEncode({'dataDir': old.path}));
    final environment = {'APPDATA': root.path, 'BAOCODE_DATA_DIR': old.path};

    final fallback = resolveDataDirectory(
      environment: environment,
      home: root.path,
    );
    expect(fallback.source, DataDirectorySource.defaultLocation);
    expect(fallback.path, p.join(root.path, 'nexus'));
    expect(
      fallback.pointerFile,
      p.join(root.path, '.nexus', 'config-dir.json'),
    );

    final override = resolveDataDirectory(
      environment: {...environment, 'NEXUS_DATA_DIR': next.path},
      home: root.path,
    );
    expect(override.source, DataDirectorySource.environment);
    expect(override.path, next.path);
  });

  test('the uninstaller checks the runner’s single-instance mutex', () {
    final runner = File('windows/runner/main.cpp').readAsStringSync();
    final installer = File('tool/baocode.iss').readAsStringSync();
    final mutex = RegExp(r'kSingleInstanceMutex\[\]\s*=\s*L"([^"]+)"')
        .firstMatch(runner)
        ?.group(1)
        ?.replaceAll(r'\\', '\\');

    expect(mutex, isNotNull);
    expect(installer, contains("CheckForMutexes('$mutex')"));
  });

  test('Nexus handles its own file links only', () {
    expect(FileLink.parse('nexus://file/C:/work/test.dart:3'), isNotNull);
    expect(FileLink.parse('baocode://file/C:/work/test.dart:3'), isNull);
  });
}
