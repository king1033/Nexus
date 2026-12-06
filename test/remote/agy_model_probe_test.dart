import 'dart:async';
import 'dart:io';

import 'package:bao_remote/acp.dart';
import 'package:bao_remote/client.dart';
import 'package:bao_remote/server.dart' show RemoteServer, ServerAgyRuntime;
import 'package:baocode/kernel/antigravity/agy_runtime.dart' as desktop;
import 'package:baocode/kernel/claude_code/claude_haiku.dart';
import 'package:baocode/models/model_provider.dart';
import 'package:baocode/remote/remote_location.dart';
import 'package:baocode/remote/ssh_host.dart';
import 'package:baocode/settings/pages/models_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'remote_harness.dart';
import 'resumable_channel_test.dart' show MemoryPipe;

const _provider = ModelProvider(id: 'mixed', name: 'Mixed provider');
const _model = ProviderModel(
  id: 'fixture-exact-model',
  protocol: ProviderProtocol.agy,
);
const _id = '00000000-0000-0000-0000-000000000001';

void main() {
  test(
    'effective ACP protocol takes precedence over Claude configuration',
    () async {
      final previous = desktop.AgyRuntime.local;
      final agent = _Agent();
      final runtime = desktop.AgyRuntime.local = _LocalRuntime(agent);
      addTearDown(() => desktop.AgyRuntime.local = previous);

      final answer = await testModelThroughClaudeCode(_provider, _model);
      expect(answer.text, 'fixture reply');
      expect(answer.lastText, greaterThanOrEqualTo(answer.firstText));
      expect(answer.outputTokens, 7);
      expect(agent.methods, [
        'initialize',
        'session/new',
        'session/set_config_option',
        'session/prompt',
      ]);
      expect(agent.paramsFor('session/set_config_option'), {
        'sessionId': _id,
        'configId': 'model',
        'value': _model.id,
      });
      expect(agent.paramsFor('session/prompt')['prompt'], [
        {'type': 'text', 'text': modelTestPrompt},
      ]);
      expect(agent.paramsFor('session/new')['mcpServers'], isEmpty);
      expect(
        agent.replies,
        containsAll([
          containsPair('result', {'action': 'decline'}),
          containsPair('result', {
            'outcome': {'outcome': 'selected', 'optionId': 'deny'},
          }),
        ]),
      );
      expect(agent.closed, isTrue);
      expect(runtime.deleted, [_id]);
      expect(await Directory(agent.cwd).exists(), isFalse);
    },
  );

  for (final refusal in ['reject', 'different model']) {
    test(
      'model selection failure ($refusal) never prompts the default',
      () async {
        final agent = _Agent(selection: refusal);
        final runtime = _LocalRuntime(agent);
        await expectLater(
          _probe(runtime),
          throwsA(
            isA<AgyUnavailable>().having(
              (e) => e.message,
              'message',
              contains(_model.id),
            ),
          ),
        );
        expect(agent.methods, isNot(contains('session/prompt')));
        expect(agent.closed, isTrue);
        expect(runtime.deleted, [_id]);
      },
    );
  }

  test('prompt deadline cancels work and cleans the test session', () async {
    final agent = _Agent(holdPrompt: true);
    final runtime = _LocalRuntime(agent);
    await expectLater(
      _probe(runtime, timeout: const Duration(milliseconds: 30)),
      throwsA(
        isA<AgyUnavailable>().having(
          (e) => e.message,
          'message',
          contains('timed out'),
        ),
      ),
    );
    expect(agent.closed, isTrue);
    expect(runtime.deleted, [_id]);
  });

  test('cancellation during startup closes a late transport', () async {
    final agent = _Agent();
    final starting = Completer<AcpTransport>();
    final runtime = _LocalRuntime(agent, starting: starting.future);
    final cancel = Completer<void>();
    final result = expectLater(
      _probe(runtime, cancel: cancel.future),
      throwsA(isA<AgyProbeCancelled>()),
    );
    await runtime.started.future;
    cancel.complete();
    await result;
    starting.complete(agent);
    await agent.exited;
    expect(agent.methods, isEmpty);
    expect(runtime.deleted, isEmpty);
  });

  test('uses the selected project host’s already connected client', () async {
    final folder = await Directory.systemTemp.createTemp('nexus-agy-rpc-');
    final runtime = _ServerRuntime(folder.path, _Agent());
    final link = await MemoryLink.open(folder.path, agyRuntime: runtime);
    final previous = SshHosts.instance;
    final seen = <String>[];
    final hosts = SshHosts.instance = SshHosts(
      connect: (target, {onProgress}) async {
        seen.add(target.text);
        return SshConnection.over(
          target,
          link.client,
          ended: () => link.server.shutdown(),
        );
      },
    );
    addTearDown(() async {
      SshHosts.instance = previous;
      await hosts.closeAll();
      await link.drop();
      await folder.delete(recursive: true);
    });
    await hosts['fixture-host'].ready;
    final answer = await testModelThroughClaudeCode(
      _provider,
      _model,
      location: RemoteLocation.of('fixture-host', '/fixture-project'),
    );
    expect(answer.text, 'fixture reply');
    expect(answer.outputTokens, 7);
    expect(seen, ['fixture-host']);
    expect(
      runtime.agent.paramsFor('session/set_config_option')['value'],
      _model.id,
    );
    expect(runtime.agent.cwd, isNot('/fixture-project'));
    expect(runtime.deleted, [_id]);

    await expectLater(
      testModelThroughClaudeCode(
        _provider,
        _model,
        location: RemoteLocation.of('offline-host', '/fixture-project'),
      ),
      throwsA(
        isA<ClaudeHaikuException>().having(
          (e) => '$e',
          'message',
          contains('Connect to'),
        ),
      ),
    );
    expect(seen, ['fixture-host']);
  });

  for (final disconnect in [false, true]) {
    test(
      'remote ${disconnect ? 'disconnect' : 'cancel'} stops the ACP test',
      () async {
        final folder = await Directory.systemTemp.createTemp('nexus-agy-rpc-');
        final agent = _Agent(holdPrompt: true);
        final runtime = _ServerRuntime(folder.path, agent);
        final link = await MemoryLink.open(folder.path, agyRuntime: runtime);
        addTearDown(() async {
          await link.server.shutdown();
          if (!disconnect) await link.drop();
          await folder.delete(recursive: true);
        });
        final cancel = Completer<void>();
        final result = link.client.testAgyModel(
          model: _model.id,
          system: '',
          prompt: 'test',
          cancel: cancel.future,
        );
        final expectation = expectLater(
          result,
          throwsA(disconnect ? isA<RpcClosed>() : isA<RpcCancelled>()),
        );
        await agent.prompted.future;
        if (disconnect) {
          await link.drop();
        } else {
          cancel.complete();
        }
        await expectation;
        await runtime.cleaned.future;
        expect(agent.closed, isTrue);
        expect(agent.methods, contains('session/cancel'));
        expect(runtime.deleted, [_id]);
      },
    );
  }

  test(
    'losing a resumable SSH link cancels the probe before reattachment',
    () async {
      final folder = await Directory.systemTemp.createTemp('nexus-agy-rpc-');
      final agent = _Agent(holdPrompt: true);
      final runtime = _ServerRuntime(folder.path, agent);
      final incoming = ResumableChannel();
      final outgoing = ResumableChannel();
      final server = RemoteServer(
        RpcPeer(incoming.messages, incoming.send),
        dataDir: folder.path,
        version: 'test',
        agyRuntime: runtime,
      )..attachChannel(incoming);
      final client = RemoteClient(RpcPeer(outgoing.messages, outgoing.send));
      final initial = MemoryPipe();
      unawaited(incoming.attach(initial.a));
      unawaited(outgoing.attach(initial.b));
      addTearDown(() async {
        incoming.close();
        outgoing.close();
        await server.shutdown();
        await folder.delete(recursive: true);
      });
      await client.initialize();
      final result = expectLater(
        client.testAgyModel(model: _model.id, system: '', prompt: 'test'),
        throwsA(
          isA<RemoteException>().having(
            (error) => error.message,
            'message',
            contains('connection was lost'),
          ),
        ),
      );
      await agent.prompted.future;
      initial.cut();
      await runtime.cleaned.future;
      expect(agent.closed, isTrue);
      expect(incoming.linked, isFalse);
      expect(client.peer.isClosed, isFalse);

      final replacement = MemoryPipe();
      unawaited(incoming.attach(replacement.a));
      unawaited(outgoing.attach(replacement.b));
      await result;
    },
  );

  test(
    'a server without the test RPC reports that it needs an update',
    () async {
      final input = StreamController<String>();
      final output = StreamController<String>();
      final server = RpcPeer(input.stream, output.add);
      final client = RemoteClient(RpcPeer(output.stream, input.add));
      addTearDown(() async {
        server.close();
        client.peer.close();
        await input.close();
        await output.close();
      });
      await expectLater(
        client.testAgyModel(model: _model.id, system: '', prompt: 'test'),
        throwsA(
          isA<RemoteException>().having(
            (e) => e.message,
            'message',
            contains('Update the remote server'),
          ),
        ),
      );
    },
  );
}

