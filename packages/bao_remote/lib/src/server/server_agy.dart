import 'dart:async';

import 'package:path/path.dart' as p;

import '../acp/agy_launch.dart';
import '../acp/agy_model_probe.dart';
import '../acp/agy_runtime.dart' show AgyUnavailable;
import '../acp/agy_transport_core.dart';
import '../claude/claude_environment.dart';
import '../acp/server_agy_runtime.dart';
import '../protocol.dart';
import '../rpc/resumable_channel.dart';
import '../rpc/rpc_error.dart';
import '../rpc/rpc_peer.dart';
import 'remote_server.dart' show paramsOf;
import 'server_streams.dart';

/// One RPC peer owns its ACP sessions, including their MCP listeners.
class ServerAgy {
  ServerAgy(RpcPeer peer, this._streams, this._runtime) {
    peer.handlers[RemoteProtocol.agyLocate] = (_, _) => _runtime.locate();
    if (canInstall) {
      peer.handlers[RemoteProtocol.agyInstall] = _install;
    }
    peer.handlers[RemoteProtocol.agyModels] = (_, call) async => [
      for (final model in await _probe(call, _runtime.models))
        {'id': model.id, 'label': model.label, 'efforts': model.efforts},
    ];
    peer.handlers[RemoteProtocol.agyQuota] = (_, call) async =>
        (await _probe(call, _runtime.quota)).toJson();
    peer.handlers[RemoteProtocol.agyTestModel] = (params, call) async {
      if (params
          case {
            'model': final String model,
            'system': final String system,
            'prompt': final String prompt,
          }
          when model.trim().isNotEmpty && prompt.trim().isNotEmpty) {
        final link = channel;
        if (link != null && !link.linked) throw const RpcClosed();
        final lost = Completer<void>();
        final changes = link?.linkChanges.listen((linked) {
          if (!linked && !lost.isCompleted) lost.complete();
        });
        try {
          final answer = await _probe(
            call,
            (cancel) => probeAgyModel(
              _runtime,
              model: model,
              system: system,
              prompt: prompt,
              deleteSession: _runtime.deleteProbeSession,
              cancel: Future.any([cancel, lost.future]),
            ),
          );
          return answer.toJson();
        } on AgyProbeCancelled {
          if (lost.isCompleted) {
            throw const RpcError(
              RpcError.applicationError,
              'The SSH connection was lost during the Antigravity test',
            );
          }
          throw const RpcCancelled();
        } on AgyUnavailable catch (error) {
          // The process diagnostics belong to the host, not to RPC messages.
          throw AgyUnavailable(
            error.message,
            signIn: error.signIn,
            notInstalled: error.notInstalled,
          );
        } finally {
          await changes?.cancel();
        }
      }
      throw const RpcError(
        RpcError.invalidParams,
        'Invalid Antigravity model test',
      );
    };
    peer.handlers[RemoteProtocol.agySignIn] = (params, call) async {
      if (params case {'attempt': final int id} when id > 0) {
        if (_signIn != null) {
          throw const AgyUnavailable('Antigravity sign-in is already running');
        }
        if (id <= _lastSignIn) {
          throw const RpcError(
            RpcError.invalidParams,
            'Expired sign-in attempt',
          );
        }
        _lastSignIn = id;
        _signIn = id;
        try {
          await _probe(
            call,
            (cancel) => _runtime.signIn(cancel, (challenge, submit) {
              if (call.isCancelled || _closed) return;
              _submitSignIn = submit;
              peer.notify(RemoteProtocol.agyAuthorization, {
                'attempt': id,
                'url': challenge.url.toString(),
              });
            }),
          );
        } finally {
          _submitSignIn = null;
          _signIn = null;
        }
        return null;
      }
      throw const RpcError(RpcError.invalidParams, 'Invalid sign-in attempt');
    };
    peer.handlers[RemoteProtocol.agySignInRespond] = (params, _) async {
      final submit = _submitSignIn;
      if (_closed ||
          submit == null ||
          params is! Map ||
          params['attempt'] != _signIn ||
          params['code'] is! String ||
          (params['state'] != null && params['state'] is! String)) {
        throw const RpcError(
          RpcError.invalidParams,
          'Invalid sign-in response',
        );
      }
      await submit(params['code'] as String, params['state'] as String?);
      return null;
    };
    peer.handlers[RemoteProtocol.agyStart] = (params, call) =>
        _start(paramsOf(params), call);
    peer.handlers[RemoteProtocol.agyStop] = (params, _) async {
      if (params case {'stream': final int id}) {
        await _open[id]?.stop();
      }
      return null;
    };
    peer.notificationHandlers[RemoteProtocol.agyWrite] = (params) {
      if (params case {'stream': final int id, 'message': final Map message}) {
        _open[id]?.write(message.cast<String, Object?>());
      }
    };
  }

