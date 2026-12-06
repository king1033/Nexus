import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/files.dart';
import 'package:bao_remote/local.dart' show LocalFiles;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late File file;
  late LocalFiles files;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('nexus-file-encoding-');
    file = File(p.join(temp.path, 'sample.txt'));
    files = LocalFiles(temp.path);
  });
  tearDown(() => temp.delete(recursive: true));

  test(
    'detects UTF-16LE, preserves a mixed original, and writes CRLF verbatim',
    () async {
      // BOM followed by a, CRLF, b, LF, c, CR.
      const source = [
        0xff,
        0xfe,
        97,
        0,
        13,
        0,
        10,
        0,
        98,
        0,
        10,
        0,
        99,
        0,
        13,
        0,
      ];
      await file.writeAsBytes(source);
      final opened = await files.readEncoded(file.path);
      expect(
        (opened.text, opened.encoding, opened.guessed),
        ('a\r\nb\nc\r', 'utf16le', false),
      );
      await files.writeEncoded(
        file.path,
        opened.text,
        expectedText: opened.text,
      );
      expect(await file.readAsBytes(), source);
      await expectLater(
        files.writeEncoded(file.path, 'x', expectedText: 'a\nb\nc\n'),
        throwsA(isA<IdeFileConflictException>()),
      );
      await files.writeEncoded(
        file.path,
        'a\r\nb\r\nc\r\n',
        expectedText: opened.text,
      );
      expect(await file.readAsBytes(), [
        0xff,
        0xfe,
        97,
        0,
        13,
        0,
        10,
        0,
        98,
        0,
        13,
        0,
        10,
        0,
        99,
        0,
        13,
        0,
        10,
        0,
      ]);
    },
  );

  test(
    'unknown encodings and binary opens fail without discarding the baseline',
    () async {
      const binary = [0, 1, 2, 0];
      await file.writeAsBytes(binary);
      await expectLater(
        files.readEncoded(file.path),
        throwsA(isA<IdeBinaryFileException>()),
      );
      final opened = await files.readEncoded(
        file.path,
        encoding: 'windows-1252',
      );
      expect(opened.encoding, 'windows1252');
      await expectLater(
        files.readEncoded(file.path, encoding: 'not-an-encoding'),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        files.writeEncoded(file.path, 'safe', encoding: 'not-an-encoding'),
        throwsA(isA<FormatException>()),
      );
      await files.writeEncoded(
        file.path,
        opened.text,
        expectedText: opened.text,
      );
      expect(await file.readAsBytes(), binary);
    },
  );

  test(
    'a malformed source can be kept verbatim, not silently replaced',
    () async {
      const malformed = [0x61, 0xff, 0x62];
      await file.writeAsBytes(malformed);
      final opened = await files.readEncoded(file.path, encoding: 'utf8');
      expect(opened.text, 'a�b');
      await files.writeEncoded(file.path, opened.text);
      await expectLater(
        files.writeEncoded(
          file.path,
          '${opened.text}!',
          expectedText: opened.text,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(await file.readAsBytes(), malformed);
      await files.writeEncoded(file.path, 'ab!', expectedText: opened.text);
      expect(await file.readAsBytes(), utf8.encode('ab!'));
    },
  );

  test(
    'a read-only Windows file is not changed and can be saved after retry',
    () async {
      Future<void> setReadOnly(bool value) async {
        final result = await Process.run('attrib.exe', [
          value ? '+R' : '-R',
          file.path,
        ]);
        expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      }

      await file.writeAsString('original');
      final opened = await files.readEncoded(file.path);
      await setReadOnly(true);
      try {
        await expectLater(
          files.writeEncoded(file.path, 'new', expectedText: opened.text),
          throwsA(isA<IdeFileAccessDeniedException>()),
        );
        expect(await file.readAsString(), 'original');
      } finally {
        await setReadOnly(false);
      }
      await files.writeEncoded(file.path, 'new', expectedText: opened.text);
      expect(await file.readAsString(), 'new');
    },
    skip: !Platform.isWindows,
  );

  test(
    'an explicit encoding does not bypass the normal write size limit',
    () async {
      await file.writeAsString('small');
      await files.readEncoded(file.path, encoding: 'utf8');
      await expectLater(
        files.writeEncoded(file.path, 'a' * (5 * 1024 * 1024 + 1)),
        throwsA(isA<IdeFileTooLargeException>()),
      );
      expect(await file.readAsString(), 'small');
    },
  );
}
