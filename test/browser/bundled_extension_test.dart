import 'dart:io';

import 'package:baocode/browser/bundled_extension.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('finds the unpacked extension beside the executable', () {
    final install = Directory.systemTemp.createTempSync('nexus-install-');
    addTearDown(() => install.deleteSync(recursive: true));
    final executable = p.join(install.path, 'nexus.exe');
    final folder = p.join(install.path, 'browser_extension');

    expect(BundledExtension.find(executable: executable), isNull);
    Directory(folder).createSync();
    expect(BundledExtension.find(executable: executable), isNull);

    File(p.join(folder, 'manifest.json')).writeAsStringSync('{}');
    expect(BundledExtension.find(executable: executable), folder);
    expect(
      BundledExtension.find(
        executable: p.join(install.path, 'elsewhere', 'nexus.exe'),
      ),
      isNull,
    );
  });
}
