import 'dart:io';

import 'package:bao_remote/local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'remote_harness.dart';

void main() {
  test(
    'loopback refresh resolves only the host executable without running it',
    () async {
      final remote = await RemoteHarness.start();
      addTearDown(remote.close);
      final first = File(p.join(remote.dataDir.path, 'first-cli'));
      final second = File(p.join(remote.dataDir.path, 'second-cli'));
      await first.writeAsString('This is not an executable');
      await second.writeAsString('This is not an executable');
      addTearDown(() => ClaudeEnvironment.use(null));
      ClaudeEnvironment.use({'BAOCODE_CLAUDE_PATH': first.path});
      expect(await remote.client.locateClaude(), first.path);
      ClaudeEnvironment.use({'BAOCODE_CLAUDE_PATH': second.path});
      expect(await remote.client.refreshClaude(), second.path);
      ClaudeEnvironment.use({
        'BAOCODE_CLAUDE_PATH': p.join(remote.dataDir.path, 'missing-cli'),
      });
      await expectLater(
        remote.client.refreshClaude(),
        throwsA(isA<ClaudeUnavailable>()),
      );
    },
  );
}