Future<AgyProbeAnswer> _probe(
  _LocalRuntime runtime, {
  Future<void>? cancel,
  Duration timeout = const Duration(seconds: 2),
}) => probeAgyModel(
  runtime,
  model: _model.id,
  system: '',
  prompt: 'test',
  deleteSession: runtime.deleteSession,
  cancel: cancel,
  timeout: timeout,
);

class _Agent implements AcpTransport {
  _Agent({this.selection, this.holdPrompt = false});

  final String? selection;
  final bool holdPrompt;
  final prompted = Completer<void>();
  final _messages = StreamController<Map<String, Object?>>();
  final _exited = Completer<AcpExit>();
  final _sent = <Map<String, Object?>>[];
  late String cwd;

  List<String> get methods =>
      _sent.map((message) => message['method']).whereType<String>().toList();
  Iterable<Map<String, Object?>> get replies =>
      _sent.where((message) => message['method'] == null);
  Map<String, Object?> paramsFor(String method) =>
      _sent.firstWhere((message) => message['method'] == method)['params']!
          as Map<String, Object?>;

  @override
  Stream<Map<String, Object?>> get messages => _messages.stream;

  @override
  Future<AcpExit> get exited => _exited.future;

  bool get closed => _exited.isCompleted;

  @override
  void close() {
    if (closed) return;
    unawaited(_messages.close());
    _exited.complete(const AcpExit(0));
  }

