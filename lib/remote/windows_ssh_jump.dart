import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bao_remote/client.dart';
import 'package:dartssh2/dartssh2.dart';

/// The first Windows implementation supports a saved, direct jump host
/// configured for keyboard-interactive sign-in with an explicit account.
bool supportsWindowsSshJump(SshServer? jump) =>
    jump != null &&
    jump.jump == null &&
    jump.jumpEd25519Fingerprint == null &&
    jump.auth == SshAuth.password &&
    SshTarget.isValid(jump.user ?? '') &&
    SshTarget.isValid(jump.hostName);

class WindowsSshJump implements SshSessionTransport {
  WindowsSshJump({
    required this.helper,
    required this.jumpId,
    required this.jump,
    required this.fingerprint,
    required this.destination,
    required this.prompter,
    required this.savedPassword,
    required this.progress,
    required this.configDirectory,
  });

  final String helper;
  final String jumpId;
  final SshServer jump;
  final String fingerprint;
  final SshServer destination;
  final SshPrompter prompter;
  final Future<String?> Function() savedPassword;
  final void Function(String) progress;
  final Directory configDirectory;

  static const _pipeVariable = 'NEXUS_OTP_PIPE_NAME';
  static final _random = Random.secure();
  final _helpers = <Process>{};
  final _closed = Completer<void>();
  SSHClient? _client;
  SSHSocket? _socket;
  var _requiresInteraction = false;
  var _references = 0;

  String get proxyCommand => '"${helper.replaceAll('%', '%%')}" proxy';

  @override
  List<String> get options => const [
    '-o',
    'ProxyUseFdpass=no',
    '-o',
    'ControlMaster=no',
    '-o',
    'ControlPath=none',
  ];

  @override
  void retain() => _references++;

  @override
  void release() {
    if (--_references == 0) close();
  }

