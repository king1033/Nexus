import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_agent/bao_agent.dart' show AgentPaths, ForeignBrief;
import 'package:bao_remote/acp.dart' show AgyTransportCore;
import 'package:baocode/chat/chat_models.dart'
    show
        AgentItem,
        AssistantTextItem,
        CommandStatus,
        NoticeItem,
        TerminalItem,
        ThinkingItem,
        ToolCallItem;
import 'package:baocode/kernel/acp/acp_connection.dart';
import 'package:baocode/kernel/antigravity/agy_runtime.dart';
import 'package:baocode/kernel/antigravity/agy_transport_io.dart';
import 'package:baocode/kernel/claude_code/claude_code_translator.dart';
import 'package:baocode/kernel/claude_code/claude_code_transport.dart';
import 'package:baocode/kernel/kernel_event.dart';
import 'package:baocode/kernel/kernel_types.dart';
import 'package:baocode/kernel/claude_code/claude_environment.dart';
import 'package:flutter_test/flutter_test.dart';

/// An `agy acp` in memory: answers what the client asks as [onRequest]
/// says, and tells it what [say] is given.
class FakeAgent implements AcpTransport {
  FakeAgent(this.onRequest);

  final Future<Object?> Function(FakeAgent agent, String method, Map params)
  onRequest;
  final _out = StreamController<Map<String, Object?>>.broadcast();
  final _exit = Completer<AcpExit>();
  final List<(String, Map)> requests = [];
  final Map<int, Completer<Object?>> _asked = {};
  int _next = 1000;

  @override
  Stream<Map<String, Object?>> get messages => _out.stream;

  @override
  Future<AcpExit> get exited => _exit.future;

  @override
  void write(Map<String, Object?> message) {
    if (message['method'] case final String method) {
      final params = message['params'] as Map? ?? const {};
      requests.add((method, params));
      final id = message['id'];
      if (id == null) {
        unawaited(onRequest(this, method, params));
        return;
      }
      unawaited(
        onRequest(this, method, params).then(
          (result) => _send({'jsonrpc': '2.0', 'id': id, 'result': result}),
          onError: (Object error) => _send({
            'jsonrpc': '2.0',
            'id': id,
            'error': {'code': -32603, 'message': '$error'},
          }),
        ),
      );
      return;
    }
    if (message['id'] case final int id) {
      _asked.remove(id)?.complete(message['result']);
    }
  }

  void _send(Map<String, Object?> message) {
    if (!_out.isClosed) _out.add(message);
  }

  void say(String session, Map<String, Object?> update) => _send({
    'jsonrpc': '2.0',
    'method': 'session/update',
    'params': {'sessionId': session, 'update': update},
  });

  Future<Object?> ask(String method, Map<String, Object?> params) {
    final id = ++_next;
    final done = _asked[id] = Completer();
    _send({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params});
    return done.future;
  }

  @override
  void close() {
    if (_exit.isCompleted) return;
    _exit.complete(const AcpExit(0));
    unawaited(_out.close());
  }
}

class FakeRuntime implements AgyRuntime {
  FakeRuntime(this.agent);

  final FakeAgent Function() agent;
  final List<FakeAgent> started = [];
  final List<String> deleted = [];

  @override
  Future<String?> version() async => '1.5.14';

  @override
  Future<AcpTransport> start(String cwd) async {
    final made = agent();
    started.add(made);
    return made;
  }

  @override
  Future<void> deleteSession(String sessionId) async => deleted.add(sessionId);

  @override
  void warm() {}

  @override
  Future<String> latestVersion() async => '1.5.14';

  @override
  Future<void> install({void Function(double progress)? onProgress}) async {}

  @override
  Future<List<AgyModel>> models({bool refresh = false}) async => const [];

  @override
  String? get signedInAccount => null;

  @override
  Future<AgyQuota> quota({bool refresh = false}) async => const AgyQuota([]);

  @override
  AgyQuota? get cachedQuota => null;

  @override
  Stream<void> get quotaChanges => const Stream.empty();

  @override
  Future<void> signIn({Future<void>? cancel}) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> stopAll() async {}
}

/// The kernel's side: what the transport printed, and answers to what it
/// asks (approvals, hooks).
class Kernel {
  Kernel(
    this.transport, {
    this.allow = true,
    this.answers = const {},
    void Function(Map<String, Object?>)? onMessage,
  }) {
    transport.messages.listen((message) {
      seen.add(message);
      onMessage?.call(message);
      if (message['type'] == 'control_request') {
        final request = message['request'] as Map;
        asked.add(request);
        transport.write({
          'type': 'control_response',
          'response': {
            'subtype': 'success',
            'request_id': message['request_id'],
            'response': switch (request) {
              {'subtype': 'can_use_tool', 'tool_name': 'AskUserQuestion'} => {
                'behavior': 'allow',
                'updatedInput': {
                  ...request['input'] as Map,
                  'answers': answers,
                },
              },
              {'subtype': 'can_use_tool'} => {
                'behavior': allow ? 'allow' : 'deny',
                'message': 'no',
              },
              {
                'subtype': 'mcp_message',
                'message': {'method': 'tools/call', 'id': final Object id},
              } =>
                {
                  'mcp_response': {
                    'jsonrpc': '2.0',
                    'id': id,
                    'result': {
                      'content': [
                        {'type': 'text', 'text': 'page opened'},
                      ],
                    },
                  },
                },
              _ => const <String, Object?>{},
            },
          },
        });
      }
      if (message['type'] == 'result') results.add(message);
    });
  }

  final ClaudeCodeTransport transport;
  final bool allow;

  /// What the user answers to questions, by the question.
  final Map<String, String> answers;
  final List<Map<String, Object?>> seen = [];
  final List<Map> asked = [];
  final List<Map<String, Object?>> results = [];

  Future<void> send(String text, {String? uuid}) async {
    final before = results.length;
    transport.write({
      'type': 'user',
      'uuid': ?uuid,
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': text},
        ],
      },
    });
    while (results.length == before) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}