  @override
  void write(Map<String, Object?> message) {
    _sent.add(message);
    final id = message['id'];
    void reply(Map<String, Object?> result) =>
        _messages.add({'id': id, 'result': result});
    void request(String method, Map<String, Object?> params) =>
        _messages.add({'id': method, 'method': method, 'params': params});
    void chunk(String text, String session) => _messages.add({
      'method': 'session/update',
      'params': {
        'sessionId': session,
        'update': {
          'sessionUpdate': 'agent_message_chunk',
          'content': {'type': 'text', 'text': text},
        },
      },
    });
    switch (message['method']) {
      case 'initialize':
        reply({'protocolVersion': 1});
      case 'session/new':
        reply({'sessionId': _id});
      case 'session/set_config_option':
        if (selection == 'reject') {
          _messages.add({
            'id': id,
            'error': {'code': -32602, 'message': 'unknown model'},
          });
        } else {
          reply({
            'configOptions': [
              {'id': 'model', 'currentValue': selection ?? _model.id},
            ],
          });
        }
      case 'session/prompt':
        prompted.complete();
        if (holdPrompt) return;
        request('elicitation/create', {});
        request('session/request_permission', {
          'options': [
            {'kind': 'allow_once', 'optionId': 'allow'},
            {'kind': 'reject_once', 'optionId': 'deny'},
          ],
        });
        chunk('ignored', 'other-session');
        chunk('fixture ', _id);
        chunk('reply', _id);
        reply({
          'stopReason': 'end_turn',
          'usage': {'outputTokens': 7},
        });
    }
  }
}

class _LocalRuntime implements desktop.AgyRuntime {
  _LocalRuntime(this.agent, {this.starting});

  final _Agent agent;
  final Future<AcpTransport>? starting;
  final started = Completer<void>();
  final deleted = <String>[];

  @override
  Future<AcpTransport> start(String cwd) async {
    agent.cwd = cwd;
    started.complete();
    return starting == null ? agent : await starting!;
  }

  @override
  Future<void> deleteSession(String id) async => deleted.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ServerRuntime extends ServerAgyRuntime {
  _ServerRuntime(String dataRoot, this.agent) : super(dataRoot: dataRoot);

  final _Agent agent;
  final deleted = <String>[];
  final cleaned = Completer<void>();

  @override
  Future<AcpTransport> start(String cwd) async {
    agent.cwd = cwd;
    return agent;
  }

  @override
  Future<void> deleteProbeSession(String id) async {
    deleted.add(id);
    cleaned.complete();
  }
}
