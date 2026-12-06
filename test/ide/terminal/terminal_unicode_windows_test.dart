@TestOn('windows')
library;

import 'dart:convert';
import 'dart:io';

import 'package:bao_xterm/typings/xterm.dart' show ITerminalOptions;
import 'package:baocode/ide/terminal/pty.dart';
import 'package:baocode/ide/terminal/terminal_xterm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test(
    'ConPTY receives input and delivers Unicode to the terminal cells',
    () async {
      const sample = 'e\u0301 中 😂 ❤️';
      const script =
          '''
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new()
[Console]::WriteLine('$sample')
[Console]::WriteLine('READY')
[Console]::WriteLine('RECEIVED=' + [Console]::ReadLine())
''';
      final encoded = base64Encode([
        for (final unit in script.codeUnits) ...[unit & 0xff, unit >> 8],
      ]);
      final systemRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
      final powershell = p.join(
        systemRoot,
        'System32',
        'WindowsPowerShell',
        'v1.0',
        'powershell.exe',
      );
      final directory = await Directory.systemTemp.createTemp(
        'nexus-unicode-pty-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final terminal = TerminalXterm(
        ITerminalOptions(cols: 80, rows: 24, allowProposedApi: true),
      );
      addTearDown(terminal.dispose);
      final pty = await spawnPty(
        PtyLaunch(
          executable: powershell,
          arguments: ['-NoLogo', '-NoProfile', '-EncodedCommand', encoded],
          workingDirectory: directory.path,
        ),
      );
      addTearDown(() async {
        pty.kill();
        await pty.exitCode.timeout(const Duration(seconds: 5));
      });

      final output = StringBuffer();
      var sent = false;
      await for (final text
          in const Utf8Decoder()
              .bind(pty.output)
              .timeout(const Duration(seconds: 15))) {
        terminal.core.writeSync(text);
        output.write(text);
        if (!sent && output.toString().contains('READY')) {
          sent = true;
          pty.writeText('nexus\r');
        }
      }
      expect(await pty.exitCode, 0);
      expect(sent, isTrue);
      final buffer = terminal.buffer.active;
      final lines = [
        for (var row = 0; row < buffer.length; row++)
          buffer.getLine(row)!.translateToString(true),
      ];
      expect(lines, contains('RECEIVED=nexus'));
      final row = lines.indexOf(sample);
      expect(
        row,
        greaterThanOrEqualTo(0),
        reason:
            'ConPTY: ${jsonEncode(output.toString())}\n'
            'Buffer: ${jsonEncode(lines)}',
      );
      final line = buffer.getLine(row)!;
      expect(line.getCell(0)!.getChars(), 'e\u0301');
      expect(line.getCell(0)!.getWidth(), 1);
      expect(line.getCell(2)!.getWidth(), 2);
      expect(line.getCell(5)!.getWidth(), 2);
      expect(line.getCell(8)!.getWidth(), 2);
    },
  );
}
