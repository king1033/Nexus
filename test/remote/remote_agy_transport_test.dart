import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_agent/bao_agent.dart' show AgentPaths;
import 'package:bao_remote/acp.dart' show AgyLaunch, AgyModel, AgyUnavailable;
import 'package:bao_remote/client.dart';
import 'package:bao_remote/local.dart' show ClaudeEnvironment;
import 'package:bao_remote/server.dart' show ServerAgyRuntime;
import 'package:baocode/kernel/agent_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_kernel.dart';
import 'package:baocode/kernel/claude_code/claude_code_transport.dart';
import 'package:baocode/kernel/kernel_event.dart' show TurnEnded;
import 'package:baocode/kernel/kernel_types.dart' show KernelTurn;
import 'package:baocode/kernel/mock/mock_kernels.dart';
import 'package:baocode/models/model_providers.dart';
import 'package:baocode/remote/remote_claude.dart';
import 'package:baocode/remote/remote_location.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'remote_harness.dart';

void main() {
  final suffix = Platform.isWindows ? '.exe' : '';
  late Directory suite;
  late String binary;
  late Directory sandbox;
  late String root;
  late String dataDir;
  late String configDir;
  late String loginBin;
  late String hostHome;
  late File trace;
  late MemoryConnector connector;
  late SshHosts hosts;
  final previous = SshHosts.instance;
  final processes = <int>{};

  setUpAll(() async {
    final temp = Directory(p.absolute('.tmp'));
    await temp.create(recursive: true);
    suite = await temp.createTemp('a-');
    binary = p.absolute(suite.path, 'fake-agy$suffix');
    final flutter = Platform.environment['FLUTTER_ROOT'];
    final dart = flutter == null
        ? 'dart$suffix'
        : p.join(flutter, 'bin', 'cache', 'dart-sdk', 'bin', 'dart$suffix');
    final built = await Process.run(dart, [
      'compile',
      'exe',
      'test/fixtures/agy/fake_agent.dart',
      '-o',
      binary,
    ]);
    expect(built.exitCode, 0, reason: '${built.stdout}\n${built.stderr}');
  });

  tearDownAll(() => suite.delete(recursive: true));

  setUp(() async {
    sandbox = await suite.createTemp('h-');
    root = (await Directory(
      p.join(sandbox.path, 'p space'),
    ).create()).absolute.path;
    dataDir = p.absolute(sandbox.path, 'server');
    trace = File(p.absolute(sandbox.path, 'trace.jsonl'));
    final configPath = p.absolute(sandbox.path, '.claude');
    configDir = Platform.isWindows ? '\\\\?\\$configPath' : configPath;
    hostHome = p.join(sandbox.path, 'home');
    loginBin = p.join(hostHome, 'path');
    ClaudeEnvironment.use({
      ...Platform.environment,
      'BAOCODE_CLAUDE_DATA_PATH': configDir,
      'HOME': hostHome,
      'USERPROFILE': hostHome,
      'LOCALAPPDATA': p.join(hostHome, 'local'),
      'PATH': 'relative${Platform.isWindows ? ';' : ':'}$loginBin',
      'AGY_CLI_FORCE_FILE_TOKEN_STORAGE': '1',
      'NEXUS_TEST_ACP_TRACE': trace.path,
      'AGY_CLI_DISABLE_AUTO_UPDATE': 'false',
    });
    connector = MemoryConnector(dataDir);
    hosts = SshHosts.instance = SshHosts(connect: connector.call);
  });

  List<Map<String, Object?>> events() => [
    if (trace.existsSync())
      for (final line in trace.readAsLinesSync())
        if (line.isNotEmpty) (jsonDecode(line) as Map).cast<String, Object?>(),
  ];

  tearDown(() async {
    await hosts.closeAll();
    SshHosts.instance = previous;
    ClaudeEnvironment.use(null);
    // If a regression leaves our fixture behind, do not leave it running.
    for (final process in processes) {
      if (await alive(process)) Process.killPid(process);
    }
    processes.clear();
    await sandbox.delete(recursive: true);
  });

  Future<File> copyCli(String path) async {
    await File(path).parent.create(recursive: true);
    final executable = await File(binary).copy(path);
    if (!Platform.isWindows) {
      final chmod = await Process.run('chmod', ['u+x', executable.path]);
      expect(chmod.exitCode, 0, reason: '${chmod.stderr}');
    }
    return executable;
  }

  Future<void> install([String? serverData]) async {
    final bin = p.join(serverData ?? dataDir, 'antigravity', 'bin');
    await copyCli(p.join(bin, '1.0.0', 'antigravity$suffix'));
    await File(p.join(bin, 'current')).writeAsString('1.0.0\n');
  }

  Future<Directory> catalog(String prefix, [String? serverData]) async {
    final home = await Directory(
      p.join(serverData ?? dataDir, 'antigravity', 'home'),
    ).create(recursive: true);
    await File(p.join(home.path, 'catalog')).writeAsString(prefix);
    final token = File(
      p.join(home.path, 'antigravity-cli', 'antigravity-oauth-token'),
    );
    await token.parent.create();
    await token.writeAsString('inert fixture token marker');
    return home;
  }

  Future<void> expectExited(int process) async {
    final deadline = DateTime.now().add(const Duration(seconds: 6));
    while (await alive(process)) {
      if (DateTime.now().isAfter(deadline)) {
        fail('fixture child still alive: $process');
      }
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  Future<Process> startFixtureLogin(Directory home) async {
    final process = await Process.start(
      binary,
      ['acp', '--login', '--disable-telemetry', '--gemini-dir', home.path],
      workingDirectory: home.path,
      environment: await ClaudeEnvironment.of(),
      includeParentEnvironment: false,
    );
    processes.add(process.pid);
    unawaited(process.stderr.drain<void>());
    unawaited(process.stdin.done.catchError((Object _) {}));
    expect(
      await process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first
          .timeout(const Duration(seconds: 5)),
      'fixture: waiting for authorization',
    );
    return process;
  }

  Future<ClaudeCodeTransport> start({String? resume, String? path}) =>
      startClaude(
        ClaudeLaunch(
          cwd: RemoteLocation.of('fixture', path ?? root),
          agy: true,
          model: 'fixture-model',
          effort: 'low',
          resume: resume,
          directories: [
            RemoteLocation.of('fixture', root),
            RemoteLocation.of('other', root),
            p.join(root, 'local-only'),
          ],
        ),
      );

  Future<Map<String, Object?>> turn(
    ClaudeCodeTransport transport,
    String text,
  ) {
    final result = transport.messages.firstWhere(
      (event) => event['type'] == 'result',
    );
    transport.write(userMessage(text));
    return result.timeout(const Duration(seconds: 10));
  }

  int pidAt(int index) {
    final process =
        events()
                .where((event) => event.containsKey('pid'))
                .elementAt(index)['pid']
            as int;
    processes.add(process);
    return process;
  }

  test('new ACP session receives memory from its server project', () async {
    await install();
    await catalog('fixture');
    final paths = AgentPaths(home: hostHome, configDir: configDir);
    final canonicalRoot = Directory(root).resolveSymbolicLinksSync();
    final memory = File(
      p.join(paths.projectDir(canonicalRoot), 'memory', 'MEMORY.md'),
    );
    await memory.parent.create(recursive: true);
    await memory.writeAsString(
      '- [Remote fixture](fact.md) server project marker',
    );
    final other = File(
      p.join(paths.projectDir('$canonicalRoot-other'), 'memory', 'MEMORY.md'),
    );
    await other.parent.create(recursive: true);
    await other.writeAsString('unrelated project marker');
    final transport = await start();
    addTearDown(transport.close);
    expect((await turn(transport, 'Continue'))['is_error'], isFalse);
    final created =
        events().singleWhere(
              (entry) => entry['method'] == 'session/new',
            )['params']
            as Map;
    final text =
        (((created['_meta'] as Map)['antigravity'] as Map)['systemPrompt']
            as Map)['append'];
    expect(text, contains('server project marker'));
    expect(text, isNot(contains('unrelated project marker')));
  });

  test(
    'first RPC history page restores the host Swarm from an off-branch marker',
    () async {
      const agy = '12345678-0000-0000-0000-000000000001';
      final brain = ServerAgyRuntime(dataRoot: dataDir).brainDir;
      final dir = Directory(p.join(brain, agy, '.system_generated', 'swarm'))
        ..createSync(recursive: true);
      File(p.join(dir.path, 'members.json')).writeAsStringSync(
        jsonEncode({
          'title': 'Remote fixture',
          'members': {
            'parser': {'role': 'worker', 'conversation_id': 'worker'},
          },
        }),
      );
      final history = File(p.join(root, 'history.jsonl'));
      history.writeAsStringSync(
        [
          {
            'type': 'user',
            'uuid': 'u1',
            'message': {'role': 'user', 'content': 'one'},
          },
          {
            'type': 'antigravity-session',
            'agySessionId': agy,
            'syncedUuid': 'u1',
          },
          {
            'type': 'user',
            'uuid': 'u2',
            'parentUuid': 'u1',
            'message': {'role': 'user', 'content': 'two'},
          },
        ].map(jsonEncode).join('\n'),
      );
      final client = await hosts['fixture'].ready;
      final first = await client.claudeHistoryPage(
        history.path,
        turns: 1,
        swarm: true,
      );
      expect(first.earlier, 'u2');
      // The first page carries the plugin sync marker (without a uuid) so the
      // host can restore Swarm state held off the visible branch (C-172).
      expect(first.entries.first['type'], 'antigravity-session');
      expect(first.entries.first['agySessionId'], agy);
      expect(
        first.entries.map((row) => row['uuid']).whereType<String>().toList(),
        ['u2'],
      );
      expect(first.swarm?.title, 'Remote fixture');
      expect(first.swarm?.members.single.name, 'parser');
      final earlier = await client.claudeHistoryPage(
        history.path,
        turns: 1,
        before: first.earlier,
        swarm: true,
      );
      expect(earlier.entries.map((row) => row['uuid']), ['u1']);
      expect(earlier.swarm, isNull);
      final conventional = await client.claudeHistoryPage(
        history.path,
        turns: 1,
      );
      expect(conventional.swarm, isNull);
    },
  );

  test('earlier RPC page includes only referenced host child transcript', () async {
    final brain = ServerAgyRuntime(dataRoot: dataDir).brainDir;
    const child = '12345678-0000-0000-0000-000000000002';
    const tool = 'toolu_agy_helper';
    final childLog = File(
      p.join(brain, child, '.system_generated', 'logs', 'transcript.jsonl'),
    );
    childLog.parent.createSync(recursive: true);
    childLog.writeAsStringSync(
      '${jsonEncode({'step_index': 1, 'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'content': 'Remote child reply'})}\n',
    );
    final history = File(p.join(root, 'child-history.jsonl'));
    history.writeAsStringSync(
      [
        {
          'type': 'user',
          'uuid': 'u1',
          'message': {'role': 'user', 'content': 'one'},
        },
        {
          'type': 'assistant',
          'uuid': 'call',
          'parentUuid': 'u1',
          'message': {
            'role': 'assistant',
            'content': [
              {'type': 'tool_use', 'name': 'Agent', 'id': tool, 'input': {}},
            ],
          },
        },
        {
          'type': 'user',
          'uuid': 'u2',
          'parentUuid': 'call',
          'message': {'role': 'user', 'content': 'two'},
        },
        {
          'type': 'user',
          'uuid': 'result',
          'parentUuid': 'u2',
          'message': {
            'role': 'user',
            'content': [
              {
                'type': 'tool_result',
                'tool_use_id': tool,
                'content': 'Conversation ID: $child',
              },
            ],
          },
        },
      ].map(jsonEncode).join('\n'),
    );
    final client = await hosts['fixture'].ready;
    final first = await client.claudeHistoryPage(
      history.path,
      turns: 1,
      swarm: true,
    );
    expect(first.subagents, isEmpty);
    final unmarked = await client.claudeHistoryPage(
      history.path,
      turns: 2,
      swarm: true,
    );
    expect(unmarked.subagents, isEmpty);
    history.writeAsStringSync(
      '\n${jsonEncode({'type': 'antigravity-session', 'agySessionId': '12345678-0000-0000-0000-000000000001', 'syncedUuid': 'result'})}\n',
      mode: FileMode.append,
    );
    final cold = await client.claudeHistoryPage(
      history.path,
      turns: 2,
      swarm: true,
    );
    expect(cold.subagents[tool]!.single.title, 'Remote child reply');
    final older = await client.claudeHistoryPage(
      history.path,
      turns: 1,
      before: first.earlier,
      swarm: true,
    );
    expect(older.subagents.keys, [tool]);
    expect(older.subagents[tool]!.single.title, 'Remote child reply');
    final oldRequest = await client.claudeHistoryPage(
      history.path,
      turns: 1,
      before: first.earlier,
    );
    expect(oldRequest.subagents, isEmpty);
  });

  test(
    'discovers managed and PATH executables without running either',
    () async {
      final client = await hosts['fixture'].ready;
      expect(await client.locateAgy(), isNull);
      final system = await copyCli(p.join(loginBin, 'agy$suffix'));
      expect(await client.locateAgy(), system.path);
      await install();
      expect(
        await client.locateAgy(),
        p.join(dataDir, 'antigravity', 'bin', '1.0.0', 'antigravity$suffix'),
      );
      expect(trace.existsSync(), isFalse);
    },
  );

  test(
    'finds the official Windows install outside PATH and probes its models',
    () async {
      final client = await hosts['fixture'].ready;
      expect(await client.locateAgy(), isNull);
      final official = await copyCli(
        p.join(hostHome, 'local', 'agy', 'bin', 'agy.exe'),
      );
      expect(await client.locateAgy(), official.path);
      expect(trace.existsSync(), isFalse);

      await catalog('official');
      expect(await client.listAgyModels(), [
        const AgyModel(
          'official-fast',
          'Fixture Fast',
          efforts: ['low', 'high'],
        ),
      ]);
      await expectExited(pidAt(0));

      final onPath = await copyCli(p.join(loginBin, 'agy.exe'));
      expect(await client.locateAgy(), onPath.path);
      expect(events(), hasLength(1));
    },
    skip: !Platform.isWindows,
  );

  test('probes two server data roots without sharing model catalogs', () async {
    final otherData = p.join(sandbox.path, 'other-server');
    await install();
    await install(otherData);
    final firstHome = await catalog('first');
    final secondHome = await catalog('second', otherData);
    final first = await hosts['fixture'].ready;
    final second = await MemoryLink.open(otherData);
    addTearDown(second.server.shutdown);
    expect(await first.listAgyModels(), [
      const AgyModel('first-fast', 'Fixture Fast', efforts: ['low', 'high']),
    ]);
    expect(await second.client.listAgyModels(), [
      const AgyModel('second-fast', 'Fixture Fast', efforts: ['low', 'high']),
    ]);
    expect(events().map((row) => row['cwd']), [
      firstHome.path,
      secondHome.path,
    ]);
    for (final row in events()) {
      final argv = row['argv'] as List;
      expect(argv, hasLength(3));
      expect(argv[0], '--log-file');
      expect(argv[1], isA<String>());
      expect(argv.sublist(2), ['models']);
      await expectExited(row['pid'] as int);
      expect(row['updater'], 'true');
      final home = row['home'] as String;
      if (Platform.isWindows) {
        expect(home, hostHome);
      } else {
        expect(home, isNot(hostHome));
        expect(Directory(home).existsSync(), isFalse);
      }
    }
    for (final home in [firstHome, secondHome]) {
      expect(
        await File(
          p.join(home.path, 'antigravity-cli', 'antigravity-oauth-token'),
        ).readAsString(),
        'inert fixture token marker',
      );
    }
  });

  test(
    'offline login allows model probes only in the target profile',
    () async {
      final otherData = p.join(sandbox.path, 'other-server');
      await install();
      await install(otherData);
      final target = await catalog('target');
      final other = await catalog('other', otherData);
      for (final home in [target, other]) {
        await File(p.join(home.path, 'require-sign-in')).create();
      }
      final first = await hosts['fixture'].ready;
      final second = await MemoryLink.open(otherData);
      final signInRequired = throwsA(
        isA<AgyUnavailable>().having((e) => e.signIn, 'sign in', true),
      );
      try {
        await expectLater(first.listAgyModels(), signInRequired);
        await expectLater(second.client.listAgyModels(), signInRequired);

        final login = await startFixtureLogin(target);
        login.stdin.writeln('allow-fixture-login');
        await login.stdin.close();
        expect(await login.exitCode.timeout(const Duration(seconds: 5)), 0);

        expect(await first.listAgyModels(), [
          const AgyModel(
            'target-fast',
            'Fixture Fast',
            efforts: ['low', 'high'],
          ),
        ]);
        await expectLater(second.client.listAgyModels(), signInRequired);
        expect(
          await File(p.join(other.path, 'fixture-profile')).exists(),
          isFalse,
        );
        for (final row in events()) {
          await expectExited(row['pid'] as int);
        }
      } finally {
        await second.server.shutdown();
      }
    },
  );

  test('offline login rejection, cancellation and closed stdin preserve the profile', () async {
    final home = await catalog('fixture');
    final profile = File(p.join(home.path, 'fixture-profile'));
    await profile.writeAsString('previous-fixture-profile');
    final rejected = await startFixtureLogin(home);
    rejected.stdin.writeln('deny-fixture-login');
    await rejected.stdin.close();
    expect(await rejected.exitCode.timeout(const Duration(seconds: 5)), 1);
    await expectExited(rejected.pid);
    expect(await profile.readAsString(), 'previous-fixture-profile');

    final cancelled = await startFixtureLogin(home);
    expect(cancelled.kill(), isTrue);
    expect(
      await cancelled.exitCode.timeout(const Duration(seconds: 5)),
      isNot(0),
    );
    await expectExited(cancelled.pid);
    expect(await profile.readAsString(), 'previous-fixture-profile');

    final closed = await startFixtureLogin(home);
    await closed.stdin.close();
    expect(await closed.exitCode.timeout(const Duration(seconds: 5)), 2);
    await expectExited(closed.pid);
    expect(await profile.readAsString(), 'previous-fixture-profile');
  });

  Future<MemoryLink> signInLink({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final link = await MemoryLink.open(
      dataDir,
      agyRuntime: ServerAgyRuntime(dataRoot: dataDir, signInTimeout: timeout),
    );
    addTearDown(link.server.shutdown);
    return link;
  }

  File signInControl(Directory home, String state) =>
      File(p.join(home.path, 'fixture-login-control'))
        ..writeAsStringSync(state);

  test(
    'offline sign-in RPC uses the target profile and only fixed arguments',
    () async {
      final link = await signInLink();
      final otherData = p.join(sandbox.path, 'other-sign-in');
      await install();
      await install(otherData);
      final target = await catalog('target');
      final other = await catalog('other', otherData);
      for (final profile in [target, other]) {
        await File(p.join(profile.path, 'require-sign-in')).create();
      }
      final otherLink = await MemoryLink.open(otherData);
      addTearDown(otherLink.server.shutdown);
      otherLink.server.peer.handlers.remove(RemoteProtocol.agySignIn);
      await expectLater(
        otherLink.client.signInAgy(),
        throwsA(
          isA<RemoteException>().having(
            (e) => e.code,
            'code',
            RpcError.methodNotFound,
          ),
        ),
      );
      await expectLater(
        link.client.peer.request(RemoteProtocol.agySignIn, {
          'unexpected': true,
        }),
        throwsA(
          isA<RemoteException>().having(
            (e) => e.code,
            'code',
            RpcError.invalidParams,
          ),
        ),
      );
      expect(events(), isEmpty);
      signInControl(target, 'allow');
      await link.client.signInAgy();
      expect(events().single['argv'], [
        'acp',
        '--login',
        '--disable-telemetry',
        '--gemini-dir',
        target.path,
      ]);
      expect(events().single['cwd'], target.path);
      await expectExited(pidAt(0));
      expect((await link.client.listAgyModels()).single.id, 'target-fast');
      await expectLater(
        otherLink.client.listAgyModels(),
        throwsA(
          isA<AgyUnavailable>().having(
            (e) => e.signIn,
            'sign-in required',
            true,
          ),
        ),
      );
      expect(File(p.join(other.path, 'fixture-profile')).existsSync(), isFalse);
      for (final row in events()) {
        await expectExited(row['pid'] as int);
      }
    },
  );

  for (final mode in ['manual', 'loopback', 'loopback-localhost']) {
    test(
      'offline $mode authorization is bound to the current login RPC',
      () async {
        await install();
        final home = await catalog('authorized');
        await File(p.join(home.path, 'require-sign-in')).create();
        signInControl(home, mode);
        final link = await HttpOverrides.runWithHttpOverrides(
          signInLink,
          LoopbackHttpOverrides(),
        );
        final authorization =
            Completer<Future<void> Function(String, String?)>();
        final signIn = link.client.signInAgy(
          onAuthorization: (challenge, submit) {
            expect(challenge.manual, mode == 'manual');
            expect(challenge.state, 'fixture-state');
            authorization.complete(submit);
          },
        );
        final completed = expectLater(signIn, completes);
        final submit = await authorization.future.timeout(
          const Duration(seconds: 5),
        );
        await expectLater(
          submit('allow-fixture-login', 'wrong-state'),
          throwsA(isA<AgyUnavailable>()),
        );
        await expectLater(
          submit('bad code', mode == 'manual' ? null : 'fixture-state'),
          throwsA(isA<AgyUnavailable>()),
        );
        await submit(
          'allow-fixture-login',
          mode == 'manual' ? null : 'fixture-state',
        );
        await completed;
        expect(
          (await link.client.listAgyModels()).single.id,
          'authorized-fast',
        );
        expect(events(), hasLength(2));
        await expectExited(pidAt(0));
        await expectLater(
          submit('allow-fixture-login', null),
          throwsA(
            isA<RemoteException>().having(
              (e) => e.code,
              'code',
              RpcError.invalidParams,
            ),
          ),
        );
      },
    );
  }

  test(
    'offline login RPC rejects busy attempts and cancels a waiting child',
    () async {
      await install();
      final home = await catalog('fixture');
      final existing = File(p.join(home.path, 'fixture-profile'))
        ..writeAsStringSync('previous-profile');
      final control = signInControl(home, 'wait');
      final link = await signInLink();
      final cancel = Completer<void>();
      final cancelled = expectLater(
        link.client.signInAgy(cancel: cancel.future),
        throwsA(isA<RpcCancelled>()),
      );
      await until(() => events().length == 1);
      await expectLater(
        link.client.signInAgy(),
        throwsA(
          isA<AgyUnavailable>().having(
            (e) => e.message,
            'message',
            contains('already running'),
          ),
        ),
      );
      expect(events(), hasLength(1));
      cancel.complete();
      await cancelled;
      await expectExited(pidAt(0));
      expect(existing.readAsStringSync(), 'previous-profile');
      await link.server.shutdown();
      control.writeAsStringSync('allow');
      expect(existing.readAsStringSync(), 'previous-profile');
      final replacement = await signInLink();
      await replacement.client.signInAgy();
      await expectExited(pidAt(1));
      expect(existing.readAsStringSync(), 'fixture-signed-in');
    },
  );

  test(
    'offline login RPC handles missing CLI, rejection, timeout and disconnect',
    () async {
      final link = await signInLink(timeout: const Duration(seconds: 3));
      await expectLater(
        link.client.signInAgy(),
        throwsA(
          isA<AgyUnavailable>().having(
            (e) => e.notInstalled,
            'not installed',
            true,
          ),
        ),
      );
      expect(events(), isEmpty);
      await install();
      final home = await catalog('fixture');
      final control = signInControl(home, 'deny');
      await expectLater(
        link.client.signInAgy(),
        throwsA(
          isA<AgyUnavailable>()
              .having(
                (e) => e.message,
                'message',
                'Antigravity sign-in did not finish',
              )
              .having((e) => e.detail, 'detail', isNull),
        ),
      );
      await expectExited(pidAt(0));
      control.writeAsStringSync('wait');
      await expectLater(
        link.client.signInAgy(),
        throwsA(
          isA<AgyUnavailable>().having(
            (e) => e.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
      await expectExited(pidAt(1));
      final disconnected = expectLater(
        link.client.signInAgy(),
        throwsA(isA<RpcClosed>()),
      );
      await until(() => events().length == 3);
      await link.drop();
      await link.server.shutdown();
      await disconnected;
      await expectExited(pidAt(2));
      expect(File(p.join(home.path, 'fixture-profile')).existsSync(), isFalse);
    },
  );

  test(
    'a cancelled client ignores a login result that arrives after CLI exit',
    () async {
      await install();
      final home = await catalog('fixture');
      signInControl(home, 'allow');
      final link = await signInLink();
      final handlers = link.server.peer.handlers;
      final signIn = handlers[RemoteProtocol.agySignIn]!;
      final finished = Completer<void>();
      final releaseReply = Completer<void>();
      final cancelledOnServer = Completer<void>();
      addTearDown(() {
        if (!releaseReply.isCompleted) releaseReply.complete();
      });
      handlers[RemoteProtocol.agySignIn] = (params, call) async {
        unawaited(call.cancelled.then((_) => cancelledOnServer.complete()));
        await signIn(params, call);
        finished.complete();
        await releaseReply.future;
        return null;
      };
      final cancel = Completer<void>();
      final cancelled = expectLater(
        link.client.signInAgy(cancel: cancel.future),
        throwsA(isA<RpcCancelled>()),
      );
      await finished.future.timeout(const Duration(seconds: 8));
      cancel.complete();
      await cancelled;
      await cancelledOnServer.future.timeout(const Duration(seconds: 2));
      releaseReply.complete();
      // Cancellation abandons the call. The CLI already committed its profile.
      expect(
        File(p.join(home.path, 'fixture-profile')).readAsStringSync(),
        'fixture-signed-in',
      );
      await expectExited(pidAt(0));
      expect((await link.client.listAgyModels()).single.id, 'fixture-fast');
      await expectExited(pidAt(1));
    },
  );

  test(
    'model probe distinguishes missing CLI, sign-in, failure and an old peer',
    () async {
      final client = await hosts['fixture'].ready;
      await expectLater(
        client.listAgyModels(),
        throwsA(
          isA<AgyUnavailable>().having(
            (e) => e.notInstalled,
            'not installed',
            true,
          ),
        ),
      );
      await install();
      final home = await catalog('fixture');
      final signIn = File(p.join(home.path, 'require-sign-in'));
      await signIn.create();
      await expectLater(
        client.listAgyModels(),
        throwsA(
          isA<AgyUnavailable>()
              .having((e) => e.signIn, 'sign in', true)
              .having(
                (e) => e.toString(),
                'message',
                isNot(contains('Fixture diagnostics')),
              ),
        ),
      );
      await signIn.delete();
      final networkError = File(p.join(home.path, 'network-auth-error'));
      await networkError.create();
      await expectLater(
        client.listAgyModels(),
        throwsA(
          isA<AgyUnavailable>()
              .having((e) => e.signIn, 'sign in', false)
              .having(
                (e) => e.toString(),
                'message',
                isNot(contains('Fixture diagnostics')),
              ),
        ),
      );
      await networkError.delete();
      await File(p.join(home.path, 'fail-models')).create();
      await expectLater(
        client.listAgyModels(),
        throwsA(
          isA<AgyUnavailable>()
              .having((e) => e.signIn, 'sign in', false)
              .having(
                (e) => e.toString(),
                'message',
                isNot(contains('Fixture diagnostics')),
              ),
        ),
      );
      connector.links.single.server.peer.handlers.remove(
        RemoteProtocol.agyModels,
      );
      await expectLater(
        client.listAgyModels(),
        throwsA(
          isA<RemoteException>().having(
            (e) => e.code,
            'code',
            RpcError.methodNotFound,
          ),
        ),
      );
      expect(events(), hasLength(3));
    },
  );

  test(
    'quota keeps sign-in state on network token errors and supports older CLIs',
    () async {
      final client = await hosts['fixture'].ready;
      await install();
      final home = await catalog('fixture');
      await File(p.join(home.path, 'legacy-usage')).create();
      expect((await client.getAgyQuota()).groups.single.name, 'fixture');
      await File(p.join(home.path, 'legacy-usage')).delete();
      final legacyArgv = events().map((row) => row['argv'] as List).toList();
      expect(legacyArgv, hasLength(2));
      expect(legacyArgv.first.sublist(2), ['usage', '--json']);
      expect(legacyArgv.last, ['usage', '--json']);
      for (final row in events()) {
        await expectExited(row['pid'] as int);
      }
      await File(p.join(home.path, 'network-auth-error')).create();
      await expectLater(
        client.getAgyQuota(),
        throwsA(
          isA<AgyUnavailable>()
              .having((e) => e.signIn, 'sign-in', false)
              .having(
                (e) => e.toString(),
                'diagnostics',
                isNot(contains('Fixture diagnostics')),
              ),
        ),
      );
      await File(p.join(home.path, 'network-auth-error')).delete();
      expect((await client.getAgyQuota()).groups.single.name, 'fixture');
    },
  );

  test('quota reports the selected profile and only structured data', () async {
    final otherData = p.join(sandbox.path, 'other-server');
    await install();
    await install(otherData);
    final firstHome = await catalog('first');
    final secondHome = await catalog('second', otherData);
    final first = await hosts['fixture'].ready;
    final second = await MemoryLink.open(otherData);
    try {
      final group = (await first.getAgyQuota()).groups.single;
      expect(group.name, 'first');
      final bucket = group.buckets.single;
      expect(bucket.id, 'weekly');
      expect(bucket.window, 'weekly');
      expect(bucket.remainingFraction, 0.75);
      expect(bucket.resetTime, DateTime.utc(2026, 12, 10, 12));
      expect((await second.client.getAgyQuota()).groups.single.name, 'second');
      expect(events().map((row) => row['cwd']), [
        firstHome.path,
        secondHome.path,
      ]);
      for (final row in events()) {
        final argv = row['argv'] as List;
        expect(argv, hasLength(4));
        expect(argv[0], '--log-file');
        expect(argv[1], isA<String>());
        expect(argv.sublist(2), ['usage', '--json']);
        await expectExited(row['pid'] as int);
      }
    } finally {
      await second.server.shutdown();
    }
  });

  test('quota reports sign-in, invalid output, and an older server', () async {
    final client = await hosts['fixture'].ready;
    await expectLater(
      client.getAgyQuota(),
      throwsA(
        isA<AgyUnavailable>().having((e) => e.notInstalled, 'missing', true),
      ),
    );
    await install();
    final home = await catalog('fixture');
    await File(p.join(home.path, 'require-sign-in')).create();
    await expectLater(
      client.getAgyQuota(),
      throwsA(isA<AgyUnavailable>().having((e) => e.signIn, 'sign-in', true)),
    );
    await File(p.join(home.path, 'require-sign-in')).delete();
    await File(p.join(home.path, 'fail-usage')).create();
    await expectLater(
      client.getAgyQuota(),
      throwsA(
        isA<AgyUnavailable>()
            .having((e) => e.signIn, 'sign-in', false)
            .having(
              (e) => e.toString(),
              'diagnostics',
              isNot(contains('Fixture diagnostics')),
            ),
      ),
    );
    connector.links.single.server.peer.handlers.remove(RemoteProtocol.agyQuota);
    await expectLater(
      client.getAgyQuota(),
      throwsA(
        isA<RemoteException>().having(
          (e) => e.code,
          'code',
          RpcError.methodNotFound,
        ),
      ),
    );
    expect(events(), hasLength(2));
    for (final row in events()) {
      await expectExited(row['pid'] as int);
    }
  });

  test('cancelling or closing the RPC peer reaps a pending probe', () async {
    await install();
    final home = await catalog('fixture');
    await File(p.join(home.path, 'wait-models')).create();
    final client = await hosts['fixture'].ready;
    final cancel = Completer<void>();
    final expected = expectLater(
      client.listAgyModels(cancel: cancel.future),
      throwsA(isA<RpcCancelled>()),
    );
    await until(() => events().length == 1);
    final first = pidAt(0);
    cancel.complete();
    await expected;
    await expectExited(first);

    final lost = expectLater(client.listAgyModels(), throwsA(isA<RpcClosed>()));
    await until(() => events().length == 2);
    final second = pidAt(1);
    final link = connector.links.single;
    await link.drop();
    await link.server.shutdown();
    await lost;
    await expectExited(second);
  });

  test(
    'quota cancellation, timeout and disconnect reap pending children',
    () async {
      await install();
      final home = await catalog('fixture');
      await File(p.join(home.path, 'wait-usage')).create();
      final link = await MemoryLink.open(
        dataDir,
        agyRuntime: ServerAgyRuntime(
          dataRoot: dataDir,
          probeTimeout: const Duration(seconds: 3),
        ),
      );
      addTearDown(link.server.shutdown);

      final cancel = Completer<void>();
      final cancelled = expectLater(
        link.client.getAgyQuota(cancel: cancel.future),
        throwsA(isA<RpcCancelled>()),
      );
      await until(() => events().length == 1);
      cancel.complete();
      await cancelled;
      await expectExited(pidAt(0));

      await expectLater(
        link.client.getAgyQuota(),
        throwsA(
          isA<AgyUnavailable>().having(
            (e) => e.message,
            'message',
            contains('quota discovery timed out'),
          ),
        ),
      );
      await expectExited(pidAt(1));

      final disconnected = expectLater(
        link.client.getAgyQuota(),
        throwsA(isA<RpcClosed>()),
      );
      await until(() => events().length == 3);
      await link.drop();
      await link.server.shutdown();
      await disconnected;
      await expectExited(pidAt(2));
    },
  );

  test('timed-out model probe reaps its child', () async {
    await install();
    final home = await catalog('fixture');
    await File(p.join(home.path, 'wait-models')).create();
    final link = await MemoryLink.open(
      dataDir,
      agyRuntime: ServerAgyRuntime(
        dataRoot: dataDir,
        probeTimeout: const Duration(seconds: 2),
      ),
    );
    addTearDown(link.server.shutdown);
    await expectLater(
      link.client.listAgyModels(),
      throwsA(
        isA<AgyUnavailable>().having(
          (e) => e.message,
          'message',
          contains('timed out'),
        ),
      ),
    );
    await expectExited(pidAt(0));
  });

  test(
    'host process opens, writes history, and resumes without a new session',
    () async {
      await install();
      final first = await start();
      final answer = await turn(first, 'first fixture message');
      expect(answer['subtype'], 'success');
      final id = answer['session_id'] as String;
      final process = pidAt(0);
      expect(events().first, containsPair('cwd', root));
      expect(events().first, containsPair('updater', 'true'));
      final home = p.join(dataDir, 'antigravity', 'home');
      expect(events().first['argv'], [
        'acp',
        '--disable-telemetry',
        '--gemini-dir',
        home,
      ]);
      expect(
        events().singleWhere((row) => row['method'] == 'session/new')['params'],
        containsPair('additionalDirectories', [root]),
      );
      expect(
        events()
            .where((row) => row['method'] == 'session/set_config_option')
            .map((row) => (row['params'] as Map)['value']),
        containsAll(['fixture-model', 'low']),
      );
      first.close();
      await first.exited;
      expect(await alive(process), isFalse);

      final config = Directory(p.join(configDir, 'projects'));
      final record = config
          .listSync(recursive: true)
          .whereType<File>()
          .singleWhere((file) => p.basename(file.path) == '$id.jsonl');
      expect(
        await record.readAsString(),
        allOf(contains('host fixture reply'), contains('antigravity-session')),
      );

      final other = await Directory(p.join(sandbox.path, 'other')).create();
      await expectLater(
        start(resume: id, path: other.path),
        throwsA(
          isA<ClaudeUnavailable>().having(
            (e) => e.message,
            'message',
            contains('another project'),
          ),
        ),
      );
      final alias = await Link(p.join(sandbox.path, 'linked p')).create(root);
      final second = await start(resume: id, path: alias.path);
      expect((await turn(second, 'second fixture message'))['session_id'], id);
      final resumed = events().singleWhere(
        (row) => row['method'] == 'session/resume',
      );
      expect(resumed['params'], containsPair('sessionId', 'fixture-session'));
      expect(
        events().where((row) => row['method'] == 'session/new'),
        hasLength(1),
      );
      second.close();
      await second.exited;
      expect(await alive(pidAt(1)), isFalse);
    },
  );

  test('handoff snapshots are written beside the remote ACP session', () async {
    const session = '12345678-0000-0000-0000-000000000001';
    await install();
    await File(p.join(root, 'report-compact-usage')).create();
    final first = await start();
    addTearDown(first.close);
    final id = (await turn(first, 'already known'))['session_id'] as String;
    final process = pidAt(0);
    first.close();
    await first.exited;
    expect(await alive(process), isFalse);

    final record = Directory(p.join(configDir, 'projects'))
        .listSync(recursive: true)
        .whereType<File>()
        .singleWhere((file) => p.basename(file.path) == '$id.jsonl');
    final previous =
        (jsonDecode(record.readAsLinesSync().last) as Map)['syncedUuid'];
    record.writeAsStringSync(
      '${jsonEncode({
        'type': 'assistant',
        'uuid': 'other-kernel-last',
        'parentUuid': previous,
        'sessionId': id,
        'message': {'role': 'assistant', 'content': '${'remote answer ' * 1500}Remote conclusion'},
      })}\n',
      mode: FileMode.append,
    );
    final second = await start(resume: id);
    addTearDown(second.close);
    expect((await turn(second, 'continue on this host'))['subtype'], 'success');
    final resumed = pidAt(1);
    final prompts = events().where((row) => row['method'] == 'session/prompt');
    final preview =
        ((prompts.last['params'] as Map)['prompt'] as List).first['text']
            as String;
    final brain = ServerAgyRuntime(dataRoot: dataDir).brainDir;
    final file = Directory(p.join(brain, session, 'scratch'))
        .listSync(recursive: true)
        .whereType<File>()
        .single;
    expect(preview, contains('Remote conclusion'));
    expect(preview, contains(jsonEncode(file.resolveSymbolicLinksSync())));
    expect(
      file.readAsStringSync(),
      contains('${'remote answer ' * 1500}Remote conclusion'),
    );
    expect(file.readAsStringSync(), isNot(contains('already known')));
    second.close();
    await second.exited;
    expect(await alive(resumed), isFalse);
  });

  test('background output is read from the server profile and streamed through RPC', () async {
    const session = '12345678-0000-0000-0000-000000000001';
    await install();
    final decoy = await File(p.join(root, 'report-background-task'))
        .writeAsString('Do not read this project file');
    final log = File(
      p.join(
        dataDir,
        'antigravity',
        'home',
        'antigravity-cli',
        'brain',
        session,
        '.system_generated',
        'tasks',
        'task-4.log',
      ),
    );
    await log.parent.create(recursive: true);
    final transport = await start();
    addTearDown(transport.close);
    final updates = <Map<String, Object?>>[];
    final seen = Completer<void>();
    final result = Completer<Map<String, Object?>>();
    final listening = transport.messages.listen((event) {
      if (event['type'] == 'result') result.complete(event);
      if (event['subtype'] == 'task_updated') {
        updates.add(event);
        if ((event['patch'] as Map)['agy_output'] ==
            'Server-owned task output\n') {
          seen.complete();
        }
      }
    });
    addTearDown(listening.cancel);
    transport.write(userMessage('fixture background'));
    expect(
      (await result.future.timeout(const Duration(seconds: 10)))['subtype'],
      'success',
    );
    final process = pidAt(0);
    await log.writeAsString('Server-owned task output\n');
    await seen.future.timeout(const Duration(seconds: 10));
    expect(updates.single['task_id'], 'toolu_agy_host-background');
    expect(updates.single['patch'], {
      'agy_output': 'Server-owned task output\n',
    });
    expect(jsonEncode(updates), isNot(contains(decoy.uri.toString())));
    transport.close();
    await transport.exited;
    expect(await alive(process), isFalse);
  });

  test('ordinary child steps stream from the server profile into the original tool card', () async {
    const child = '12345678-0000-0000-0000-000000000011';
    await install();
    await File(p.join(root, 'report-child-task')).create();
    final log = File(
      p.join(
        dataDir,
        'antigravity',
        'home',
        'antigravity-cli',
        'brain',
        child,
        '.system_generated',
        'logs',
        'transcript.jsonl',
      ),
    );
    await log.parent.create(recursive: true);
    final transport = await start();
    addTearDown(transport.close);
    final result = Completer<Map<String, Object?>>();
    final childSteps = Completer<Map<String, Object?>>();
    final listening = transport.messages.listen((event) {
      if (event['type'] == 'result') result.complete(event);
      if (event['subtype'] == 'subagent_transcript') childSteps.complete(event);
    });
    addTearDown(listening.cancel);
    transport.write(userMessage('fixture child'));
    const timeout = Duration(seconds: 10);
    final completed = await result.future.timeout(timeout);
    expect(completed['subtype'], 'success');
    final process = pidAt(0);
    await log.writeAsString(
      '${jsonEncode({'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'content': 'server child progress'})}\n',
    );
    final update = await childSteps.future.timeout(timeout);
    expect(update['tool_use_id'], 'toolu_agy_host-child');
    expect((update['steps'] as List).single['detail'], 'server child progress');
    final history = Directory(p.join(configDir, 'projects'))
        .listSync(recursive: true)
        .whereType<File>()
        .singleWhere(
          (file) => p.basename(file.path) == '${completed['session_id']}.jsonl',
        );
    expect(
      await history.readAsString(),
      isNot(contains('server child progress')),
    );
    transport.close();
    await transport.exited;
    expect(await alive(process), isFalse);
  });

  test(
    'remote streams live usage while desktop tool approval is pending',
    () async {
      await install();
      await File(p.join(root, 'request-permission')).create();
      final transport = await start();
      addTearDown(transport.close);
      final usage = Completer<Map<String, Object?>>();
      final approval = Completer<String>();
      final denied = Completer<Map<String, Object?>>();
      transport.messages.listen((event) {
        if (event['subtype'] == 'context_usage') usage.complete(event);
        if (event case {
          'type': 'control_request',
          'request_id': final String id,
          'request': {'subtype': 'can_use_tool', 'tool_name': 'Bash'},
        }) {
          approval.complete(id);
        }
        if (event['type'] == 'result') denied.complete(event);
      });
      transport.write(userMessage('fixture asks approval'));
      const timeout = Duration(seconds: 10);
      final id = await approval.future.timeout(timeout);
      final live = await usage.future.timeout(timeout);
      expect(live['model'], 'fixture-model');
      expect(live['usage'], containsPair('totalTokens', 15000));
      expect(live['usage'], containsPair('maxTokens', 100000));
      expect(denied.isCompleted, isFalse);
      transport.write({
        'type': 'control_response',
        'response': {
          'subtype': 'success',
          'request_id': id,
          'response': {'behavior': 'deny', 'message': 'local fixture refusal'},
        },
      });
      await denied.future.timeout(timeout);
      final permission =
          events().singleWhere(
                (row) => row.containsKey('permission'),
              )['permission']
              as Map;
      expect(permission['outcome'], containsPair('optionId', 'deny'));
      transport.close();
      await transport.exited;
      expect(await alive(pidAt(0)), isFalse);
    },
  );

  for (final auto in [false, true]) {
    final trigger = auto ? 'auto' : 'manual';
    test(
      'remote $trigger compaction restores the host count over RPC',
      () async {
        await install();
        await File(p.join(root, 'report-compact-usage')).create();
        final first = await start();
        addTearDown(first.close);
        final id = (await turn(first, 'first message'))['session_id'] as String;
        final firstPid = pidAt(0);
        first.close();
        await first.exited;
        expect(await alive(firstPid), isFalse);

        final resumed = await start(resume: id);
        addTearDown(resumed.close);
        final sequence = <String>[];
        final boundaries = <Map>[];
        final result = resumed.messages.firstWhere((event) {
          if (event['subtype'] == 'compact_boundary') {
            boundaries.add(event['compact_metadata'] as Map);
            sequence.add('boundary');
          }
          if (event['type'] == 'assistant' &&
              jsonEncode(event['message'])
                  .contains('Reply after host compaction')) {
            sequence.add('reply');
          }
          return event['type'] == 'result';
        });
        resumed.write(
          userMessage(auto ? 'Trigger host auto compaction' : '/compact'),
        );
        expect(
          await result.timeout(const Duration(seconds: 10)),
          containsPair('is_error', false),
        );
        final metadata = boundaries.single;
        expect(sequence, auto ? ['boundary', 'reply'] : ['boundary']);
        expect(metadata['trigger'], trigger);
        expect(metadata['pre_tokens'], 50000);
        expect(
          metadata['post_tokens'],
          auto ? 19000 : inExclusiveRange(0, 50000),
        );
        expect(metadata['context_window'], 100000);
        expect(
          events().where((row) => row['method'] == 'session/resume'),
          hasLength(1),
        );
        final resumedPid = pidAt(1);
        resumed.close();
        await resumed.exited;
        expect(await alive(resumedPid), isFalse);

        final reopened = await start(resume: id);
        addTearDown(reopened.close);
        final reply = reopened.messages.firstWhere(
          (event) => event['type'] == 'control_response',
        );
        reopened.write({
          'type': 'control_request',
          'request_id': 'context',
          'request': {'subtype': 'get_context_usage'},
        });
        final usage = ((await reply)['response'] as Map)['response'] as Map;
        expect(usage['totalTokens'], metadata['post_tokens']);
        expect(usage['maxTokens'], 100000);
        expect(events().where((row) => row.containsKey('pid')), hasLength(2));
      },
    );
  }

  test(
    'sign-in error on resume does not start a new session or authenticate',
    () async {
      await install();
      final first = await start();
      final id = (await turn(first, 'first message'))['session_id'] as String;
      first.close();
      await first.exited;
      expect(await alive(pidAt(0)), isFalse);

      await File(p.join(root, 'require-sign-in')).create();
      final resumed = await start(resume: id);
      final result = await turn(resumed, 'second message');
      expect(result, containsPair('agy_error', 'sign_in_required'));
      expect(result['result'], contains('on the SSH host'));
      expect(
        events().where((row) => row['method'] == 'session/new'),
        hasLength(1),
      );
      expect(events().where((row) => row['method'] == 'authenticate'), isEmpty);
      resumed.close();
      await resumed.exited;
      expect(await alive(pidAt(1)), isFalse);
    },
  );

  test(
    'headless Linux uses file token storage without changing desktop hosts',
    () {
      Map<String, String> effective(
        Map<String, String> base, {
        bool linux = true,
      }) => ServerAgyRuntime.processEnvironment(base, linux: linux);
      const key = 'AGY_CLI_FORCE_FILE_TOKEN_STORAGE';
      final original = {
        'HOME': '/fixture',
        'AGY_CLI_DISABLE_AUTO_UPDATE': 'false',
      };
      expect(effective(original), {
        ...original,
        key: '1',
        'AGY_CLI_DISABLE_AUTO_UPDATE': 'true',
      });
      expect(original.containsKey(key), isFalse);
      expect(
        effective({'WAYLAND_DISPLAY': 'wayland-0'}).containsKey(key),
        isFalse,
      );
      expect(effective({'DISPLAY': ':0'}).containsKey(key), isFalse);
      expect(effective({}, linux: false).containsKey(key), isFalse);
      expect(effective({key: 'custom'})[key], 'custom');
    },
  );

  test(
    'missing build, invalid marker, and foreign session path do not spawn',
    () async {
      await expectLater(
        start(),
        throwsA(
          isA<ClaudeUnavailable>().having(
            (e) => e.message,
            'message',
            contains('not installed'),
          ),
        ),
      );
      await expectLater(
        start(path: p.join(root, 'missing')),
        throwsA(isA<ClaudeFolderGone>()),
      );
      final client = connector.links.single.client;
      await expectLater(
        client.startAgy(AgyLaunch(cwd: root, resume: '../../record')),
        throwsA(
          isA<RemoteException>().having(
            (e) => e.code,
            'code',
            RpcError.invalidParams,
          ),
        ),
      );
      await install();
      await File(p.join(dataDir, 'antigravity', 'bin', 'current'))
          .writeAsString('../1.0.0');
      await expectLater(start(), throwsA(isA<ClaudeUnavailable>()));
      expect(trace.existsSync(), isFalse);
    },
  );

  for (final useSlash in [false, true]) {
    test(
      'chat drives ACP Plan over RPC via ${useSlash ? '/plan' : 'the picker'}',
      () async {
        await install();
        await catalog('chat');
        final host = hosts['fixture'];
        final client = await host.ready;
        host.publishAgyModels(client, await client.listAgyModels());
        final handlers = connector.links.single.server.peer.handlers;
        final startAgy = handlers[RemoteProtocol.agyStart]!;
        final launches = <Map<String, Object?>>[];
        handlers[RemoteProtocol.agyStart] = (params, call) {
          launches.add((params as Map).cast<String, Object?>());
          return startAgy(params, call);
        };
        final kernel = ClaudeCodeKernel(
          MockKernels.claudeCode,
          KernelContext(cwd: RemoteLocation.of('fixture', root)),
          start: startClaude,
          providers: ModelProviders.memory(),
        );
        var disposed = false;
        addTearDown(() async {
          if (!disposed) kernel.dispose();
          await kernel.stopped;
        });
        final model = kernel.model.options.singleWhere(
          (o) => o.label == 'Fixture Fast',
        );
        kernel.effort.select(model.id, 'high');
        final finished = kernel.events.firstWhere(
          (event) => event is TurnEnded,
        );
        kernel.send(const KernelTurn(id: 'first', text: 'check selected ACP'));
        final result =
            await finished.timeout(const Duration(seconds: 10)) as TurnEnded;
        expect(result.interrupted, isFalse);
        expect(launches.single, containsPair('cwd', root));
        expect(launches.single, containsPair('model', 'chat-fast'));
        expect(launches.single, containsPair('effort', 'high'));
        expect(
          events()
              .where((row) => row['method'] == 'session/prompt')
              .single['params']
              .toString(),
          contains('check selected ACP'),
        );
        await Future<void>.delayed(Duration.zero);
        if (useSlash) {
          expect(
            kernel.commands.where((command) => command.name == 'plan'),
            hasLength(1),
          );
        } else {
          kernel.mode.select('plan');
        }
        final planned = kernel.events.firstWhere((event) => event is TurnEnded);
        kernel.send(
          KernelTurn(
            id: 'planning',
            text: '${useSlash ? '/plan ' : ''}Analyze the change',
          ),
        );
        final planResult =
            await planned.timeout(const Duration(seconds: 10)) as TurnEnded;
        expect(planResult.interrupted, isFalse);
        final sessionTraffic = events().where(
          (row) =>
              row['method'] == 'session/set_mode' ||
              row['method'] == 'session/prompt',
        );
        expect(sessionTraffic.map((row) => row['method']), [
          'session/prompt',
          'session/set_mode',
          'session/prompt',
        ]);
        expect(
          sessionTraffic.elementAt(1)['params'],
          containsPair('modeId', 'plan'),
        );
        expect(
          sessionTraffic.last['params'].toString(),
          contains('Analyze the change'),
        );
        expect(
          sessionTraffic.last['params'].toString(),
          isNot(contains('/plan')),
        );
        expect(kernel.mode.selected, 'plan');
        final child = pidAt(0);
        // Let the synchronous kernel event dispatch finish before closing it.
        await Future<void>.delayed(Duration.zero);
        disposed = true;
        kernel.dispose();
        await kernel.stopped;
        await expectExited(child);
      },
    );
  }

  test(
    'old server tells the desktop to update instead of starting locally',
    () async {
      await hosts['fixture'].ready;
      connector.links.single.server.peer.handlers.remove(
        RemoteProtocol.agyStart,
      );
      await expectLater(
        start(),
        throwsA(
          isA<ClaudeUnavailable>().having(
            (e) => e.message,
            'message',
            contains('Update the Nexus SSH server'),
          ),
        ),
      );
      expect(trace.existsSync(), isFalse);
    },
  );

  test('rejected initialization ends the child and reports failure', () async {
    await install();
    await File(p.join(root, 'fail-initialize')).create();
    final transport = await start();
    final answer = await turn(transport, 'message rejected by fixture');
    expect(answer['is_error'], isTrue);
    expect(answer['result'], contains('fixture initialize rejected'));
    transport.close();
    await transport.exited;
    expect(await alive(pidAt(0)), isFalse);
  });

  test('closing the RPC peer reaps an ACP child still initializing', () async {
    await install();
    await File(p.join(root, 'wait-initialize')).create();
    final transport = await start();
    final output = transport.messages.toList();
    transport.write(userMessage('initialization never replies'));
    await until(() => events().any((row) => row['method'] == 'initialize'));
    final process = pidAt(0);
    final link = connector.links.single;
    await link.drop();
    await link.server.shutdown();
    await transport.exited.timeout(const Duration(seconds: 8));
    expect(
      await output,
      contains(
        isA<Map>().having((map) => map['type'], 'type', ClaudeExit.type),
      ),
    );
    expect(await alive(process), isFalse);
  });
}

Map<String, Object?> userMessage(String text) => {
  'type': 'user',
  'message': {
    'role': 'user',
    'content': [
      {'type': 'text', 'text': text},
    ],
  },
};

Future<bool> alive(int pid) async {
  if (Platform.isWindows) {
    final result = await Process.run('tasklist', [
      '/FI',
      'PID eq $pid',
      '/FO',
      'CSV',
      '/NH',
    ]);
    return '${result.stdout}'.contains(',"$pid",');
  }
  return (await Process.run('kill', ['-0', '$pid'])).exitCode == 0;
}