  int _lastSignIn = 0;
  int? _signIn;
  Future<void> Function(String, String?)? _submitSignIn;

  final ServerStreams _streams;
  final ServerAgyRuntime _runtime;
  ResumableChannel? channel;
  String get brainDir => _runtime.brainDir;
  bool get canInstall => _runtime.canInstall;

  Future<String> _install(Object? params, RpcCall call) async {
    if (params is! Map || params.length != 1 || params['confirmed'] != true) {
      throw const RpcError(
        RpcError.invalidParams,
        'Antigravity install requires confirmation',
      );
    }
    final link = channel;
    if (link != null && !link.linked) throw const RpcClosed();
    final lost = Completer<void>();
    final changes = link?.linkChanges.listen((linked) {
      if (!linked && !lost.isCompleted) lost.complete();
    });
    try {
      return await _probe(
        call,
        (cancel) => _runtime.install(Future.any([cancel, lost.future])),
      );
    } on RpcCancelled {
      if (lost.isCompleted) {
        throw const RpcError(
          RpcError.applicationError,
          'The SSH connection was lost during Antigravity installation',
        );
      }
      rethrow;
    } finally {
      await changes?.cancel();
    }
  }

  final _stopped = Completer<void>();
  final _probes = <Future<Object?>>{};
  final Map<int, AgyTransportCore> _open = {};
  bool _closed = false;
  static final _sessionId = RegExp(
    r'^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$',
  );

  Future<T> _probe<T>(
    RpcCall call,
    Future<T> Function(Future<void>) run,
  ) async {
    if (_closed || call.isCancelled) throw const RpcCancelled();
    final probe = run(Future.any([call.cancelled, _stopped.future]));
    _probes.add(probe);
    try {
      return await probe;
    } finally {
      _probes.remove(probe);
    }
  }

  Future<int> _start(Map<String, Object?> args, RpcCall call) async {
    if (_closed || call.isCancelled) throw const RpcCancelled();
    final cwd = args['cwd'];
    final resume = args['resume'];
    final directories = args['directories'];
    if (cwd is! String ||
        !p.isAbsolute(cwd) ||
        resume != null && (resume is! String || !_sessionId.hasMatch(resume)) ||
        directories is! List ||
        directories.any((dir) => dir is! String || !p.isAbsolute(dir))) {
      throw const RpcError(
        RpcError.invalidParams,
        'Invalid Antigravity project or session',
      );
    }
    final core = await AgyTransportCore.start(
      AgyLaunch(
        cwd: p.normalize(cwd),
        signInHint: 'Sign in to Antigravity on the SSH host, then retry.',
        resume: resume as String?,
        model: args['model'] as String?,
        effort: args['effort'] as String?,
        permissionMode: args['permissionMode'] as String?,
        persist: args['persist'] != false,
        directories: directories.cast<String>(),
        folderInstructions: args['folderInstructions'] != false,
        autocompact: args['autocompact'] as int?,
        instructions: args['instructions'] as String?,
        appendedSystemPrompt: args['appendedSystemPrompt'] as String? ?? '',
        sdkServers: (args['sdkServers'] as List? ?? const []).cast<String>(),
      ),
      runtime: _runtime,
      brainDir: _runtime.brainDir,
      notInstalledDetail: 'Install Antigravity on the SSH host, then retry.',
    );
    if (_closed || call.isCancelled) {
      await core.stop();
      throw const RpcCancelled();
    }

    late final int id;
    late final StreamSubscription<Map<String, Object?>> subscription;
    late final StreamController<Map<String, Object?>> output;
    output = StreamController(
      onListen: () {
        subscription = core.messages.listen(
          output.add,
          onDone: () async {
            await core.stop();
            _open.remove(id);
            unawaited(output.close());
          },
        );
      },
      onCancel: () async {
        _open.remove(id);
        await subscription.cancel();
        await core.stop();
      },
    );
    id = _streams.open(output.stream);
    _open[id] = core;
    return id;
  }

  /// Deletes what Antigravity kept on this host of the Claude Code
  /// conversation [sessionId], its process ended first. Failures are the
  /// caller's to guard so the conversation is deleted all the same.
  Future<void> forget(String sessionId) async {
    final configDir = await ClaudeEnvironment.configDir();
    await AgyTransportCore.forget(
      sessionId,
      configDir,
      deleteSession: _runtime.deleteSession,
    );
  }

  Future<void> stopAll() async {
    _closed = true;
    if (!_stopped.isCompleted) _stopped.complete();
    final open = [..._open.values];
    _open.clear();
    await Future.wait([
      for (final core in open) core.stop(),
      for (final probe in _probes.toList())
        probe.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }
}
