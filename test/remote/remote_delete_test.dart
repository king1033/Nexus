import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/acp.dart' show AgyTransportCore;
import 'package:bao_remote/local.dart' show ClaudeEnvironment;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'remote_harness.dart';

/// Deleting a session on the in-memory server: its files go even when reading
/// its agy link is malformed, and what Antigravity kept goes with it.
void main() {
  late Directory sandbox;
  late String dataDir;
  late String configDir;

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('nexus-remote-delete-');
    dataDir = p.join(sandbox.path, 'server');
    configDir = p.join(sandbox.path, '.claude');
    Directory(dataDir).createSync(recursive: true);
    ClaudeEnvironment.use({
      ...Platform.environment,
      'BAOCODE_CLAUDE_DATA_PATH': configDir,
      'HOME': sandbox.path,
      'USERPROFILE': sandbox.path,
    });
  });

  tearDown(() async {
    ClaudeEnvironment.use(null);
    if (sandbox.existsSync()) await sandbox.delete(recursive: true);
  });

  test('claudeDelete removes the session despite invalid UTF-8 and nested agy '
      'files', () async {
    const claudeId = 'claude-session-invalid-utf8';
    const agyId = '33333333-4444-5555-6666-777777777777';
    final agyBrain = Directory(
      p.join(
        dataDir,
        'antigravity',
        'home',
        'antigravity-cli',
        'brain',
        agyId,
        'nested',
      ),
    )..createSync(recursive: true);
    File(p.join(agyBrain.path, 'note.txt')).writeAsStringSync('hi');

    final project = Directory(
      p.join(configDir, 'projects', 'remote-delete-test'),
    )..createSync(recursive: true);
    final sessionFile = File(p.join(project.path, '$claudeId.jsonl'))
      ..writeAsBytesSync([
        0xff,
        0xfe,
        ...utf8.encode(
          '\n${jsonEncode({'type': AgyTransportCore.syncType, 'agySessionId': agyId})}\n',
        ),
      ]);

    final link = await MemoryLink.open(dataDir);
    addTearDown(link.server.shutdown);
    await link.client.claudeDelete(claudeId);

    expect(sessionFile.existsSync(), isFalse);
    expect(
      Directory(
        p.join(
          dataDir,
          'antigravity',
          'home',
          'antigravity-cli',
          'brain',
          agyId,
        ),
      ).existsSync(),
      isFalse,
    );
  });
}
