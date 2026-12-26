// Standalone, network-free executable for the SSH ACP integration test.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final trace = File(Platform.environment['NEXUS_TEST_ACP_TRACE']!);
  void note(Map<String, Object?> event) => trace.writeAsStringSync(
    '${jsonEncode(event)}\n',
    mode: FileMode.append,
    flush: true,
  );
  void reply(Object? id, Map<String, Object?> result) => stdout.writeln(
    jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result}),
  );

  note({
    'pid': pid,
    'cwd': Directory.current.path,
    'home': Platform.environment['HOME'],
    'argv': args,
    'updater': Platform.environment['AGY_CLI_DISABLE_AUTO_UPDATE'],
  });
  if (args case [
    'acp',
    '--login',
    '--disable-telemetry',
    '--gemini-dir',
    final home,
  ]) {
    final profile = File('$home/fixture-profile');
    // The driver can release or stop this process at the simulated handoff.
    // This fixture uses an inert marker and never contacts an identity provider.
    stdout.writeln('fixture: waiting for authorization');
    await stdout.flush();
    final control = File('$home/fixture-login-control');
    if (control.existsSync()) {
      waitForControl:
      while (true) {
        switch (control.readAsStringSync()) {
          case 'allow':
            profile.writeAsStringSync('fixture-signed-in');
            return;
          case 'manual':
            stderr.writeln(
              _authorizationUrl('https://antigravity.google/oauth-callback'),
            );
            await stderr.flush();
            break waitForControl;
          case 'loopback':
          case 'loopback-localhost':
            final ipv6 = control.readAsStringSync() == 'loopback-localhost';
            final host = ipv6 ? 'localhost' : '127.0.0.1';
            final server = await HttpServer.bind(
              ipv6
                  ? InternetAddress.loopbackIPv6
                  : InternetAddress.loopbackIPv4,
              0,
            );
            try {
              stdout.writeln(
                _authorizationUrl(
                  'http://$host:${server.port}/fixture-callback',
                ),
              );
              await stdout.flush();
              final incoming = Completer<HttpRequest>();
              server.listen(incoming.complete);
              final request = await incoming.future;
              final valid =
                  request.method == 'GET' &&
                  request.uri.path == '/fixture-callback' &&
                  request.uri.queryParameters['state'] == 'fixture-state' &&
                  request.uri.queryParameters['code'] == 'allow-fixture-login';
              if (valid) profile.writeAsStringSync('fixture-signed-in');
              request.response.statusCode = valid
                  ? HttpStatus.ok
                  : HttpStatus.badRequest;
              await request.response.close();
              if (!valid) exitCode = 1;
              return;
            } finally {
              await server.close(force: true);
            }
          case 'deny':
            stderr.writeln('private fixture authorization output');
            exit(1);
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
    await for (final line
        in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line != 'allow-fixture-login') exit(1);
      profile.writeAsStringSync('fixture-signed-in');
      return;
    }
    exit(2);
  }
  if (args case ['--log-file', final logPath, 'usage', '--json']) {
    final folder = Directory.current.path;
    if (File('$folder/legacy-usage').existsSync()) {
      stderr.writeln('unexpected argument --log-file');
      exit(2);
    }
    File(logPath).writeAsStringSync(
      File('$folder/network-auth-error').existsSync()
          ? 'W1217 18:38:18.910 browser.go:402] token refresh failed due to network error: EOF\n'
          : 'I1217 18:38:18.910 fixture.go:1] usage probe\n',
    );
    args = ['usage', '--json'];
  }
  if (args case ['usage', '--json']) {
    final folder = Directory.current.path;
    if (File('$folder/wait-usage').existsSync()) {
      await Future<void>.delayed(const Duration(minutes: 2));
    }
    if (File('$folder/network-auth-error').existsSync()) {
      stderr.writeln('Error: Please sign in to continue.');
      exit(1);
    }
    final token = File(
      '${Platform.environment['HOME']}/.gemini/antigravity-cli/antigravity-oauth-token',
    );
    if (File('$folder/require-sign-in').existsSync() ||
        (!Platform.isWindows && !token.existsSync())) {
      stdout.writeln(
        '{"status":"ERROR","error":"Authentication required. Fixture diagnostics only."}',
      );
      exit(1);
    }
    if (File('$folder/fail-usage').existsSync()) {
      stdout.writeln(
        '{"status":"SUCCESS","num_turns":1,"response":"Fixture diagnostics only."}',
      );
      return;
    }
    stdout.writeln('Fixture notice preceding the JSON');
    stdout.writeln(
      jsonEncode({
        'status': 'SUCCESS',
        'num_turns': 0,
        'command': {
          'name': 'usage',
          'data': {
            'groups': [
              {
                'name': File('$folder/catalog').readAsStringSync().trim(),
                'buckets': [
                  {
                    'id': 'weekly',
                    'window': 'weekly',
                    'remaining_fraction': 0.75,
                    'reset_time': '2026-12-10T12:00:00Z',
                  },
                  {
                    'id': 'invalid',
                    'window': 'monthly',
                    'remaining_fraction': -1,
                  },
                ],
              },
            ],
          },
        },
      }),
    );
    return;
  }
  if (args case ['--log-file', final logPath, 'models']) {
    final folder = Directory.current.path;
    if (File('$folder/legacy-models').existsSync()) {
      stderr.writeln('unexpected argument --log-file');
      exit(2);
    }
    if (File('$folder/network-auth-error').existsSync()) {
      File(logPath).writeAsStringSync(
        'W1217 18:38:18.910 keyring.go:71] keyringAuth: token validation failed due to network error: EOF\n',
      );
    } else {
      final account = File('$folder/account');
      File(logPath).writeAsStringSync(
        account.existsSync()
            ? 'applyAuthResult: email=${account.readAsStringSync()}, fixture only\n'
            : 'I1217 18:38:18.910 fixture.go:1] models probe\n',
      );
    }
    args = ['models'];
  }
  if (args.length == 1 && args.first == 'models') {
    final folder = Directory.current;
    if (File('${folder.path}/wait-models').existsSync()) {
      await Future<void>.delayed(const Duration(minutes: 2));
    }
    if (File('${folder.path}/network-auth-error').existsSync()) {
      stderr.writeln('Authentication required. Fixture diagnostics only.');
      exit(1);
    }
    if (File('${folder.path}/require-sign-in').existsSync() &&
        !File('${folder.path}/fixture-profile').existsSync()) {
      stderr.writeln('Authentication required. Fixture diagnostics only.');
      exit(1);
    }
    if (File('${folder.path}/fail-models').existsSync()) {
      stderr.writeln('Fixture diagnostics only.');
      exit(2);
    }
    final prefix = File('${folder.path}/catalog').readAsStringSync().trim();
    stdout.writeln('$prefix-fast-low\tFixture Fast (Low)');
    stdout.writeln('$prefix-fast-high\tFixture Fast (High)');
    if (!Platform.isWindows) {
      final token = File(
        '${Platform.environment['HOME']}/.gemini/antigravity-cli/antigravity-oauth-token',
      );
      if (!token.existsSync()) exit(3);
    }
    return;
  }
  if (args.length != 4 ||
      args[0] != 'acp' ||
      args[1] != '--disable-telemetry' ||
      args[2] != '--gemini-dir') {
    exit(2);
  }
  final home = Directory(args[3]);
  final existing = File('${home.path}/fixture-session');
  final background = File('report-background-task').existsSync();
  final subagent = File('report-child-task').existsSync();
  final compact = File('report-compact-usage').existsSync();
  final session = background || subagent || compact
      ? '12345678-0000-0000-0000-000000000001'
      : 'fixture-session';
  Object? pendingPrompt;
  void notify(Map<String, Object?> update) => stdout.writeln(
    jsonEncode({
      'jsonrpc': '2.0',
      'method': 'session/update',
      'params': {'sessionId': session, 'update': update},
    }),
  );
  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    final message = jsonDecode(line) as Map<String, Object?>;
    final id = message['id'];
    final params = message['params'] as Map<String, Object?>?;
    final method = message['method'];
    note({'method': method, 'params': params});
    switch (method) {
      case 'initialize':
        if (File('fail-initialize').existsSync()) {
          stdout.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': id,
              'error': {
                'code': -32603,
                'message': 'fixture initialize rejected',
              },
            }),
          );
        } else if (!File('wait-initialize').existsSync()) {
          reply(id, {'protocolVersion': 1});
        }
      case 'session/new':
        existing.writeAsStringSync(session);
        reply(id, {'sessionId': session});
      case 'session/resume':
        if (File('require-sign-in').existsSync()) {
          stdout.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': id,
              'error': {'code': -32603, 'message': 'Authentication required'},
            }),
          );
          break;
        }
        if (!existing.existsSync() || params?['sessionId'] != session) {
          stdout.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': id,
              'error': {'code': -32603, 'message': 'unknown fixture session'},
            }),
          );
        } else {
          reply(id, {});
        }
      case 'session/prompt':
        if (compact) {
          final first = (params!['prompt'] as List).first as Map;
          final summarizing = first['text'] == '/compact';
          final autoCompact = first['text'] == 'Trigger host auto compaction';
          notify({
            'sessionUpdate': 'usage_update',
            'used': summarizing ? 70000 : (autoCompact ? 19000 : 50000),
            'size': 100000,
          });
          if (summarizing || autoCompact) {
            final log = File(
              '${home.path}/antigravity-cli/brain/$session/.system_generated/logs/transcript.jsonl',
            );
            log.parent.createSync(recursive: true);
            log.writeAsStringSync(
              '${jsonEncode({'type': 'CHECKPOINT', 'status': 'DONE', 'content': 'Host summary'})}\n',
            );
          }
          if (!summarizing) {
            notify({
              'sessionUpdate': 'agent_message_chunk',
              'content': {
                'type': 'text',
                'text': autoCompact
                    ? 'Reply after host compaction'
                    : 'old host answer ' * 1800,
              },
            });
          }
          reply(id, {'stopReason': 'end_turn'});
        } else if (subagent) {
          notify({
            'sessionUpdate': 'tool_call',
            'toolCallId': 'host-child',
            'name': 'invoke_subagent',
            'kind': 'other',
            'status': 'completed',
            'rawInput': {'Role': 'Reader', 'Prompt': 'Inspect fixture'},
            'rawOutput': 'Subagent started (conversationId: 12345678-0000-0000-0000-000000000011)',
          });
          reply(id, {'stopReason': 'end_turn'});
        } else if (background) {
          notify({
            'sessionUpdate': 'tool_call',
            'toolCallId': 'host-background',
            'name': 'run_command',
            'kind': 'execute',
            'status': 'in_progress',
            'rawInput': {'CommandLine': 'fixture-command-never-executed'},
            'rawOutput':
                'Tool is running as a background task with task id: $session/task-4\n'
                'Task logs are available at: ${File('report-background-task').absolute.uri}',
          });
          reply(id, {'stopReason': 'end_turn'});
        } else if (File('request-permission').existsSync()) {
          pendingPrompt = id;
          notify({
            'sessionUpdate': 'usage_update',
            'used': 15000,
            'size': 100000,
          });
          notify({
            'sessionUpdate': 'tool_call',
            'toolCallId': 'fixture-tool',
            'name': 'run_command',
            'kind': 'execute',
            'status': 'pending',
            'rawInput': {'CommandLine': 'fixture-command-never-executed'},
          });
          stdout.writeln(
            jsonEncode({
              'jsonrpc': '2.0',
              'id': 1000,
              'method': 'session/request_permission',
              'params': {
                'sessionId': session,
                'toolCall': {'toolCallId': 'fixture-tool'},
                'options': [
                  {'optionId': 'allow', 'kind': 'allow_once', 'name': 'Allow'},
                  {'optionId': 'deny', 'kind': 'reject_once', 'name': 'Deny'},
                ],
              },
            }),
          );
        } else {
          notify({
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'host fixture reply'},
          });
          reply(id, {'stopReason': 'end_turn'});
        }
      case null when id == 1000 && pendingPrompt != null:
        note({'permission': message['result']});
        reply(pendingPrompt, {'stopReason': 'end_turn'});
        pendingPrompt = null;
      case 'session/set_mode':
        notify({
          'sessionUpdate': 'current_mode_update',
          'currentModeId': params?['modeId'],
        });
        reply(id, {});
      case 'session/set_config_option':
        reply(id, {});
    }
    await stdout.flush();
  }
}

Uri _authorizationUrl(String redirect) =>
    Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': 'fixture-client',
      'redirect_uri': redirect,
      'state': 'fixture-state',
    });
