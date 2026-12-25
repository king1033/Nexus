import 'dart:io';

import 'package:baocode/kernel/claude_code/claude_code_transport.dart';
import 'package:baocode/kernel/claude_code/claude_environment.dart';
import 'package:baocode/kernel/claude_code/dart_core_transport_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late String cwd;

  setUp(() {
    root = Directory.systemTemp.createTempSync('baocode-core-mcp-');
    cwd = p.join(root.resolveSymbolicLinksSync(), 'project');
    Directory(cwd).createSync();
    ClaudeEnvironment.use({
      'HOME': root.path,
      'PATH': '/usr/bin:/bin',
      ClaudeEnvironment.dataPathVariable: p.join(root.path, 'config'),
    });
  });

  tearDown(() {
    ClaudeEnvironment.use(null);
    root.deleteSync(recursive: true);
  });

  test('built-in bots offer user MCP tools only when enabled', () async {
    Future<List<String>?> tools({
      required List<String>? allow,
      required bool userServers,
    }) async {
      final options = await DartCoreTransport.engineOptions(
        ClaudeLaunch(
          cwd: cwd,
          tools: allow,
          sdkServers: const ['baocode'],
          userServers: userServers,
        ),
      );
      expect(options.strictMcpConfig, allow != null && !userServers);
      return options.tools;
    }

    expect(await tools(allow: const ['Read'], userServers: false), [
      'Read',
      'mcp__baocode',
    ]);
    expect(await tools(allow: const ['Read'], userServers: true), [
      'Read',
      'mcp__',
    ]);
    expect(await tools(allow: null, userServers: false), isNull);
    expect(await tools(allow: null, userServers: true), isNull);
  });
}