void main() {
  late Directory home;
  late String cwd;

  setUp(() {
    home = Directory.systemTemp.createTempSync('agy-transport');
    cwd = '${home.path}/project';
    Directory(cwd).createSync();
    ClaudeEnvironment.use({
      'HOME': home.path,
      'CLAUDE_CONFIG_DIR': '${home.path}/.claude',
    });
  });

  tearDown(() {
    ClaudeEnvironment.use(null);
    home.deleteSync(recursive: true);
  });

  List<Map<String, Object?>> lines(String id) {
    final projects = Directory('${home.path}/.claude/projects');
    final file = projects
        .listSync()
        .whereType<Directory>()
        .map((dir) => File('${dir.path}/$id.jsonl'))
        .firstWhere((file) => file.existsSync());
    return [
      for (final line in file.readAsLinesSync())
        (jsonDecode(line) as Map).cast<String, Object?>(),
    ];
  }

  test('ACP search sources match only fresh results and keep reply order', () async {
    const session = 'ed4bae5b-94c4-41c7-8698-fb53c4bc3241';
    final brain = '${home.path}/brain';
    final generated = '$brain/$session/.system_generated';
    final log = File('$generated/logs/transcript.jsonl');
    log.parent.createSync(recursive: true);
    String summary(String query) =>
        'The search for "$query" returned the following summary:';
    void row(int step, String query, String body, {bool truncated = false}) {
      log.writeAsStringSync(
        '${jsonEncode({
          'step_index': step,
          'type': 'GENERIC',
          'status': 'DONE',
          'content': 'Created At: 2026-11-29T17:45:14+08:00\n${summary(query)}\n$body',
          if (truncated) 'truncated_fields': ['content'],
        })}\n',
        mode: FileMode.append,
      );
    }

    row(1, 'missing', 'Sources:\n[1] [Old](https://old.example/page)');
    final step = File('$generated/steps/3/output.txt');
    step.parent.createSync(recursive: true);
    step.writeAsStringSync(
      '${summary('alpha')}\nSources:\n[1] [Alpha](https://alpha.example/page)',
    );
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': session};
        if (method == 'session/prompt') {
          for (final query in ['alpha', 'beta', 'missing']) {
            agent.say(session, {
              'sessionUpdate': 'tool_call',
              'toolCallId': query,
              'name': 'search_web',
              'kind': 'search',
              'status': 'in_progress',
              'rawInput': {'query': query},
            });
          }
          row(2, 'beta', 'Sources:\n[1] [Beta](https://beta.example/page)');
          unawaited(
            Future<void>.delayed(const Duration(milliseconds: 10), () {
              row(3, 'alpha', '<truncated>', truncated: true);
            }),
          );
          for (final query in ['beta', 'alpha', 'missing']) {
            agent.say(session, {
              'sessionUpdate': 'tool_call_update',
              'toolCallId': query,
              'status': 'completed',
            });
          }
          agent.say(session, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'Finished searching.'},
          });
          return {'stopReason': 'end_turn'};
        }
        return {};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
      brainDir: brain,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport);
    await kernel
        .send('Search', uuid: 'source-recovery')
        .timeout(const Duration(seconds: 5));
    final transcript = kernel.seen.map(jsonEncode).toList();
    final beta = transcript.indexWhere((line) => line.contains('beta.example'));
    final alpha = transcript.indexWhere(
      (line) => line.contains('alpha.example'),
    );
    final reply = transcript.indexWhere(
      (line) => line.contains('Finished searching.'),
    );
    expect(beta, greaterThanOrEqualTo(0));
    expect(alpha, greaterThan(beta));
    expect(reply, greaterThan(alpha));
    expect(transcript, isNot(anyElement(contains('old.example'))));
    expect(kernel.results.single['is_error'], isFalse);
  });

  test(
    'ACP evicts the oldest idle connection and resumes its session',
    () async {
      final limit = AgyTransportCore.maxLiveProcesses;
      AgyTransportCore.maxLiveProcesses = 2;
      addTearDown(() => AgyTransportCore.maxLiveProcesses = limit);

      final runtimes = <FakeRuntime>[];
      Future<Kernel> open(String id) async {
        final runtime = FakeRuntime(
          () => FakeAgent(
            (agent, method, params) async => switch (method) {
              'session/new' => {'sessionId': id},
              'session/prompt' => {'stopReason': 'end_turn'},
              _ => {},
            },
          ),
        );
        runtimes.add(runtime);
        final transport = await AgyTransport.start(
          ClaudeLaunch(cwd: cwd),
          runtime: runtime,
        );
        addTearDown(transport.close);
        final kernel = Kernel(transport);
        await kernel.send('Start $id').timeout(const Duration(seconds: 5));
        return kernel;
      }

      final first = await open('first-session');
      await open('second-session');
      await open('third-session');
      await runtimes[0].started.single.exited.timeout(
        const Duration(seconds: 5),
      );
      await first.send('Resume').timeout(const Duration(seconds: 5));
      expect(runtimes[0].started, hasLength(2));
      final resumed = runtimes[0].started.last.requests.singleWhere(
        (r) => r.$1 == 'session/resume',
      );
      expect(resumed.$2['sessionId'], 'first-session');
      await runtimes[1].started.single.exited.timeout(
        const Duration(seconds: 5),
      );
    },
  );

  test('ACP auto memory loads only the project index', () async {
    final paths = AgentPaths(
      home: home.path,
      configDir: '${home.path}/.claude',
    );
    final project = paths.projectDir(Directory(cwd).resolveSymbolicLinksSync());
    final index = File('$project/memory/MEMORY.md');
    index.parent.createSync(recursive: true);
    index.writeAsStringSync('- [Fixture](fact.md) project index');
    File('${index.parent.path}/fact.md').writeAsStringSync('unloaded detail');
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': 'memory-session'};
        if (method == 'session/prompt') {
          final decision = await agent.ask('session/request_permission', {
            'sessionId': 'memory-session',
            'toolCall': {
              'toolCallId': 'memory-write',
              'kind': 'edit',
              'rawInput': {'Path': index.path, 'Content': 'replacement'},
            },
            'options': [
              {'optionId': 'allow', 'kind': 'allow_once', 'name': 'Allow'},
              {'optionId': 'deny', 'kind': 'reject_once', 'name': 'Deny'},
            ],
          });
          expect(((decision as Map)['outcome'] as Map)['optionId'], 'deny');
          return {'stopReason': 'end_turn'};
        }
        return {};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport, allow: false);
    await kernel.send('Continue', uuid: 'remember');
    expect(kernel.asked.single['subtype'], 'can_use_tool');
    expect(kernel.results.single['is_error'], isFalse);
    final created = runtime.started.single.requests
        .singleWhere((r) => r.$1 == 'session/new')
        .$2;
    final appended =
        (((created['_meta'] as Map)['antigravity'] as Map)['systemPrompt']
                as Map)['append']
            as String;
    expect(appended, contains('project index'));
    expect(appended, contains('MEMORY.md'));
    expect(appended, isNot(contains('unloaded detail')));
    expect(index.readAsStringSync(), '- [Fixture](fact.md) project index');
  });

  test(
    'ACP auto memory honors opt-outs and only trusted directory settings',
    () {
      final config = '${home.path}/.claude';
      final environment = {'HOME': home.path, 'CLAUDE_CONFIG_DIR': config};
      final paths = AgentPaths.from(environment);
      final defaultDir = Directory(
        '${paths.projectDir(Directory(cwd).resolveSymbolicLinksSync())}/memory',
      );
      final outside = Directory('${home.path}/outside');
      final local = File('$cwd/.claude/settings.json')..parent.createSync();
      local.writeAsStringSync(
        jsonEncode({'autoMemoryDirectory': outside.path}),
      );

      ForeignBrief brief({
        Map<String, String>? env,
        Map<String, Object?> flag = const {},
        bool prepare = true,
      }) => ForeignBrief.of(
        cwd: cwd,
        environment: env ?? environment,
        flagSettings: flag,
        prepareAutoMemory: prepare,
      );
      final withoutMemory = brief(prepare: false).text;
      expect(brief(flag: {'autoMemoryEnabled': false}).text, withoutMemory);
      expect(
        brief(env: {...environment, 'CLAUDE_CODE_DISABLE_AUTO_MEMORY': '1'})
            .text,
        withoutMemory,
      );
      expect(defaultDir.existsSync(), isFalse);
      expect(outside.existsSync(), isFalse);

      expect(brief().text, contains('MEMORY.md'));
      expect(defaultDir.existsSync(), isTrue);
      expect(outside.existsSync(), isFalse);
      expect(
        brief(flag: {'autoMemoryDirectory': outside.path}).text,
        contains('MEMORY.md'),
      );
      expect(outside.existsSync(), isTrue);
    },
  );

  test(
    'ACP auto memory omits a redirected index',
    () {
      final environment = {
        'HOME': home.path,
        'CLAUDE_CONFIG_DIR': '${home.path}/.claude',
      };
      ForeignBrief brief() => ForeignBrief.of(
        cwd: cwd,
        environment: environment,
        prepareAutoMemory: true,
      );
      final paths = AgentPaths.from(environment);
      final dir = paths.projectDir(Directory(cwd).resolveSymbolicLinksSync());
      final target = File('${home.path}/external.md')
        ..writeAsStringSync('outside marker');
      expect(brief().text, contains('MEMORY.md'));
      final link = Link('$dir/memory/MEMORY.md');
      link.createSync(target.path);
      expect(brief().text, isNot(contains('outside marker')));
      expect(brief().files.where((part) => part.type == 'auto'), isEmpty);
    },
    skip: Platform.isWindows
        ? 'Creating file symlinks requires Windows privileges'
        : false,
  );

  /// An agent that answers a prompt by running a command (asking first)
  /// and saying [reply].
  Future<Object?> Function(FakeAgent, String, Map) agentSaying(
    String reply, {
    bool resumes = true,
  }) => (agent, method, params) async {
    switch (method) {
      case 'initialize':
        return {'protocolVersion': 1};
      case 'session/new':
        return {'sessionId': 'agy-1'};
      case 'session/resume':
        if (!resumes) throw StateError('no such session');
        return {};
      case 'session/set_config_option':
        return {};
      case 'session/prompt':
        final session = params['sessionId'] as String;
        agent.say(session, {
          'sessionUpdate': 'agent_thought_chunk',
          'content': {'type': 'text', 'text': 'thinking'},
        });
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': 'call 1',
          'name': 'run_command',
          'kind': 'execute',
          'status': 'pending',
          'rawInput': {'CommandLine': 'ls', 'toolSummary': 'List files'},
        });
        final answer = await agent.ask('session/request_permission', {
          'sessionId': session,
          'toolCall': {'toolCallId': 'call 1'},
          'options': [
            {'optionId': 'allow', 'kind': 'allow_once', 'name': 'Allow'},
            {'optionId': 'deny', 'kind': 'reject_once', 'name': 'Deny'},
          ],
        });
        final allowed = answer == null
            ? false
            : ((answer as Map)['outcome'] as Map)['optionId'] == 'allow';
        agent.say(session, {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': 'call 1',
          'status': allowed ? 'completed' : 'failed',
          'content': [
            {
              'type': 'content',
              'content': {'type': 'text', 'text': allowed ? 'a.txt' : 'denied'},
            },
          ],
        });
        agent.say(session, {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': reply},
        });
        return {'stopReason': 'end_turn'};
    }
    return {};
  };

  test('command catalog belongs to the bound ACP session', () async {
    final skill = File('$cwd/.claude/skills/project-review/SKILL.md');
    skill.parent.createSync(recursive: true);
    skill.writeAsStringSync(
      '---\nname: project-review\n'
      'description: Review this project\n---\nReview only.',
    );
    const id = 'current';
    Map<String, Object?> catalog(String name) => {
      'sessionUpdate': 'available_commands_update',
      'availableCommands': [
        {
          'name': name,
          'description': 'Inspect changes',
          'input': {'hint': '<file>'},
        },
        {'name': name},
      ],
    };
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        switch (method) {
          case 'session/new':
            agent.say('different', catalog('foreign'));
            agent.say(id, catalog('/inspect'));
            agent.say(id, {
              'sessionUpdate': 'available_commands_update',
              'availableCommands': [],
            });
            return {'sessionId': id};
          case 'session/resume':
            return catalog('resumed');
          case 'session/prompt':
            return {'stopReason': 'end_turn'};
        }
        return {};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport);
    transport.write({
      'type': 'control_request',
      'request_id': 'init-catalog',
      'request': {'subtype': 'initialize'},
    });
    await pumpEventQueue();
    final envelope =
        kernel.seen.firstWhere(
              (message) => message['type'] == 'control_response',
            )['response']
            as Map;
    final initial = (envelope['response'] as Map)['commands'] as List;
    expect(initial.map((entry) => (entry as Map)['name']), [
      'swarm',
      'plan',
      'project-review',
    ]);
    expect(runtime.started, isEmpty);

    List<List> updates() => [
      for (final message in kernel.seen)
        if (message['subtype'] == 'commands_changed')
          message['commands'] as List,
    ];
    await kernel.send('one', uuid: 'catalog-one');
    expect(updates(), hasLength(1));
    final command = updates().single.first as Map;
    expect(command['name'], 'inspect');
    expect(command['argumentHint'], '<file>');
    expect(updates().single.map((entry) => (entry as Map)['name']), [
      'inspect',
      'plan',
      'project-review',
    ]);

    final agent = runtime.started.single;
    agent.say('different', catalog('other'));
    agent.say(id, catalog('/inspect'));
    agent.say(id, {
      'sessionUpdate': 'available_commands_update',
      'availableCommands': [],
    });
    await pumpEventQueue();
    expect(updates(), hasLength(1));
    agent.close();
    await pumpEventQueue();
    await kernel.send('two', uuid: 'catalog-two');
    expect(
      runtime.started.last.requests.map((request) => request.$1),
      contains('session/resume'),
    );
    expect(updates(), hasLength(2));
    expect(updates().last.map((entry) => (entry as Map)['name']), [
      'resumed',
      'plan',
      'project-review',
    ]);
  });

  test(
    'bare /plan confirms ACP mode without prompting or replaying it',
    () async {
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method == 'session/new') return {'sessionId': 's'};
          if (method == 'session/prompt') return {'stopReason': 'end_turn'};
          return {};
        }),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd),
        runtime: runtime,
      );
      addTearDown(transport.close);
      final kernel = Kernel(transport);
      await kernel.send('/plan', uuid: 'bare-plan');
      final requests = runtime.started.single.requests;
      expect(requests.where((r) => r.$1 == 'session/set_mode').single.$2, {
        'sessionId': 's',
        'modeId': 'plan',
      });
      expect(requests.map((r) => r.$1), isNot(contains('session/prompt')));
      expect(kernel.results.single['is_error'], isFalse);
      expect((kernel.results.single['usage'] as Map)['input_tokens'], 0);
      expect(kernel.seen.any((e) => e['permissionMode'] == 'plan'), isTrue);
      final id = kernel.results.single['session_id'] as String;
      expect(
        lines(id).singleWhere((e) => e['uuid'] == 'bare-plan')['agyLocalOnly'],
        true,
      );

      await kernel.send('Inspect the controller.');
      expect(
        requests.where((r) => r.$1 == 'session/prompt').single.$2['prompt'],
        [
          {'type': 'text', 'text': 'Inspect the controller.'},
        ],
      );
    },
  );

  for (final refused in [false, true]) {
    test(
      '/plan with a task makes a separate guarded turn (refused: $refused)',
      () async {
        final first = Completer<void>();
        final finish = Completer<void>();
        final runtime = FakeRuntime(
          () => FakeAgent((agent, method, params) async {
            if (method == 'session/new') return {'sessionId': 's'};
            if (method == 'session/set_mode' && refused) {
              throw StateError('Method not supported');
            }
            if (method == 'session/prompt') {
              if (!first.isCompleted) {
                first.complete();
                await finish.future;
              }
              return {'stopReason': 'end_turn'};
            }
            return {};
          }),
        );
        final transport = await AgyTransport.start(
          ClaudeLaunch(cwd: cwd),
          runtime: runtime,
        );
        addTearDown(transport.close);
        final kernel = Kernel(transport);
        void send(String id, String text, {bool attach = false}) =>
            transport.write({
              'type': 'user',
              'uuid': id,
              'priority': 'now',
              'message': {
                'role': 'user',
                'content': [
                  if (attach) ...[
                    {'type': 'text', 'text': '[Image #1]'},
                    {
                      'type': 'image',
                      'source': {
                        'type': 'base64',
                        'media_type': 'image/png',
                        'data': 'eA==',
                      },
                    },
                  ],
                  {'type': 'text', 'text': text},
                ],
              },
            });
        send('first', 'A normal turn');
        await first.future;
        send('plan-task', '/plan Trace the parser', attach: true);
        send('queued', 'One more thing');
        await pumpEventQueue();
        final requests = runtime.started.single.requests;
        expect(requests.where((r) => r.$1 == 'session/prompt'), hasLength(1));
        expect(requests.where((r) => r.$1 == 'session/set_mode'), isEmpty);
        finish.complete();
        await pumpEventQueue();
        expect(kernel.results, hasLength(3));
        expect(kernel.results.skip(1).map((r) => r['is_error']), [
          refused,
          refused,
        ]);
        final turns = requests.where(
          (r) => r.$1 == 'session/set_mode' || r.$1 == 'session/prompt',
        );
        if (refused) {
          expect(turns.map((r) => r.$1), [
            'session/prompt',
            'session/set_mode',
            'session/set_mode',
          ]);
          final id = kernel.results.first['session_id'] as String;
          for (final uuid in ['plan-task', 'queued']) {
            expect(
              lines(id).singleWhere((e) => e['uuid'] == uuid)['agyLocalOnly'],
              true,
            );
          }
          transport.write({
            'type': 'control_request',
            'request_id': 'back-to-agent',
            'request': {'subtype': 'set_permission_mode', 'mode': 'default'},
          });
          await kernel.send('The next Agent task');
          expect(turns.last.$2['prompt'], [
            {'type': 'text', 'text': 'The next Agent task'},
          ]);
        } else {
          expect(turns.map((r) => r.$1), [
            'session/prompt',
            'session/set_mode',
            'session/prompt',
            'session/prompt',
          ]);
          expect(turns.elementAt(2).$2['prompt'], [
            {'type': 'text', 'text': 'Trace the parser'},
            {'type': 'text', 'text': '\n[Image #1]'},
            {'type': 'image', 'mimeType': 'image/png', 'data': 'eA=='},
          ]);
        }
      },
    );
  }

  for (final rejectsPlan in [false, true]) {
    test(
      'ACP Plan ${rejectsPlan ? 'fails closed' : 'switches before prompting'}',
      () async {
        final runtime = FakeRuntime(
          () => FakeAgent((agent, method, params) async {
            if (method == 'session/new') return {'sessionId': 's'};
            if (method == 'session/set_mode' && rejectsPlan) {
              throw StateError('Method not supported');
            }
            return {'stopReason': 'end_turn'};
          }),
        );
        final transport = await AgyTransport.start(
          ClaudeLaunch(cwd: cwd, permissionMode: 'plan'),
          runtime: runtime,
        );
        addTearDown(transport.close);
        final kernel = Kernel(transport);
        await kernel.send('Investigate the change');
        final requests = runtime.started.single.requests;
        expect(requests.where((r) => r.$1 == 'session/set_mode').single.$2, {
          'sessionId': 's',
          'modeId': 'plan',
        });
        final methods = requests.map((r) => r.$1);
        if (rejectsPlan) {
          expect(methods, isNot(contains('session/prompt')));
          expect(kernel.results.single['is_error'], true);
        } else {
          expect(
            methods,
            containsAllInOrder(['session/set_mode', 'session/prompt']),
          );
          expect(kernel.results.single['is_error'], false);
        }
      },
    );
  }

  for (final text in ['Plan', '/plan Check the files']) {
    test(
      'ACP Plan cancellation during the mode switch for $text never prompts',
      () async {
        final switching = Completer<void>();
        final switched = Completer<void>();
        final runtime = FakeRuntime(
          () => FakeAgent((agent, method, params) async {
            if (method == 'session/new') return {'sessionId': 's'};
            if (method == 'session/set_mode') {
              switching.complete();
              await switched.future;
            }
            return {};
          }),
        );
        final transport = await AgyTransport.start(
          ClaudeLaunch(
            cwd: cwd,
            permissionMode: text == 'Plan' ? 'plan' : 'default',
          ),
          runtime: runtime,
        );
        addTearDown(transport.close);
        final kernel = Kernel(transport);
        final finished = kernel.send(text);
        await switching.future;
        transport.write({
          'type': 'control_request',
          'request_id': 'stop',
          'request': {'subtype': 'interrupt'},
        });
        switched.complete();
        await finished;
        expect(
          runtime.started.single.requests.map((r) => r.$1),
          isNot(contains('session/prompt')),
        );
        expect(kernel.results.single['subtype'], 'error_during_execution');
      },
    );
  }

  test('ACP Plan presents its own write and requires explicit start', () async {
    const session = '12345678-1234-1234-1234-123456789abc';
    final brain = Directory('${home.path}/brain');
    final file = File('${brain.path}/$session/implementation_plan.md');
    file.parent.createSync(recursive: true);
    final foreign = File('${brain.path}/another/implementation_plan.md');
    foreign.parent.createSync(recursive: true);
    var promptCount = 0;
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': session};
        if (method == 'session/prompt' && ++promptCount <= 2) {
          for (final (index, target) in [file, foreign].indexed) {
            final text = '# Plan $promptCount.$index';
            target.writeAsStringSync(text);
            agent.say(session, {
              'sessionUpdate': 'tool_call',
              'toolCallId': 'write-$promptCount-$index',
              'kind': 'edit',
              'status': 'completed',
              'rawInput': {'Path': target.path, 'Content': text},
            });
          }
        }
        return {'stopReason': 'end_turn'};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, permissionMode: 'plan'),
      runtime: runtime,
      brainDir: brain.path,
    );
    addTearDown(transport.close);
    var seq = 0;
    final translator = ClaudeTranslator(emit: (_) {}, nextSeq: () => ++seq);
    final kernel = Kernel(transport, onMessage: translator.translate);
    await kernel.send('Make a plan');
    expect(translator.awaitingPlan?.text, '# Plan 1.0');
    transport.write({
      'type': 'control_request',
      'request_id': 'mode',
      'request': {'subtype': 'set_permission_mode', 'mode': 'acceptEdits'},
    });
    await kernel.send('Make the changes smaller');
    expect(translator.awaitingPlan?.text, '# Plan 2.0');
    final requests = runtime.started.single.requests;
    expect(
      requests
          .where((r) => r.$1 == 'session/set_mode')
          .map((r) => r.$2['modeId']),
      ['plan'],
    );
    final finished = transport.messages.firstWhere(
      (m) => m['type'] == 'result',
    );
    transport.write({
      'type': 'user',
      'agy_start_plan': true,
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'Start building'},
        ],
      },
    });
    await finished;
    final modeRequests = requests.where((r) => r.$1 == 'session/set_mode');
    expect(modeRequests.map((r) => r.$2['modeId']), ['plan', 'default']);
    expect(requests.indexOf(modeRequests.last), lessThan(requests.length - 1));
    expect(kernel.results.last['is_error'], false);
  });

  for (final outcome in [
    'success',
    'delayed',
    'stale',
    'rewrite',
    'failed',
    'cancelled',
    'disconnect',
  ]) {
    test('ACP /compact $outcome keeps history consistent', () async {
      const session = '12345678-1234-1234-1234-123456789abc';
      const id = '12345678-1234-1234-1234-123456789abd';
      final brain = '${home.path}/brain';
      final log = File(
        '$brain/$session/.system_generated/logs/transcript.jsonl',
      );
      String checkpoint(String text) =>
          '${jsonEncode({'type': 'CHECKPOINT', 'status': 'DONE', 'content': text})}\n';
      log.parent.createSync(recursive: true);
      log.writeAsStringSync(checkpoint('Previous summary'));
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method == 'session/new') return {'sessionId': session};
          if (method != 'session/prompt') return {};
          final first = (params['prompt'] as List).first as Map;
          if (first['text'] != '/compact') {
            agent.say(session, {
              'sessionUpdate': 'usage_update',
              'used': 50000,
              'size': 100000,
            });
            return {'stopReason': 'end_turn'};
          }
          agent.say(session, {
            'sessionUpdate': 'usage_update',
            'used': 70000,
            'size': 100000,
          });
          void writeCheckpoint() => log.writeAsStringSync(
            checkpoint('Fresh compact summary'),
            mode: outcome == 'rewrite' ? FileMode.write : FileMode.append,
          );
          if (outcome == 'delayed') {
            Timer(const Duration(milliseconds: 50), writeCheckpoint);
          } else if (outcome != 'stale') {
            writeCheckpoint();
          }
          if (outcome == 'failed') {
            throw StateError('fixture compaction failed');
          }
          if (outcome == 'disconnect') agent.close();
          return {
            'stopReason': outcome == 'cancelled' ? 'cancelled' : 'end_turn',
          };
        }),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, resume: id),
        runtime: runtime,
        brainDir: brain,
      );
      addTearDown(transport.close);
      final activity = <KernelActivityKind?>[];
      var seq = 0;
      final translator = ClaudeTranslator(
        emit: (event) {
          if (event is ActivityReported) activity.add(event.activity?.kind);
        },
        nextSeq: () => ++seq,
      );
      final kernel = Kernel(transport, onMessage: translator.translate);
      await kernel.send('Previous conversation');
      final liveBefore = kernel.seen
          .where((m) => m['subtype'] == 'context_usage')
          .length;
      expect(liveBefore, 1);
      await kernel.send('/compact');
      expect(
        kernel.seen.where((m) => m['subtype'] == 'context_usage'),
        hasLength(liveBefore),
      );
      expect(
        activity,
        containsAllInOrder([KernelActivityKind.compacting, null]),
      );
      final rows = lines(id);
      final boundaries = rows.where(
        (row) => row['subtype'] == 'compact_boundary',
      );
      final summaries = rows.where((row) => row['isCompactSummary'] == true);
      final live = kernel.seen.where(
        (row) => row['subtype'] == 'compact_boundary',
      );
      if (outcome == 'success' || outcome == 'delayed') {
        final boundary = boundaries.single;
        final summary = summaries.single;
        expect(summary['parentUuid'], boundary['uuid']);
        expect(rows.indexOf(summary), rows.indexOf(boundary) + 1);
        expect(summary['isVisibleInTranscriptOnly'], true);
        expect((summary['message'] as Map)['content'], 'Fresh compact summary');
        expect(live.single['uuid'], boundary['uuid']);
        expect((live.single['compact_metadata'] as Map)['pre_tokens'], 50000);
        expect(kernel.results.last['is_error'], false);
      } else {
        expect(boundaries, isEmpty);
        expect(summaries, isEmpty);
        expect(live, isEmpty);
        expect(kernel.results.last['subtype'], 'error_during_execution');
      }
    });
  }

  for (final outcome in [
    'fresh',
    'delayed',
    'drop-only',
    'stale',
    'incomplete',
    'other-session',
    'rewrite',
    'failed',
    'cancelled',
    'disconnect',
  ]) {
    test('ACP auto compaction accepts only a new completed checkpoint ($outcome)', () async {
      const session = '12345678-1234-1234-1234-123456789abc';
      const other = '12345678-1234-1234-1234-123456789acc';
      const id = '12345678-1234-1234-1234-123456789abd';
      final brain = '${home.path}/brain';
      File transcript(String session) =>
          File('$brain/$session/.system_generated/logs/transcript.jsonl');
      final log = transcript(session);
      log.parent.createSync(recursive: true);
      String checkpoint(String text, {String status = 'DONE'}) =>
          '${jsonEncode({'type': 'CHECKPOINT', 'status': status, 'content': text})}\n';
      log.writeAsStringSync(checkpoint('Previous checkpoint'));
      var prompts = 0;
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method == 'session/new') return {'sessionId': session};
          if (method != 'session/prompt') return {};
          final prompt = ++prompts;
          if (prompt == 2) {
            void append() => log.writeAsStringSync(
              checkpoint('New automatic summary'),
              mode: FileMode.append,
            );
            switch (outcome) {
              case 'stale' || 'drop-only':
                break;
              case 'other-session':
                final foreign = transcript(other);
                foreign.parent.createSync(recursive: true);
                foreign.writeAsStringSync(checkpoint('Foreign checkpoint'));
              case 'incomplete':
                log.writeAsStringSync(
                  checkpoint('In progress', status: 'RUNNING') +
                      checkpoint('No newline').trimRight(),
                  mode: FileMode.append,
                );
              case 'rewrite':
                log.writeAsStringSync(
                  checkpoint('Entirely rewritten replacement transcript'),
                );
              case 'delayed':
                Timer(const Duration(milliseconds: 40), append);
              default:
                append();
            }
            if (outcome == 'failed') throw StateError('fixture prompt failed');
            if (outcome == 'cancelled') return {'stopReason': 'cancelled'};
            if (outcome == 'disconnect') agent.close();
          }
          agent.say(session, {
            'sessionUpdate': 'usage_update',
            'used': prompt == 2 && ['delayed', 'drop-only'].contains(outcome)
                ? 19000
                : 50000,
            'size': 100000,
          });
          agent.say(session, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {
              'type': 'text',
              'text': prompt == 1
                  ? 'old answer ' * 2000
                  : 'Ordinary reply $prompt',
            },
          });
          return {'stopReason': 'end_turn'};
        }),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, resume: id, model: 'fixture-model'),
        runtime: runtime,
        brainDir: brain,
      );
      addTearDown(transport.close);
      final events = <KernelEvent>[];
      var seq = 0;
      final translator = ClaudeTranslator(
        emit: events.add,
        nextSeq: () => ++seq,
      );
      final kernel = Kernel(transport, onMessage: translator.translate);
      await kernel.send('First prompt');
      await kernel.send('Second prompt');
      if (outcome != 'disconnect') await kernel.send('Third prompt');
      final rows = lines(id);
      final boundaries = rows.where(
        (row) => row['subtype'] == 'compact_boundary',
      );
      final summaries = rows.where((row) => row['isCompactSummary'] == true);
      final live = kernel.seen.where(
        (row) => row['subtype'] == 'compact_boundary',
      );
      final notes = events
          .whereType<ItemUpserted>()
          .map((e) => e.item)
          .whereType<NoticeItem>()
          .map((item) => item.compaction)
          .nonNulls;
      if (outcome == 'fresh' || outcome == 'delayed') {
        expect(notes.single.auto, isTrue);
        if (outcome == 'delayed') expect(notes.single.after, 19000);
        final boundary = boundaries.single;
        final summary = summaries.single;
        expect(boundary['compactMetadata'], containsPair('trigger', 'auto'));
        expect(
          live.single['compact_metadata'],
          containsPair('trigger', 'auto'),
        );
        expect(
          live.single['compact_metadata'],
          containsPair('pre_tokens', 50000),
        );
        expect(summary['parentUuid'], boundary['uuid']);
        expect(rows.indexOf(summary), rows.indexOf(boundary) + 1);
        expect((summary['message'] as Map)['content'], 'New automatic summary');
        final answer = rows.firstWhere(
          (row) =>
              row['type'] == 'assistant' &&
              jsonEncode(row['message']).contains('Ordinary reply 2'),
        );
        expect(rows.indexOf(answer), greaterThan(rows.indexOf(summary)));
      } else {
        expect(notes, isEmpty);
        expect(boundaries, isEmpty);
        expect(summaries, isEmpty);
        expect(live, isEmpty);
      }
      if (!['failed', 'cancelled', 'disconnect'].contains(outcome)) {
        expect(kernel.results[1]['subtype'], 'success');
      }
    });
  }

  test('cold /compact retains the saved context, not its prompt size', () async {
    const session = '12345678-1234-1234-1234-123456789abc';
    const id = '12345678-1234-1234-1234-123456789abd';
    final brain = '${home.path}/brain';
    final log = File('$brain/$session/.system_generated/logs/transcript.jsonl');
    log.parent.createSync(recursive: true);
    var canResume = true;
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': session};
        if (method == 'session/resume') {
          if (!canResume) throw StateError('fixture session no longer exists');
          agent.say(session, {'sessionUpdate': 'usage_update', 'used': 0});
          return {};
        }
        if (method != 'session/prompt') return {};
        final first = (params['prompt'] as List).first as Map;
        if (first['text'] == '/compact') {
          agent.say(session, {
            'sessionUpdate': 'usage_update',
            'used': 70000,
            'size': 100000,
          });
          log.writeAsStringSync(
            '${jsonEncode({'type': 'CHECKPOINT', 'status': 'DONE', 'content': 'Short summary'})}\n',
          );
        } else if (canResume) {
          agent.say(session, {
            'sessionUpdate': 'usage_update',
            'used': 50000,
            'size': 100000,
          });
          agent.say(session, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': 'old answer ' * 2000},
          });
        }
        return {'stopReason': 'end_turn'};
      }),
    );
    Future<ClaudeCodeTransport> open({String model = 'fixture-model'}) async {
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, resume: id, model: model),
        runtime: runtime,
        brainDir: brain,
      );
      addTearDown(transport.close);
      return transport;
    }

    Future<Map> usage(ClaudeCodeTransport transport) async {
      final reply = transport.messages.firstWhere(
        (event) => event['type'] == 'control_response',
      );
      transport.write({
        'type': 'control_request',
        'request_id': 'context',
        'request': {'subtype': 'get_context_usage'},
      });
      return ((await reply)['response'] as Map)['response'] as Map;
    }

    final first = await open();
    await Kernel(first).send('Previous conversation');
    first.close();
    await first.exited;

    final resumed = await open();
    expect(await usage(resumed), containsPair('totalTokens', 50000));
    final kernel = Kernel(resumed);
    await kernel.send('/compact');
    expect(
      runtime.started.last.requests.map((r) => r.$1),
      contains('session/resume'),
    );
    final boundary =
        kernel.seen.singleWhere(
              (row) => row['subtype'] == 'compact_boundary',
            )['compact_metadata']
            as Map;
    expect(boundary['pre_tokens'], 50000);
    expect(boundary['post_tokens'], inExclusiveRange(0, 50000));
    expect((kernel.results.last['usage'] as Map)['input_tokens'], 0);
    final saved =
        lines(id).singleWhere(
              (row) => row['subtype'] == 'compact_boundary',
            )['compactMetadata']
            as Map;
    expect(saved['postTokens'], boundary['post_tokens']);
    resumed.close();
    await resumed.exited;

    final reopened = await open();
    expect(
      await usage(reopened),
      containsPair('totalTokens', saved['postTokens']),
    );
    expect(await usage(reopened), containsPair('maxTokens', 100000));
    expect(runtime.started, hasLength(2));
    reopened.close();
    await reopened.exited;

    final otherModel = await open(model: 'another-fixture-model');
    expect(await usage(otherModel), containsPair('maxTokens', 0));
    canResume = false;
    await Kernel(otherModel).send('Start a replacement without usage');
    expect(
      runtime.started.last.requests.map((r) => r.$1),
      containsAllInOrder(['session/resume', 'session/new']),
    );
    expect(await usage(otherModel), containsPair('totalTokens', 0));
    expect(await usage(otherModel), containsPair('maxTokens', 0));
  });

  test('slash commands lead and compact keeps its own turn', () async {
    final beforeDone = Completer<void>();
    final compactDone = Completer<void>();
    final started = List.generate(3, (_) => Completer<void>());
    final prompts = <List>[];
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': 's'};
        if (method != 'session/prompt') return {};
        prompts.add(params['prompt'] as List);
        final index = prompts.length - 1;
        started[index].complete();
        if (index == 0) await beforeDone.future;
        if (index == 1) await compactDone.future;
        return {'stopReason': 'end_turn'};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport);
    const note = '<system-reminder>Editor context</system-reminder>';
    void send(String text, {String? priority, bool attach = false}) =>
        transport.write({
          'type': 'user',
          'uuid': text,
          'priority': ?priority,
          'message': {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': note},
              if (attach) {'type': 'text', 'text': '[Image #1]'},
              if (attach)
                {
                  'type': 'image',
                  'source': {
                    'type': 'base64',
                    'media_type': 'image/png',
                    'data': 'eA==',
                  },
                },
              {'type': 'text', 'text': text},
            ],
          },
        });
    send('/swarm review parser', attach: true);
    await started[0].future;
    expect(prompts.single, [
      {'type': 'text', 'text': '/swarm review parser'},
      {'type': 'text', 'text': '\n$note'},
      {'type': 'text', 'text': '\n[Image #1]'},
      {'type': 'image', 'mimeType': 'image/png', 'data': 'eA=='},
    ]);
    send('/compact Keep parser decisions', priority: 'now');
    await pumpEventQueue();
    expect(prompts, hasLength(1));
    beforeDone.complete();
    await started[1].future;
    expect(prompts[1], [
      {'type': 'text', 'text': '/compact Keep parser decisions'},
    ]);
    send('/tmp/work/input.dart', priority: 'now');
    await pumpEventQueue();
    expect(prompts, hasLength(2));
    compactDone.complete();
    await started[2].future;
    expect(prompts[2], [
      {'type': 'text', 'text': note},
      {'type': 'text', 'text': '/tmp/work/input.dart'},
    ]);
    await pumpEventQueue();
    expect(kernel.results, hasLength(3));
  });

  test(
    'a turn: asked for its command, kept as Claude Code keeps one',
    () async {
      final runtime = FakeRuntime(() => FakeAgent(agentSaying('Done.')));
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash', effort: 'high'),
        runtime: runtime,
      );
      final kernel = Kernel(transport);
      await kernel.send('list the files', uuid: 'u1');

      final agent = runtime.started.single;
      final methods = [for (final (method, _) in agent.requests) method];
      expect(methods.take(2), ['initialize', 'session/new']);
      final created = agent.requests[1].$2;
      expect(created['cwd'], cwd);
      final prompt =
          ((created['_meta'] as Map)['antigravity'] as Map)['systemPrompt']
              as Map;
      expect(prompt['append'], contains(ClaudeLaunch.formatting));
      expect(prompt['append'], contains('Preserve the user'));
      final options = [
        for (final (method, params) in agent.requests)
          if (method == 'session/set_config_option')
            '${params['configId']}=${params['value']}',
      ];
      expect(options, ['model=gemini-3.8-flash', 'thought_level=high']);

      final asked = kernel.asked.where((r) => r['subtype'] == 'can_use_tool');
      expect(asked.single['tool_name'], 'Bash');
      expect((asked.single['input'] as Map)['command'], 'ls');
      // Not a question for the user: full access approves it.
      expect(asked.single['requires_user_interaction'], isNull);
      expect(kernel.results.single['subtype'], 'success');

      final id = (kernel.seen.first['session_id'])! as String;
      final kept = lines(id);
      final conversation = [
        for (final line in kept)
          if (line['type'] == 'user' || line['type'] == 'assistant')
            for (final block
                in ((line['message'] as Map)['content'] as List).cast<Map>())
              '${line['type']}:${block['type']}',
      ];
      // The thought shown, not kept.
      expect(conversation, [
        'user:text',
        'assistant:tool_use',
        'user:tool_result',
        'assistant:text',
      ]);
      final use = kept.firstWhere(
        (l) =>
            l['type'] == 'assistant' &&
            (((l['message'] as Map)['content'] as List).first as Map)['type'] ==
                'tool_use',
      );
      final block = (((use['message'] as Map)['content'] as List).first as Map);
      expect(block['id'], 'toolu_agy_call_1');
      expect(block['name'], 'Bash');
      final sync = kept.lastWhere((l) => l['type'] == AgyTransport.syncType);
      expect(sync['agySessionId'], 'agy-1');
      expect(
        sync['syncedUuid'],
        kept.lastWhere((l) => l['uuid'] != null)['uuid'],
      );
      transport.close();
    },
  );

  test('ACP streams context changes before the prompt finishes', () async {
    final reported = Completer<void>();
    final release = Completer<void>();
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': 'active'};
        if (method != 'session/prompt') return {};
        void tell(String session, {int? used, int? size}) => agent.say(
          session,
          {'sessionUpdate': 'usage_update', 'used': ?used, 'size': ?size},
        );
        tell('other-session', used: 90000, size: 90000);
        tell('active', used: 12000);
        tell('active', used: 12000);
        tell('active', used: 0);
        tell('active', size: 100000);
        tell('active', used: 14000);
        reported.complete();
        await release.future;
        return {'stopReason': 'end_turn'};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'fixture-model'),
      runtime: runtime,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport);
    final done = kernel.send('measure while answering');
    await reported.future;
    try {
      await pumpEventQueue();
      expect(kernel.results, isEmpty);
      final updates = kernel.seen.where((m) => m['subtype'] == 'context_usage');
      expect(updates.map((m) => m['model']), everyElement('fixture-model'));
      expect(
        updates.map((m) {
          final usage = m['usage'] as Map;
          return (usage['totalTokens'], usage['maxTokens']);
        }),
        [(12000, 0), (12000, 100000), (14000, 100000)],
      );
    } finally {
      release.complete();
      await done;
    }
  });

  test('switching ACP models invalidates the preceding window', () async {
    var model = '';
    final selecting = Completer<void>();
    final release = Completer<void>();
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': 's'};
        if (method == 'session/set_config_option') {
          final value = params['value'] as String;
          if (value == 'refused') throw StateError('model refused');
          if (value == 'two') {
            agent.say('s', {
              'sessionUpdate': 'usage_update',
              'size': 1000000,
              'used': 90000,
            });
            selecting.complete();
            await release.future;
          }
          model = value;
        }
        if (method == 'session/prompt') {
          agent.say('s', {
            'sessionUpdate': 'usage_update',
            'size': model == 'one' ? 1000000 : 200000,
            'used': 42,
          });
          return {'stopReason': 'end_turn'};
        }
        return {};
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'one'),
      runtime: runtime,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport);
    var request = 0;
    Map? response(String id) => kernel.seen
        .map((message) => message['response'])
        .whereType<Map>()
        .where((reply) => reply['request_id'] == id)
        .firstOrNull;
    String control(String subtype, [Map<String, Object?> fields = const {}]) {
      final id = 'window-${++request}';
      transport.write({
        'type': 'control_request',
        'request_id': id,
        'request': {'subtype': subtype, ...fields},
      });
      return id;
    }

    Future<int> window() async {
      final id = control('get_context_usage');
      await pumpEventQueue();
      return (response(id)!['response'] as Map)['maxTokens'] as int;
    }

    expect(await window(), 0);
    await kernel.send('one');
    expect(await window(), 1000000);
    final switchId = control('set_model', {'model': 'two'});
    await selecting.future;
    expect(response(switchId), isNull);
    expect(await window(), 0);
    expect(
      kernel.seen.where((m) => m['subtype'] == 'context_usage'),
      hasLength(1),
    );
    final sent = kernel.send('two');
    await pumpEventQueue();
    expect(kernel.results, hasLength(1));
    release.complete();
    await sent;
    expect(response(switchId)!['subtype'], 'success');
    expect(await window(), 200000);
    final refusedId = control('set_model', {'model': 'refused'});
    await pumpEventQueue();
    expect(response(refusedId)!['subtype'], 'error');
    expect(await window(), 0);
  });

  test('a command turned down fails, and the turn goes on', () async {
    final runtime = FakeRuntime(() => FakeAgent(agentSaying('Fine.')));
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(transport, allow: false);
    await kernel.send('list the files');
    final results = [
      for (final message in kernel.seen)
        if (message['type'] == 'user' && message['isReplay'] != true)
          ((message['message'] as Map)['content'] as List).first as Map,
    ];
    expect(results.single['is_error'], true);
    expect(kernel.results.single['subtype'], 'success');
    transport.close();
  });

  test('taken up again: resumed, told what another model did since', () async {
    final runtime = FakeRuntime(() => FakeAgent(agentSaying('One.')));
    final first = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(first);
    await kernel.send('first');
    final id = kernel.seen.first['session_id']! as String;
    first.close();

    // Another model's turn, written as Claude Code writes one.
    final file = File(
      Directory('${home.path}/.claude/projects')
          .listSync()
          .whereType<Directory>()
          .map((dir) => '${dir.path}/$id.jsonl')
          .firstWhere((path) => File(path).existsSync()),
    );
    final leaf = lines(id).lastWhere((l) => l['uuid'] != null)['uuid'];
    file.writeAsStringSync(
      '${jsonEncode({
        'type': 'user',
        'uuid': 'claude-u',
        'parentUuid': leaf,
        'sessionId': id,
        'message': {'role': 'user', 'content': 'from claude'},
      })}\n${jsonEncode({
        'type': 'assistant',
        'uuid': 'claude-a',
        'parentUuid': 'claude-u',
        'sessionId': id,
        'message': {
          'role': 'assistant',
          'model': 'claude-opus-5-5',
          'content': [
            {'type': 'text', 'text': 'Claude answered'},
          ],
        },
      })}\n',
      mode: FileMode.append,
    );

    final second = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash', resume: id),
      runtime: runtime,
    );
    final again = Kernel(second);
    await again.send('second');
    final agent = runtime.started.last;
    final methods = [for (final (method, _) in agent.requests) method];
    expect(methods, contains('session/resume'));
    expect(methods, isNot(contains('session/new')));
    final prompt = agent.requests
        .firstWhere((r) => r.$1 == 'session/prompt')
        .$2;
    final blocks = (prompt['prompt'] as List).cast<Map>();
    expect(blocks.first['text'], contains('<system-reminder>'));
    expect(blocks.first['text'], contains('Claude answered'));
    expect(blocks.first['text'], isNot(contains('"first"')));
    expect(blocks.last['text'], 'second');
    second.close();
  });

  for (final outcome in [
    'success',
    'blocked-scratch',
    'cancelled',
    'rejected',
  ]) {
    test('cross-kernel handoff retains the original transcript ($outcome)', () async {
      const session = '12345678-1234-1234-1234-123456789abc';
      final brain = '${home.path}/brain';
      final scratch = '$brain/$session/scratch';
      final requests = <List<Map>>[];
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method == 'session/new') return {'sessionId': session};
          if (method != 'session/prompt') return {};
          requests.add((params['prompt'] as List).cast<Map>());
          if (requests.length == 2) {
            if (outcome == 'cancelled') return {'stopReason': 'cancelled'};
            if (outcome == 'rejected') throw StateError('handoff rejected');
          }
          agent.say(session, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {
              'type': 'text',
              'text': 'Original conversation still works',
            },
          });
          return {'stopReason': 'end_turn'};
        }),
      );
      Future<ClaudeCodeTransport> open([String? id]) async {
        final transport = await AgyTransport.start(
          ClaudeLaunch(cwd: cwd, model: 'fixture-model', resume: id),
          runtime: runtime,
          brainDir: brain,
        );
        addTearDown(transport.close);
        return transport;
      }

      final first = await open();
      final initial = Kernel(first);
      await initial.send('Originally seen');
      final id = initial.seen.first['session_id'] as String;
      first.close();
      await first.exited;
      final source = Directory('${home.path}/.claude/projects')
          .listSync()
          .whereType<Directory>()
          .map((dir) => File('${dir.path}/$id.jsonl'))
          .firstWhere((file) => file.existsSync());
      var parent = lines(id)
          .lastWhere((entry) => entry['uuid'] != null)['uuid'];
      void append(
        String type,
        String uuid,
        Object content, [
        Map<String, Object?> extra = const {},
      ]) {
        source.writeAsStringSync(
          '${jsonEncode({
            'type': type,
            'uuid': uuid,
            'parentUuid': parent,
            'sessionId': id,
            'message': {'content': content},
            ...extra,
          })}\n',
          mode: FileMode.append,
        );
        parent = uuid;
      }

      append('user', 'foreign-u', 'Cross-kernel question');
      final toolResult = 'tool-complete-${'Long result 文🙂 ' * 2000}';
      append('assistant', 'foreign-tool', [
        {
          'type': 'tool_use',
          'id': 'tool-1',
          'name': 'Read',
          'input': {'value': 'tool-input-${'a' * 900}'},
        },
        {'type': 'thinking', 'thinking': 'INTERNAL_TRACE'},
      ]);
      append('user', 'foreign-result', [
        {
          'type': 'tool_result',
          'tool_use_id': 'tool-1',
          'content': [
            {'type': 'text', 'text': toolResult},
            {
              'type': 'image',
              'source': {'type': 'base64', 'data': 'IMAGE_BYTES'},
            },
          ],
        },
      ]);
      append('user', 'foreign-local', 'DO_NOT_REPLAY', {'agyLocalOnly': true});
      append(
        'assistant',
        'foreign-a',
        '${'Long answer 文🙂 ' * 2400}<system-reminder>PROJECT_NOTE</system-reminder>Final foreign answer',
      );
      final before = source.readAsStringSync();
      if (outcome == 'blocked-scratch') {
        final file = File(scratch);
        file.parent.createSync(recursive: true);
        file.writeAsStringSync('Do not overwrite');
      }

      final resumed = await open(id);
      final kernel = Kernel(resumed);
      await kernel.send('Continue the work');
      final preview = requests[1].first['text'] as String;
      expect(preview, contains('Final foreign answer'));
      expect(preview, isNot(contains('Originally seen')));
      expect(preview, isNot(contains('tool-complete-')));
      expect(preview, isNot(contains('DO_NOT_REPLAY')));
      expect(source.readAsStringSync(), startsWith(before));
      if (outcome == 'blocked-scratch') {
        expect(preview, isNot(contains('transcript.jsonl')));
        expect(File(scratch).readAsStringSync(), 'Do not overwrite');
      } else {
        final files = Directory(scratch)
            .listSync(recursive: true)
            .whereType<File>();
        final snapshot = files.single;
        expect(
          preview,
          contains(jsonEncode(snapshot.resolveSymbolicLinksSync())),
        );
        final body = snapshot.readAsStringSync();
        expect(body, contains(toolResult));
        expect(body, contains('tool-input-${'a' * 900}'));
        expect(body, contains('Final foreign answer'));
        for (final omitted in [
          'Originally seen',
          'INTERNAL_TRACE',
          'IMAGE_BYTES',
          'DO_NOT_REPLAY',
          'PROJECT_NOTE',
        ]) {
          expect(body, isNot(contains(omitted)));
        }
      }

      if (outcome == 'cancelled' || outcome == 'rejected') {
        expect(kernel.results.last['subtype'], 'error_during_execution');
        expect(
          lines(id).where((r) => r['type'] == AgyTransport.syncType),
          hasLength(1),
        );
        resumed.close();
        await resumed.exited;
        final retried = Kernel(await open(id));
        await retried.send('Continue again');
        expect(requests[2].first['text'], contains('Final foreign answer'));
        expect(retried.results.single['subtype'], 'success');
      } else {
        expect(kernel.results.last['subtype'], 'success');
        await kernel.send('Continue again');
        expect(requests[2].single['text'], 'Continue again');
      }
    });
  }

  test('a session agy lost: a new one, told all of it', () async {
    final runtime = FakeRuntime(() => FakeAgent(agentSaying('One.')));
    final first = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(first);
    await kernel.send('first');
    final id = kernel.seen.first['session_id']! as String;
    first.close();

    final lost = FakeRuntime(
      () => FakeAgent(agentSaying('Two.', resumes: false)),
    );
    final second = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash', resume: id),
      runtime: lost,
    );
    await Kernel(second).send('second');
    final agent = lost.started.single;
    final methods = [for (final (method, _) in agent.requests) method];
    expect(methods, containsAllInOrder(['session/resume', 'session/new']));
    final prompt = agent.requests
        .firstWhere((r) => r.$1 == 'session/prompt')
        .$2;
    final text = ((prompt['prompt'] as List).first as Map)['text'] as String;
    expect(text, contains('first'));
    expect(text, contains('One.'));
    second.close();
  });

  test('deleted: what agy kept of it goes too', () async {
    final runtime = FakeRuntime(() => FakeAgent(agentSaying('One.')));
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(transport);
    await kernel.send('first');
    final id = kernel.seen.first['session_id']! as String;
    await AgyTransport.forget(id, '${home.path}/.claude', runtime: runtime);
    expect(runtime.deleted, ['agy-1']);
    expect(runtime.started.single.exited, completes);
  });

  test('forget still finds the agy session in a malformed record', () async {
    final runtime = FakeRuntime(() => FakeAgent(agentSaying('One.')));
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(transport);
    await kernel.send('first');
    final id = kernel.seen.first['session_id']! as String;
    final projects = Directory('${home.path}/.claude/projects');
    final file = projects
        .listSync()
        .whereType<Directory>()
        .map((dir) => File('${dir.path}/$id.jsonl'))
        .firstWhere((file) => file.existsSync());
    file.writeAsBytesSync([0xff, 0xfe, ...file.readAsBytesSync()]);
    await AgyTransport.forget(id, '${home.path}/.claude', runtime: runtime);
    expect(runtime.deleted, ['agy-1']);
    expect(runtime.started.single.exited, completes);
  });

  test('a question asked: put to the user, the answer given back', () async {
    Object? filled;
    Future<Object?> agentAsking(
      FakeAgent agent,
      String method,
      Map params,
    ) async {
      if (method != 'session/prompt') {
        return agentSaying('')(agent, method, params);
      }
      final session = params['sessionId'] as String;
      agent.say(session, {
        'sessionUpdate': 'tool_call',
        'toolCallId': 'call_9',
        'name': 'ask_question',
        'kind': 'other',
        'status': 'in_progress',
        'rawInput': {
          'questions': [
            {
              'question': 'Which color?',
              'options': ['Red', 'Blue'],
              'is_multi_select': false,
            },
          ],
        },
      });
      filled = await agent.ask('elicitation/create', {
        'sessionId': session,
        'toolCallId': 'call_9',
        'mode': 'form',
        'message': 'The agent has a question.',
        'requestedSchema': {
          'type': 'object',
          'properties': {
            'q1': {
              'type': 'string',
              'title': 'Which color?',
              'oneOf': [
                {'const': '1', 'title': 'Red'},
                {'const': '2', 'title': 'Blue'},
              ],
            },
            'q1_other': {'type': 'string', 'title': 'Other'},
          },
        },
      });
      agent.say(session, {
        'sessionUpdate': 'tool_call_update',
        'toolCallId': 'call_9',
        'status': 'completed',
      });
      return {'stopReason': 'end_turn'};
    }

    final runtime = FakeRuntime(() => FakeAgent(agentAsking));
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(transport, answers: {'Which color?': 'Blue'});
    await kernel.send('ask me');

    final hello = runtime.started.single.requests.first.$2;
    expect((hello['clientCapabilities'] as Map)['elicitation'], isNotNull);
    final asked = kernel.asked.singleWhere(
      (r) => r['subtype'] == 'can_use_tool',
    );
    expect(asked['tool_name'], 'AskUserQuestion');
    expect(asked['tool_use_id'], 'toolu_agy_call_9');
    expect(filled, {
      'action': 'accept',
      'content': {'q1': '2'},
    });
    final result = kernel.seen.lastWhere(
      (m) => m['type'] == 'user' && m['tool_use_result'] != null,
    );
    expect(result['tool_use_result'], {
      'answers': {'Which color?': 'Blue'},
    });
    expect(kernel.results.single['subtype'], 'success');
    transport.close();
  });

  test('a message folded into the turn running, as the user has it', () async {
    final first = Completer<Object?>();
    Future<Object?> agent(FakeAgent agent, String method, Map params) async {
      if (method != 'session/prompt') {
        return agentSaying('')(agent, method, params);
      }
      final session = params['sessionId'] as String;
      final text = ((params['prompt'] as List).last as Map)['text'];
      if (text == 'build it') {
        agent.say(session, {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': 'Building.'},
        });
        return first.future;
      }
      // As agy does: the prompt before ends at once, this one goes on.
      first.complete({
        'stopReason': 'end_turn',
        'usage': {'inputTokens': 10, 'outputTokens': 1},
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));
      agent.say(session, {
        'sessionUpdate': 'agent_message_chunk',
        'content': {'type': 'text', 'text': 'Built, and tested.'},
      });
      return {
        'stopReason': 'end_turn',
        'usage': {'inputTokens': 5, 'outputTokens': 2},
      };
    }

    final runtime = FakeRuntime(() => FakeAgent(agent));
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(transport);
    final sent = kernel.send('build it', uuid: 'u1');
    while (!kernel.seen.any((m) => m['type'] == 'stream_event')) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    transport.write({
      'type': 'user',
      'uuid': 'u2',
      'priority': 'next',
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'and test it'},
        ],
      },
    });
    await sent;
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(
      runtime.started.single.requests.where((r) => r.$1 == 'session/prompt'),
      hasLength(2),
    );
    expect(kernel.results, hasLength(1));
    expect(kernel.results.single['subtype'], 'success');
    expect((kernel.results.single['usage'] as Map)['input_tokens'], 15);
    expect(
      [
        for (final m in kernel.seen)
          if (m['type'] == 'command_lifecycle') m['command_uuid'],
      ],
      ['u1', 'u2'],
    );
    final id = kernel.seen.first['session_id']! as String;
    final said = [
      for (final line in lines(id))
        if (line['type'] == 'user' || line['type'] == 'assistant')
          (((line['message'] as Map)['content'] as List).first as Map)['text'],
    ];
    expect(said, [
      'build it',
      'Building.',
      'and test it',
      'Built, and tested.',
    ]);
    transport.close();
  });

  test(
    'next messages wait for all foreground tools and start in queue order',
    () async {
      final first = Completer<Object?>();
      final second = Completer<Object?>();
      final toolsSeen = Completer<(FakeAgent, String)>();
      var promptCount = 0;
      Map<String, Object?> tool(String id, String status) => {
        'sessionUpdate': status == 'in_progress'
            ? 'tool_call'
            : 'tool_call_update',
        'toolCallId': id,
        'kind': 'execute',
        'title': id,
        'status': status,
      };
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method != 'session/prompt') {
            return agentSaying('')(agent, method, params);
          }
          final session = params['sessionId'] as String;
          switch (++promptCount) {
            case 1:
              agent.say(session, tool('build', 'in_progress'));
              agent.say(session, tool('lint', 'in_progress'));
              toolsSeen.complete((agent, session));
              return first.future;
            case 2:
              agent.say(session, tool('verify', 'in_progress'));
              first.complete({'stopReason': 'end_turn'});
              return second.future;
            case 3:
              second.complete({'stopReason': 'end_turn'});
              return {'stopReason': 'end_turn'};
            default:
              fail('A queued message was sent twice');
          }
        }),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd),
        runtime: runtime,
      );
      addTearDown(transport.close);
      final kernel = Kernel(transport);
      final finished = kernel.send('first', uuid: 'u1');
      final (agent, session) = await toolsSeen.future.timeout(
        const Duration(seconds: 1),
      );
      await Future<void>.delayed(Duration.zero);
      void queue(String uuid) => transport.write({
        'type': 'user',
        'uuid': uuid,
        'priority': 'next',
        'message': {
          'content': [
            {'type': 'text', 'text': uuid},
          ],
        },
      });
      queue('u2');
      queue('u3');
      queue('cancel-me');
      transport.write({
        'type': 'control_request',
        'request_id': 'cancel',
        'request': {
          'subtype': 'cancel_async_message',
          'message_uuid': 'cancel-me',
        },
      });
      await Future<void>.delayed(Duration.zero);
      expect(promptCount, 1);
      agent.say(session, tool('build', 'completed'));
      await Future<void>.delayed(Duration.zero);
      expect(promptCount, 1);
      agent.say(session, tool('lint', 'completed'));
      await Future<void>.delayed(Duration.zero);
      expect(promptCount, 2);
      agent.say(session, tool('verify', 'completed'));
      await finished.timeout(const Duration(seconds: 2));
      expect(promptCount, 3);
      expect(
        [
          for (final row in kernel.seen)
            if (row['type'] == 'command_lifecycle' && row['state'] == 'started')
              row['command_uuid'],
        ],
        ['u1', 'u2', 'u3'],
      );
    },
  );

  test(
    'child tools stay out of the main text and persisted tool chain',
    () async {
      const child = '12345678-0000-0000-0000-000000000001';
      const unknown = '12345678-0000-0000-0000-000000000002';
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method != 'session/prompt') {
            return agentSaying('')(agent, method, params);
          }
          final session = params['sessionId'] as String;
          void text(String text) => agent.say(session, {
            'sessionUpdate': 'agent_message_chunk',
            'content': {'type': 'text', 'text': text},
          });
          agent.say(session, {
            'sessionUpdate': 'tool_call',
            'toolCallId': 'parent',
            'name': 'invoke_subagent',
            'status': 'completed',
            'rawOutput': {'conversationId': child},
          });
          text('Main ');
          for (final id in ['$child:read', '$unknown/read']) {
            agent.say(session, {
              'sessionUpdate': 'tool_call',
              'toolCallId': id,
              'kind': 'read',
              'status': 'completed',
              'rawOutput': 'only a child result',
            });
          }
          text('answer.');
          return {'stopReason': 'end_turn'};
        }),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd),
        runtime: runtime,
      );
      addTearDown(transport.close);
      final kernel = Kernel(transport, allow: false);
      await kernel.send('test').timeout(const Duration(seconds: 3));
      final children = kernel.seen.where(
        (row) => row['parent_tool_use_id'] != null,
      );
      expect(children.map((row) => row['parent_tool_use_id']), [
        'toolu_agy_parent',
        'toolu_agy_parent',
        'subagent:$unknown',
        'subagent:$unknown',
      ]);
      expect(
        kernel.seen.where(
          (row) => switch (row['event']) {
            {'type': 'message_start'} => true,
            _ => false,
          },
        ),
        hasLength(1),
      );
      final session =
          kernel.seen.firstWhere(
                (row) => row['subtype'] == 'init',
              )['session_id']
              as String;
      final disk = jsonEncode(lines(session));
      expect(disk, contains('Main answer.'));
      expect(
        lines(session).singleWhere(
          (row) => row['agySubagentConversationId'] != null,
        )['agySubagentConversationId'],
        child,
      );
      expect(disk, isNot(contains('only a child result')));
      final options = [
        {'optionId': 'yes', 'kind': 'allow_once'},
        {'optionId': 'no', 'kind': 'reject_once'},
      ];
      Future<Object?> approve(String id) => runtime.started.single
          .ask('session/request_permission', {
            'sessionId': 'agy-1',
            'options': options,
            'toolCall': {
              'toolCallId': id,
              'name': 'run_command',
              'kind': 'execute',
            },
          })
          .timeout(const Duration(seconds: 2));
      expect(await approve('$child:idle'), {
        'outcome': {'outcome': 'selected', 'optionId': 'no'},
      });
      expect(await approve('$unknown:idle'), {
        'outcome': {'outcome': 'cancelled'},
      });
    },
  );

  test('a detached command flushes text and fails once if ACP exits', () async {
    final pending = Completer<Object?>();
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method != 'session/prompt') {
          return agentSaying('')(agent, method, params);
        }
        final session = params['sessionId'] as String;
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': 'detached',
          'name': 'run_command',
          'kind': 'execute',
          'status': 'in_progress',
          'rawInput': {'CommandLine': 'fixture', 'IsDaemon': true},
        });
        agent.say(session, {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': 'Running in background.'},
        });
        return pending.future;
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
    );
    addTearDown(transport.close);
    final flushed = Completer<void>();
    final kernel = Kernel(
      transport,
      onMessage: (row) {
        if (row['event'] case {'type': 'message_stop'}
            when !flushed.isCompleted) {
          flushed.complete();
        }
      },
    );
    final sent = kernel.send('detach');
    await flushed.future.timeout(const Duration(seconds: 10));
    expect(kernel.results, isEmpty);
    expect(
      kernel.seen.singleWhere(
        (row) => row['subtype'] == 'task_started',
      )['stoppable'],
      false,
    );
    expect(
      kernel.seen.where(
        (row) => switch (row['event']) {
          {'type': 'message_stop'} => true,
          _ => false,
        },
      ),
      hasLength(1),
    );
    runtime.started.single.close();
    await sent.timeout(const Duration(seconds: 5));
    pending.complete(null);
    final session =
        kernel.seen.firstWhere((row) => row['subtype'] == 'init')['session_id']
            as String;
    final diskStatus = lines(session)
        .singleWhere((row) => row['agy_background_result'] == true);
    expect(diskStatus['status'], 'failed');
    expect(
      kernel.seen.singleWhere(
        (row) => row['subtype'] == 'task_notification',
      )['status'],
      'failed',
    );
    expect(
      kernel.seen.where(
        (row) => switch (row['tool_use_result']) {
          {'backgroundTaskId': _} => true,
          _ => false,
        },
      ),
      hasLength(1),
    );
  });

  test('ordinary child disk steps follow an acknowledged launch and merge with ACP tools', () async {
    const session = '12345678-0000-0000-0000-000000000010';
    const child = '12345678-0000-0000-0000-000000000011';
    const unrelated = '12345678-0000-0000-0000-000000000012';
    const parent = 'toolu_agy_child_launch';
    final brain = '${home.path}/brain';
    File transcript(String id) =>
        File('$brain/$id/.system_generated/logs/transcript.jsonl');
    final log = transcript(child);
    log.parent.createSync(recursive: true);
    final hidden = transcript(unrelated);
    hidden.parent.createSync(recursive: true);
    hidden.writeAsStringSync(
      '${jsonEncode({'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'content': 'unrelated hidden text'})}\n',
    );
    final knownSteps = Completer<void>();
    final ending = Completer<void>();
    final events = <KernelEvent>[];
    var sequence = 0;
    final translator = ClaudeTranslator(
      emit: events.add,
      nextSeq: () => ++sequence,
    );
    final reply = Completer<Object?>();
    final liveToolSeen = Completer<void>();
    final agentReady = Completer<FakeAgent>();
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': session};
        if (method != 'session/prompt') {
          return agentSaying('')(agent, method, params);
        }
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': 'child_launch',
          'name': 'invoke_subagent',
          'status': 'in_progress',
          'kind': 'other',
          'rawInput': {'Role': 'Reader', 'Prompt': 'Review the sample'},
        });
        agent.say(session, {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': 'child_launch',
          'status': 'in_progress',
          'rawOutput': {'conversationId': child},
        });
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': 'not_metadata',
          'name': 'invoke_subagent',
          'status': 'completed',
          'kind': 'other',
          'rawOutput':
              'A quote from a transcript:\nConversation ID: $unrelated',
        });
        agentReady.complete(agent);
        return reply.future;
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
      brainDir: brain,
    );
    addTearDown(transport.close);
    final kernel = Kernel(
      transport,
      onMessage: (row) {
        translator.translate(row);
        if (row['parent_tool_use_id'] == parent && row['type'] == 'assistant') {
          liveToolSeen.complete();
        }
        if (row['subtype'] == 'subagent_transcript') {
          expect(row['tool_use_id'], parent);
          if (jsonEncode(row).contains('disk-only thought') &&
              !knownSteps.isCompleted) {
            knownSteps.complete();
          }
          if (jsonEncode(row).contains('Final disk reply')) ending.complete();
        }
      },
    );
    final sent = kernel.send('delegate');
    const timeout = Duration(seconds: 6);
    final agent = await agentReady.future.timeout(timeout);
    final plan = jsonEncode({
      'type': 'PLANNER_RESPONSE',
      'step_index': 1,
      'status': 'RUNNING',
      'thinking': 'disk-only thought',
      'tool_calls': [
        for (final n in [1, 1, 5])
          {
            'name': 'read_file',
            'args': {'Path': jsonEncode('/fixture/a.dart'), 'StartLine': n},
          },
      ],
    });
    log.writeAsStringSync('$plan\n');
    await knownSteps.future.timeout(timeout);
    const childTool = '$child:live_read';
    agent.say(session, {
      'sessionUpdate': 'tool_call',
      'toolCallId': childTool,
      'name': 'read_file',
      'kind': 'read',
      'status': 'in_progress',
      'rawInput': {
        'Path': '/fixture/a.dart',
        'StartLine': 1,
        'toolSummary': 'Read the sample',
      },
      'locations': [
        {'path': '/fixture/a.dart'},
      ],
    });
    await liveToolSeen.future.timeout(timeout);
    AgentItem card() =>
        events
                .whereType<ItemUpserted>()
                .where((row) => row.id == parent)
                .last
                .item
            as AgentItem;
    expect(
      card().children.whereType<ThinkingItem>().single.text,
      'disk-only thought',
    );
    expect(card().children.whereType<ToolCallItem>(), hasLength(3));
    agent.say(session, {
      'sessionUpdate': 'tool_call_update',
      'toolCallId': childTool,
      'status': 'completed',
      'rawOutput': 'only on ACP',
    });
    agent.say(session, {
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'child_launch',
      'status': 'completed',
      'rawOutput': 'Started subagent conversationId: $child',
    });
    reply.complete({'stopReason': 'end_turn'});
    await sent.timeout(timeout);
    final finalLine = jsonEncode({
      'type': 'PLANNER_RESPONSE',
      'step_index': 2,
      'status': 'DONE',
      'content': 'Final disk reply',
    });
    log.writeAsStringSync('$finalLine\n', mode: FileMode.append);
    await ending.future.timeout(timeout);
    expect(
      card().children.whereType<AssistantTextItem>().single.text,
      'Final disk reply',
    );
    expect(card().children.whereType<ToolCallItem>(), hasLength(3));
    expect(
      jsonEncode(lines(kernel.seen.first['session_id'] as String)),
      isNot(contains('Final disk reply')),
    );
    expect(
      kernel.seen.where((row) => row['subtype'] == 'subagent_transcript'),
      hasLength(2),
    );
    log.writeAsStringSync(
      '${jsonEncode({'type': 'PLANNER_RESPONSE', 'status': 'DONE', 'content': 'too late'})}\n',
      mode: FileMode.append,
    );
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(
      kernel.seen.where((row) => row['subtype'] == 'subagent_transcript'),
      hasLength(2),
    );
  });

  String planned(String command) =>
      '${jsonEncode({
        'type': 'PLANNER_RESPONSE',
        'tool_calls': [
          {
            'name': 'run_command',
            'args': {'CommandLine': jsonEncode(command)},
          },
        ],
      })}\n';
  String detached(String id, {String status = 'RUNNING'}) =>
      '${jsonEncode({'type': 'GENERIC', 'status': status, 'content': 'Tool is running as a background task with task id: $id\n'
          'Task logs are available at: file:///ignored'})}\n';

  test('background log detaches only a fresh, matching main command and releases next', () async {
    const session = '12345678-0000-0000-0000-000000000001';
    const command = 'fixture command';
    final brain = '${home.path}/brain';
    final log = File('$brain/$session/.system_generated/logs/transcript.jsonl');
    log.parent.createSync(recursive: true);
    log.writeAsStringSync(planned(command) + detached('$session/old'));
    final ready = Completer<FakeAgent>();
    final first = Completer<Object?>();
    final startedSecond = Completer<void>();
    final second = Completer<Object?>();
    var prompts = 0;
    final runtime = FakeRuntime(
      () => FakeAgent((agent, method, params) async {
        if (method == 'session/new') return {'sessionId': session};
        if (method != 'session/prompt') {
          return agentSaying('')(agent, method, params);
        }
        if (++prompts == 2) {
          first.complete({'stopReason': 'end_turn'});
          startedSecond.complete();
          return second.future;
        }
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': 'detached_log',
          'status': 'in_progress',
          'name': 'run_command',
          'kind': 'execute',
          'rawInput': {'CommandLine': command},
        });
        ready.complete(agent);
        return first.future;
      }),
    );
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd),
      runtime: runtime,
      brainDir: brain,
    );
    addTearDown(transport.close);
    final kernel = Kernel(transport);
    final turn = kernel.send('start');
    final agent = await ready.future.timeout(const Duration(seconds: 3));
    await Future<void>.delayed(Duration.zero);
    transport.write({
      'type': 'user',
      'priority': 'next',
      'uuid': 'queued',
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'queued'},
        ],
      },
    });
    log.writeAsStringSync(
      planned('not this command') +
          detached('$session/other') +
          planned(command) +
          detached('$session/finished', status: 'DONE') +
          planned(command) +
          detached('12345678-0000-0000-0000-000000000002/foreign'),
      mode: FileMode.append,
    );
    await Future<void>.delayed(const Duration(milliseconds: 850));
    expect(prompts, 1);
    expect(
      kernel.seen.where((row) => row['subtype'] == 'task_started'),
      isEmpty,
    );
    final valid = detached('$session/current');
    final split = valid.length ~/ 2;
    log.writeAsStringSync(
      planned(command) + valid.substring(0, split),
      mode: FileMode.append,
    );
    await Future<void>.delayed(const Duration(milliseconds: 850));
    expect(prompts, 1);
    log.writeAsStringSync(valid.substring(split), mode: FileMode.append);
    await startedSecond.future.timeout(const Duration(seconds: 5));
    agent.say(session, {
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'detached_log',
      'status': 'in_progress',
      'rawOutput':
          'Tool is running as a background task with task id: $session/current',
    });
    agent.say(session, {
      'sessionUpdate': 'tool_call_update',
      'toolCallId': 'detached_log',
      'status': 'completed',
      'rawOutput': 'fixture finished',
    });
    second.complete({'stopReason': 'end_turn'});
    await turn.timeout(const Duration(seconds: 5));
    expect(prompts, 2);
    final task = kernel.seen.singleWhere(
      (row) => row['subtype'] == 'task_started',
    );
    expect(task['stoppable'], false);
    expect(task, isNot(contains('output_file')));
    final report = kernel.seen.singleWhere(
      (row) => row['tool_use_result'] != null,
    );
    expect(report['tool_use_result'], {'backgroundTaskId': '$session/current'});
    final finished = kernel.seen.singleWhere(
      (row) => row['subtype'] == 'task_notification',
    );
    expect(finished['task_id'], task['task_id']);
    expect(finished['status'], 'completed');
  });

  test(
    'background log cannot attach a daemon report to its foreground twin',
    () async {
      const session = '12345678-0000-0000-0000-000000000001';
      const command = 'same command';
      final brain = '${home.path}/brain';
      final log = File(
        '$brain/$session/.system_generated/logs/transcript.jsonl',
      );
      log.parent.createSync(recursive: true);
      final reply = Completer<Object?>();
      final callsSeen = Completer<void>();
      final markerSeen = Completer<void>();
      var callCount = 0;
      final runtime = FakeRuntime(
        () => FakeAgent((agent, method, params) async {
          if (method == 'session/new') return {'sessionId': session};
          if (method != 'session/prompt') {
            return agentSaying('')(agent, method, params);
          }
          for (final (id, text) in [
            ('marker', 'marker command'),
            ('direct', command),
            ('twin', command),
          ]) {
            agent.say(session, {
              'sessionUpdate': 'tool_call',
              'toolCallId': id,
              'status': 'in_progress',
              'name': 'run_command',
              'kind': 'execute',
              'rawInput': {'CommandLine': text},
            });
          }
          return reply.future;
        }),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd),
        runtime: runtime,
        brainDir: brain,
      );
      addTearDown(transport.close);
      final kernel = Kernel(
        transport,
        onMessage: (row) {
          if (row['type'] == 'assistant' &&
              ((row['message'] as Map)['content'] as List).any(
                (block) => block['type'] == 'tool_use',
              )) {
            if (++callCount == 3) callsSeen.complete();
          }
          if (row['subtype'] == 'task_started' &&
              row['task_id'] == 'toolu_agy_marker') {
            markerSeen.complete();
          }
        },
      );
      final sent = kernel.send('start');
      await callsSeen.future.timeout(const Duration(seconds: 5));
      final agent = runtime.started.single;
      agent.say(session, {
        'sessionUpdate': 'tool_call_update',
        'toolCallId': 'direct',
        'status': 'in_progress',
        'rawInput': {'CommandLine': command, 'IsDaemon': true},
      });
      log.writeAsStringSync(
        planned(command) +
            detached('$session/second-path') +
            planned('marker command') +
            detached('$session/marker'),
      );
      await markerSeen.future.timeout(const Duration(seconds: 5));
      expect(
        kernel.seen
            .where((row) => row['subtype'] == 'task_started')
            .map((row) => row['task_id']),
        unorderedEquals(['toolu_agy_direct', 'toolu_agy_marker']),
      );
      for (final id in ['direct', 'twin', 'marker']) {
        agent.say(session, {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': id,
          'status': 'completed',
          'rawOutput': 'done',
        });
      }
      reply.complete({'stopReason': 'end_turn'});
      await sent.timeout(const Duration(seconds: 5));
    },
  );

  for (final viaDisk in [false, true]) {
    test(
      'task output from ${viaDisk ? 'a late disk ID' : 'a direct ACP ID'} stays out of model history',
      () async {
        const session = '12345678-0000-0000-0000-000000000001';
        const command = 'fixture command';
        const id = 'toolu_agy_job';
        final brain = '${home.path}/brain';
        final log = File(
          '$brain/$session/.system_generated/logs/transcript.jsonl',
        );
        final output = File(
          '$brain/$session/.system_generated/tasks/task-4.log',
        );
        final unrelated = File('${home.path}/unrelated.output')
          ..writeAsStringSync('Never read this fixture');
        log.parent.createSync(recursive: true);
        output.parent.createSync(recursive: true);
        final prompt = Completer<Object?>();
        final started = Completer<void>();
        final firstOutput = Completer<void>();
        final idleOutput = Completer<void>();
        final finalOutput = Completer<void>();
        final notification = Completer<void>();
        final events = <KernelEvent>[];
        var sequence = 0;
        final translator = ClaudeTranslator(
          emit: events.add,
          nextSeq: () => ++sequence,
        );
        final runtime = FakeRuntime(
          () => FakeAgent((agent, method, params) async {
            if (method == 'session/new') return {'sessionId': session};
            if (method != 'session/prompt') {
              return agentSaying('')(agent, method, params);
            }
            agent.say(session, {
              'sessionUpdate': 'tool_call',
              'toolCallId': 'job',
              'status': 'in_progress',
              'name': 'run_command',
              'kind': 'execute',
              'rawInput': {'CommandLine': command, 'IsDaemon': viaDisk},
              if (!viaDisk)
                'rawOutput':
                    'Tool is running as a background task with task id: task-4\n'
                    'Output is being written to: ${unrelated.path}\n'
                    'Task logs are available at: ${unrelated.uri}',
            });
            return prompt.future;
          }),
        );
        final transport = await AgyTransport.start(
          ClaudeLaunch(cwd: cwd),
          runtime: runtime,
          brainDir: brain,
        );
        addTearDown(transport.close);
        final kernel = Kernel(
          transport,
          onMessage: (row) {
            translator.translate(row);
            if (row['subtype'] == 'task_started') started.complete();
            if (row['subtype'] == 'task_notification') notification.complete();
            if (row['subtype'] == 'task_updated') {
              expect(row['task_id'], id);
              switch ((row['patch'] as Map)['agy_output']) {
                case 'first preview\n':
                  firstOutput.complete();
                case 'first preview\nwhile idle\n':
                  idleOutput.complete();
                case 'first preview\nwhile idle\nfinal preview\n':
                  finalOutput.complete();
              }
            }
          },
        );
        final turn = kernel.send('start');
        const timeout = Duration(seconds: 6);
        await started.future.timeout(timeout);
        if (viaDisk) {
          log.writeAsStringSync(
            planned(command) + detached('$session/task-4'),
            mode: FileMode.append,
          );
        }
        output.writeAsStringSync('first preview\n');
        await firstOutput.future.timeout(timeout);
        prompt.complete({'stopReason': 'end_turn'});
        await turn.timeout(timeout);
        output.writeAsStringSync('while idle\n', mode: FileMode.append);
        await idleOutput.future.timeout(timeout);
        output.writeAsStringSync('final preview\n', mode: FileMode.append);
        runtime.started.single.say(session, {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': 'job',
          'status': 'completed',
          'rawOutput': 'done',
        });
        await notification.future.timeout(timeout);
        await finalOutput.future.timeout(timeout);
        final task = events.whereType<TasksReported>().last.tasks.single;
        final row =
            events
                    .whereType<ItemUpserted>()
                    .lastWhere((row) => row.id == id)
                    .item
                as TerminalItem;
        expect(task.status, CommandStatus.succeeded);
        expect(task.outputFile, isNull);
        expect(
          task.outputPreview,
          'first preview\nwhile idle\nfinal preview\n',
        );
        expect(row.status, CommandStatus.succeeded);
        expect(row.output, task.outputPreview);
        expect(
          kernel.seen.where((row) => row['subtype'] == 'task_started'),
          hasLength(1),
        );
        expect(
          kernel.seen.where((row) => row['tool_use_result'] != null),
          hasLength(1),
        );
        expect(
          jsonEncode(kernel.seen),
          isNot(contains(unrelated.path.replaceAll(r'\', '/'))),
        );
        final nexusSession = kernel.seen.first['session_id'] as String;
        expect(
          jsonEncode(lines(nexusSession)),
          isNot(contains('first preview')),
        );
      },
    );
  }

  for (final disconnect in [false, true]) {
    test(
      '${disconnect ? 'disconnect' : 'cancel'} while preparing the log does not send a prompt',
      () async {
        const session = '12345678-0000-0000-0000-000000000001';
        final runtime = FakeRuntime(
          () => FakeAgent((agent, method, params) async {
            if (method == 'session/new') return {'sessionId': session};
            if (method == 'session/prompt') return {'stopReason': 'end_turn'};
            return agentSaying('')(agent, method, params);
          }),
        );
        final transport = await AgyTransport.start(
          ClaudeLaunch(cwd: cwd),
          runtime: runtime,
          brainDir: '${home.path}/brain',
        );
        addTearDown(transport.close);
        final kernel = Kernel(transport);
        await kernel.send('warm').timeout(const Duration(seconds: 5));
        final agent = runtime.started.single;
        // On the warm connection, session lookup finishes in a microtask. This
        // event is queued before the baseline isolate can send its result.
        Timer.run(() {
          if (disconnect) {
            agent.close();
          } else {
            transport.write({
              'type': 'control_request',
              'request_id': 'cancel-preflight',
              'request': {'subtype': 'interrupt'},
            });
          }
        });
        await kernel.send('do not send').timeout(const Duration(seconds: 5));
        expect(
          agent.requests.where((entry) => entry.$1 == 'session/prompt'),
          hasLength(1),
        );
        expect(kernel.results.last['subtype'], 'error_during_execution');
        expect(kernel.results.last['is_error'], disconnect);
        await kernel.send('recover').timeout(const Duration(seconds: 5));
        expect(kernel.results.last['subtype'], 'success');
        expect(runtime.started, hasLength(disconnect ? 2 : 1));
      },
    );
  }

  test('a message to wait for the turn: sent once it ends', () async {
    final runtime = FakeRuntime(() => FakeAgent(agentSaying('Done.')));
    final transport = await AgyTransport.start(
      ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
      runtime: runtime,
    );
    final kernel = Kernel(transport);
    final sent = kernel.send('first');
    transport.write({
      'type': 'user',
      'uuid': 'later-1',
      'priority': 'later',
      'message': {
        'role': 'user',
        'content': [
          {'type': 'text', 'text': 'second'},
        ],
      },
    });
    await sent;
    while (kernel.results.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(kernel.results, hasLength(2));
    transport.close();
  });

  test(
    'an app MCP result goes to the main call, not a concurrent child',
    () async {
      // flutter_test's own HttpClient answers all with 400.
      final overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = overrides);
      Future<Object?> agent(FakeAgent agent, String method, Map params) async {
        if (method != 'session/prompt') {
          return agentSaying('')(agent, method, params);
        }
        final session = params['sessionId'] as String;
        final created = agent.requests.firstWhere((r) => r.$1 == 'session/new');
        final server = (created.$2['mcpServers'] as List).single as Map;
        const child = '12345678-0000-0000-0000-000000000003:call_m';
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': child,
          'name': 'mcp_baocode_browser_open',
          'kind': 'other',
          'status': 'in_progress',
        });
        agent.say(session, {
          'sessionUpdate': 'tool_call',
          'toolCallId': 'call_m',
          'name': 'mcp_baocode_browser_open',
          'kind': 'other',
          'status': 'in_progress',
          'rawInput': {'url': 'https://example.com'},
        });
        final client = HttpClient();
        final request = await client.postUrl(
          Uri.parse(server['url'] as String),
        );
        for (final header in server['headers'] as List) {
          request.headers.set(
            (header as Map)['name'] as String,
            header['value'] as String,
          );
        }
        request.headers.contentType = ContentType.json;
        request.write(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': 4,
            'method': 'tools/call',
            'params': {
              '_meta': {'antigravity.google/conversation_id': session},
              'name': 'browser_open',
              'arguments': {'url': 'https://example.com'},
            },
          }),
        );
        await (await request.close()).drain<void>();
        client.close();
        agent.say(session, {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': child,
          'status': 'completed',
          'rawOutput': 'child response',
        });
        agent.say(session, {
          'sessionUpdate': 'tool_call_update',
          'toolCallId': 'call_m',
          'status': 'completed',
        });
        return {'stopReason': 'end_turn'};
      }

      final runtime = FakeRuntime(() => FakeAgent(agent));
      final transport = await AgyTransport.start(
        ClaudeLaunch(
          cwd: cwd,
          model: 'gemini-3.8-flash',
          sdkServers: const ['baocode'],
        ),
        runtime: runtime,
      );
      final kernel = Kernel(transport);
      await kernel.send('open it');
      final result = kernel.seen.lastWhere(
        (m) =>
            m['type'] == 'user' &&
            m['isReplay'] != true &&
            (((m['message'] as Map)['content'] as List).first as Map)['type'] ==
                'tool_result',
      );
      final block =
          (((result['message'] as Map)['content'] as List).first as Map);
      expect(block['tool_use_id'], 'toolu_agy_call_m');
      expect(block['content'], 'page opened');
      final child = kernel.seen.singleWhere(
        (row) => row['type'] == 'user' && row['parent_tool_use_id'] != null,
      );
      expect(jsonEncode(child), contains('child response'));
      expect(jsonEncode(child), isNot(contains('page opened')));
      transport.close();
    },
  );

  group('a turn agy goes silent in', () {
    setUp(() {
      AgyTransport.stallAfter = const Duration(milliseconds: 200);
      AgyTransport.checkEvery = const Duration(milliseconds: 20);
      AgyTransport.cancelGrace = const Duration(milliseconds: 100);
    });

    tearDown(() {
      AgyTransport.stallAfter = const Duration(minutes: 15);
      AgyTransport.checkEvery = const Duration(minutes: 1);
      AgyTransport.cancelGrace = const Duration(seconds: 15);
    });

    /// An agent whose prompt does as [prompt] says.
    Future<Object?> Function(FakeAgent, String, Map) agentPrompting(
      Future<Object?> Function(FakeAgent agent, String session) prompt,
    ) => (agent, method, params) async {
      if (method == 'session/prompt') {
        return prompt(agent, params['sessionId'] as String);
      }
      return agentSaying('')(agent, method, params);
    };

    test('saying nothing, nothing waited on: stopped, restarted', () async {
      final runtime = FakeRuntime(
        () => FakeAgent(agentPrompting((_, _) => Completer<Object?>().future)),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
        runtime: runtime,
      );
      final kernel = Kernel(transport);
      await kernel.send('hello');
      expect(kernel.results.single['is_error'], true);
      expect(kernel.results.single['result'], contains('stopped answering'));
      expect(runtime.started.single.exited, completes);
      transport.close();
    });

    test('a tool running long is waited for', () async {
      final runtime = FakeRuntime(
        () => FakeAgent(
          agentPrompting((agent, session) async {
            agent.say(session, {
              'sessionUpdate': 'tool_call',
              'toolCallId': 'build',
              'name': 'run_command',
              'kind': 'execute',
              'status': 'in_progress',
              'rawInput': {'CommandLine': 'make'},
            });
            await Future<void>.delayed(const Duration(milliseconds: 500));
            agent.say(session, {
              'sessionUpdate': 'tool_call_update',
              'toolCallId': 'build',
              'status': 'completed',
            });
            return {'stopReason': 'end_turn'};
          }),
        ),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
        runtime: runtime,
      );
      final kernel = Kernel(transport);
      await kernel.send('build it');
      expect(kernel.results.single['subtype'], 'success');
      transport.close();
    });

    test('a cancel not heard: its process ended', () async {
      AgyTransport.stallAfter = const Duration(minutes: 1);
      final runtime = FakeRuntime(
        () => FakeAgent(agentPrompting((_, _) => Completer<Object?>().future)),
      );
      final transport = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
        runtime: runtime,
      );
      final kernel = Kernel(transport);
      final sent = kernel.send('hello');
      while (runtime.started.isEmpty ||
          !runtime.started.single.requests.any(
            (r) => r.$1 == 'session/prompt',
          )) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      transport.write({
        'type': 'control_request',
        'request_id': 'stop-1',
        'request': {'subtype': 'interrupt'},
      });
      await sent;
      expect(kernel.results.single['is_error'], false);
      expect(
        runtime.started.single.requests.map((r) => r.$1),
        contains('session/cancel'),
      );
      expect(runtime.started.single.exited, completes);
      transport.close();
    });
  });

  test(
    'an automatic title names an untitled session, not a named one',
    () async {
      Future<Object?> agentWithTitle(
        FakeAgent agent,
        String method,
        Map params,
      ) async {
        if (method == 'session/prompt') {
          final session = params['sessionId'] as String;
          agent.say(session, {
            'sessionUpdate': 'session_info_update',
            'title': 'Uninstall MCP Servers',
          });
        }
        return agentSaying('Done.')(agent, method, params);
      }

      final runtime = FakeRuntime(() => FakeAgent(agentWithTitle));
      final first = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash'),
        runtime: runtime,
      );
      final kernel = Kernel(first);
      await kernel.send('remove mcp');
      final id = kernel.seen.first['session_id']! as String;

      // Untitled session takes agy's generated title once.
      final initialTitleEvents = [
        for (final message in kernel.seen)
          if (message['type'] == 'system' &&
              message['subtype'] == 'session_title_changed')
            message['title'],
      ];
      expect(initialTitleEvents, ['Uninstall MCP Servers']);
      expect(
        lines(id)
            .where((l) => l['type'] == 'ai-title')
            .map((l) => l['aiTitle']),
        ['Uninstall MCP Servers'],
      );

      // User renames the session.
      first.write({
        'type': 'control_request',
        'request_id': 'rename-1',
        'request': {
          'subtype': 'rename_session',
          'title': '3.杂活',
          'source': 'host',
        },
      });
      while (!lines(
        id,
      ).any((l) => l['type'] == 'custom-title' && l['customTitle'] == '3.杂活')) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      first.close();

      // Resuming and sending another message: agy pushes its stale title again,
      // which must neither emit session_title_changed nor append ai-title.
      final second = await AgyTransport.start(
        ClaudeLaunch(cwd: cwd, model: 'gemini-3.8-flash', resume: id),
        runtime: runtime,
      );
      final resumed = Kernel(second);
      await resumed.send('follow up');

      final resumedTitleEvents = [
        for (final message in resumed.seen)
          if (message['type'] == 'system' &&
              message['subtype'] == 'session_title_changed')
            message['title'],
      ];
      expect(resumedTitleEvents, isEmpty);
      final kept = lines(id);
      expect(kept.where((l) => l['type'] == 'ai-title').length, 1);
      expect(
        kept.lastWhere((l) => l['type'] == 'custom-title')['customTitle'],
        '3.杂活',
      );
      second.close();
    },
  );
}