  void close() {
    if (_closed.isCompleted) return;
    _closed.complete();
    _stopHelpers();
    _client = null;
    _socket?.destroy();
    _socket = null;
    unawaited(
      configDirectory
          .delete(recursive: true)
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  static const _closedError = SshConnectException(SshFailure.server, 'Closed');
  static const _interactionError = SshConnectException(
    SshFailure.authentication,
    SshLauncher.interactionRequiredMessage,
    prompted: true,
    needsInteraction: true,
  );

  @override
  Future<void> prepare({required bool interactive}) async {
    if (_closed.isCompleted) throw _closedError;
    if (_client case final client? when !client.isClosed) return;
    if (!interactive && _requiresInteraction) throw _interactionError;
    if (!await File(helper).exists()) {
      throw const SshConnectException(
        SshFailure.noSsh,
        'The Nexus SSH pipe helper is missing. Reinstall Nexus.',
      );
    }
    if (_closed.isCompleted) throw _closedError;
    progress('Connecting to jump host $jumpId');
    final SSHSocket socket;
    try {
      socket = await SSHSocket.connect(
        jump.hostName,
        jump.port ?? 22,
        timeout: const Duration(seconds: 12),
      );
    } on SocketException {
      throw const SshConnectException(
        SshFailure.unreachable,
        'Could not reach the saved jump host.',
      );
    }
    if (_closed.isCompleted) {
      socket.destroy();
      throw _closedError;
    }
    _socket = socket;
    final expired = Completer<void>();
    void expire() {
      if (!expired.isCompleted) expired.complete();
    }

    var wrongKey = false;
    var asked = false;
    var deferred = false;
    var cancelled = false;
    var passwordAsked = false;
    final target = SshTarget.parse(jumpId);
    final client = SSHClient(
      socket,
      username: jump.user!,
      algorithms: const SSHAlgorithms(hostkey: [SSHHostkeyType.ed25519]),
      onVerifyHostKey: (kind, received) {
        wrongKey =
            kind != 'ssh-ed25519' ||
            !_matchesFingerprint(received, fingerprint);
        return !wrongKey;
      },
      onUserInfoRequest: (request) async {
        final answers = <String>[];
        for (final field in request.prompts) {
          if (expired.isCompleted || field.echo) return null;
          final text = field.promptText.trim();
          // Keyboard-interactive labels are controlled by the server. Only a
          // password explicitly saved through the server form can be reused;
          // an answer entered for any live challenge is never persisted.
          if (!passwordAsked && text.toLowerCase() == 'password:') {
            passwordAsked = true;
            final kept = await savedPassword();
            if (expired.isCompleted) return null;
            if (kept != null) {
              answers.add(kept);
              continue;
            }
          }
          _requiresInteraction = true;
          if (!interactive) {
            deferred = true;
            return null;
          }
          asked = true;
          final reply = await prompter(
            SshPrompt(
              target,
              text,
              expired: expired.future,
              allowRemember: false,
            ),
          );
          if (expired.isCompleted) return null;
          if (reply == null) {
            cancelled = true;
            return null;
          }
          answers.add(reply);
        }
        return answers;
      },
    );
    unawaited(
      client.done.then<void>(
        (_) {
          expire();
          _lost(client, socket);
        },
        onError: (Object _) {
          expire();
          _lost(client, socket);
        },
      ),
    );
    try {
      await Future.any<void>([
        client.authenticated,
        _closed.future.then<void>((_) => throw _closedError),
      ]).timeout(const Duration(minutes: 3));
      if (_closed.isCompleted || client.isClosed) throw _closedError;
      _client = client;
    } on Object {
      _lost(client, socket);
      socket.destroy();
      if (_closed.isCompleted) throw _closedError;
      if (wrongKey) {
        throw const SshConnectException(
          SshFailure.jumpHostKey,
          'The jump host did not present the saved Ed25519 fingerprint.',
        );
      }
      if (deferred) throw _interactionError;
      throw SshConnectException(
        SshFailure.authentication,
        cancelled
            ? SshLauncher.cancelledMessage
            : 'Jump host sign-in failed. This connection requires '
                  'keyboard-interactive authentication and an Ed25519 host key.',
        prompted: asked,
      );
    } finally {
      expire();
    }
  }

  void _lost(SSHClient client, SSHSocket socket) {
    if (identical(_socket, socket)) _socket = null;
    if (!identical(_client, client)) return;
    _client = null;
    _stopHelpers();
  }

  void _stopHelpers() {
    for (final helper in _helpers.toList()) {
      helper.kill();
    }
  }

  @override
  Future<Process> start(
    String program,
    List<String> arguments, {
    Map<String, String>? environment,
  }) async {
    if (_closed.isCompleted) throw _closedError;
    final jumpClient = _client;
    if (jumpClient == null || jumpClient.isClosed) {
      throw const SshConnectException(
        SshFailure.unreachable,
        'The connection to the jump host was lost.',
      );
    }
    final nonce = List.generate(
      16,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final name = 'nexus-otp-$nonce';
    final Process relay;
    try {
      relay = await Process.start(helper, ['server', name, '$pid']);
    } on ProcessException {
      throw const SshConnectException(
        SshFailure.noSsh,
        'The Nexus SSH pipe helper could not start.',
      );
    }
    _helpers.add(relay);
    final ready = Completer<bool>();
    final connected = Completer<bool>();
    void ended() {
      if (!ready.isCompleted) ready.complete(false);
      if (!connected.isCompleted) connected.complete(false);
    }

    final stopped = relay.exitCode.then<void>((_) {
      _helpers.remove(relay);
      ended();
    });
    relay.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            if (line == 'READY' && !ready.isCompleted) ready.complete(true);
            if (line == 'CONNECTED' && !connected.isCompleted) {
              connected.complete(true);
            }
          },
          onDone: ended,
          onError: (Object _) => ended(),
        );
    unawaited(relay.stdin.done.then<void>((_) {}, onError: (Object _) {}));
    unawaited(_forward(relay, connected.future, stopped, jumpClient));
    try {
      if (!await ready.future.timeout(
            const Duration(seconds: 5),
            onTimeout: () => false,
          ) ||
          !identical(jumpClient, _client)) {
        throw const SshConnectException(
          SshFailure.server,
          'The Nexus SSH pipe helper did not become ready.',
        );
      }
      final child = await Process.start(
        program,
        arguments,
        environment: {...?environment, _pipeVariable: name},
      );
      if (!identical(jumpClient, _client)) {
        child.kill();
        throw _closedError;
      }
      unawaited(child.exitCode.then<void>((_) => relay.kill()));
      return child;
    } on Object {
      relay.kill();
      rethrow;
    }
  }

  Future<void> _forward(
    Process relay,
    Future<bool> connected,
    Future<void> stopped,
    SSHClient client,
  ) async {
    SSHForwardChannel? channel;
    Future<SSHForwardChannel>? opening;
    try {
      if (!await connected || !identical(client, _client)) return;
      final host = destination.hostName;
      final address = host.startsWith('[') && host.endsWith(']')
          ? host.substring(1, host.length - 1)
          : host;
      opening = client.forwardLocal(address, destination.port ?? 22);
      final forwarded = channel = await opening.timeout(
        const Duration(seconds: 12),
      );
      if (!_helpers.contains(relay) || !identical(client, _client)) return;
      final up = forwarded.sink
          .addStream(relay.stdout)
          .then((_) => forwarded.sink.close());
      final down = relay.stdin.addStream(forwarded.stream).then((_) async {
        await relay.stdin.flush();
        await relay.stdin.close();
      });
      await Future.any<void>([up, down.then((_) => stopped), stopped]);
    } on Object {
      // Closing the relay gives the OpenSSH child EOF.
    } finally {
      if (channel == null && opening != null) {
        unawaited(
          opening.then<void>((late) => late.close()).catchError((Object _) {}),
        );
      }
      if (channel != null) unawaited(channel.close().catchError((Object _) {}));
      relay.kill();
    }
  }
}

bool _matchesFingerprint(List<int> received, String expected) {
  if (received.length != expected.length) return false;
  var difference = 0;
  for (var i = 0; i < received.length; i++) {
    difference |= received[i] ^ expected.codeUnitAt(i);
  }
  return difference == 0;
}
