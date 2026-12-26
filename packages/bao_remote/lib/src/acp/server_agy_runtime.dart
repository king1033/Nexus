import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../claude/claude_environment.dart';
import '../platform/app_paths.dart';
import '../platform/machine_platform.dart';
import '../platform/process_tree.dart';
import '../rpc/rpc_peer.dart';
import 'acp_connection.dart';
import 'agy_authorization.dart';
import 'agy_process_transport.dart';
import 'agy_quota.dart';
import 'agy_release.dart';
import 'agy_runtime.dart';

/// Runs Antigravity on the server with a private data directory. Discovery
/// and launch are independent of the explicit installer.
class ServerAgyRuntime implements AgySessionRuntime {
  ServerAgyRuntime({
    required String dataRoot,
    this.probeTimeout = const Duration(seconds: 45),
    this.signInTimeout = const Duration(minutes: 5),
    @visibleForTesting AgyRelease? release,
  }) : _root = p.normalize(p.absolute(dataRoot, 'antigravity')),
       _release = release ?? AgyRelease();

  final String _root;
  final AgyRelease _release;
  // POSIX advisory locks are process-scoped. Also guard the same data root
  // across the independent runtimes attached to peers in this process.
  static final _installing = <String>{};
  final Duration probeTimeout;

  final Duration signInTimeout;
  bool _signingIn = false;
  static final _safeVersion = RegExp(r'^[0-9][0-9A-Za-z.+_-]*$');
  String get _home => p.join(_root, 'home');

  String get brainDir => p.join(_home, 'antigravity-cli', 'brain');
  String get _bin => p.join(_root, 'bin');
  static List<String> get _names => Platform.isWindows
      ? const ['antigravity.exe', 'agy.exe']
      : const ['antigravity', 'agy'];
  String _binary(String version) => p.join(_bin, version, _names.first);

  @override
  Future<String?> version() async =>
      (await _locate(await ClaudeEnvironment.of()))?.version;

  Future<String?> locate() async =>
      (await _locate(await ClaudeEnvironment.of()))?.path;

  String? get _installTarget => AgyRelease.targetOf(machinePlatform());
  bool get canInstall => _installTarget != null;

  /// Installs only if neither managed nor manually installed agy is present.
  Future<String> install(Future<void> cancel) async {
    final installKey = p.canonicalize(_bin);
    if (!_installing.add(installKey)) {
      throw const AgyUnavailable('Antigravity installation is already running');
    }
    var cancelled = false;
    unawaited(cancel.then((_) => cancelled = true));
    void checkCancelled() {
      if (cancelled) throw const RpcCancelled();
    }

    RandomAccessFile? lock;
    Directory? staging;
    try {
      final environment = await ClaudeEnvironment.of();
      checkCancelled();
      if (await _locate(environment) case (version: final current, path: _)) {
        checkCancelled();
        return current;
      }
      final target = _installTarget;
      if (target == null) {
        throw const AgyUnavailable(
          'Antigravity has no supported build for this host',
        );
      }
      final bin = await Directory(_bin).create(recursive: true);
      lock = await File(p.join(_bin, '.install.lock'))
          .open(mode: FileMode.append);
      try {
        await lock.lock(FileLock.exclusive);
      } on FileSystemException {
        throw const AgyUnavailable(
          'Antigravity installation is already running',
        );
      }
      checkCancelled();
      if (await _locate(environment) case (version: final current, path: _)) {
        checkCancelled();
        return current;
      }
      staging = await bin.createTemp('.install-');
      final part = File(p.join(staging.path, 'download.part'));
      final version = await _release.download(target, part, cancel);
      checkCancelled();
      final payload = Directory(p.join(staging.path, 'payload'));
      await payload.create();
      final binary = File(p.join(payload.path, _names.first));
      if (Platform.isWindows) {
        await part.rename(binary.path);
      } else {
        await _unpack(part, binary, cancel);
        checkCancelled();
        final chmod = await Process.run(_systemTool('chmod'), [
          '755',
          binary.path,
        ]);
        if (chmod.exitCode != 0) {
          throw const AgyUnavailable('Could not make Antigravity executable');
        }
      }
      final marker = File(p.join(staging.path, 'current'));
      await marker.writeAsString('$version\n', flush: true);
      if (await _locate(environment) case (version: final current, path: _)) {
        checkCancelled();
        return current;
      }
      checkCancelled();
      // Publish the complete build and then its marker. Never adopt or remove
      // an existing version directory, even if it lacks a valid marker.
      final destination = p.join(_bin, version);
      if (FileSystemEntity.typeSync(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const AgyUnavailable(
          'Antigravity version directory already exists',
        );
      }
      final published = payload.renameSync(destination);
      try {
        marker.renameSync(p.join(_bin, 'current'));
      } on FileSystemException {
        published.deleteSync(recursive: true);
        rethrow;
      }
      return version;
    } on FileSystemException {
      throw const AgyUnavailable(
        'Could not write the managed Antigravity installation',
      );
    } on ProcessException {
      throw const AgyUnavailable(
        'Could not run the host Antigravity installer tools',
      );
    } finally {
      try {
        await staging?.delete(recursive: true);
      } on FileSystemException {
        // Only the task-owned staging directory may need manual cleanup.
      } finally {
        try {
          await lock?.close();
        } finally {
          _installing.remove(installKey);
        }
      }
    }
  }

  static String _systemTool(String name) =>
      ['/usr/bin/$name', '/bin/$name'].firstWhere(
        (path) => File(path).existsSync(),
        orElse: () => '/usr/bin/$name',
      );

  /// Only a fixed member's bytes go to our file. Tar never extracts paths or
  /// links onto disk, and no file from the archive is executed by installation.
  static Future<void> _unpack(
    File part,
    File binary,
    Future<void> cancel,
  ) async {
    final child = await Process.start(
      _systemTool('tar'),
      ['-xOzf', part.path, 'antigravity'],
      environment: const {'PATH': '/usr/bin:/bin'},
      includeParentEnvironment: false,
    );
    final timeout = Timer(const Duration(minutes: 2), () {
      child.kill(ProcessSignal.sigkill);
    });
    final errors = child.stderr.drain<void>();
    var cancelled = false;
    var exited = false;
    final exit = child.exitCode.then((code) {
      exited = true;
      return code;
    });
    unawaited(
      cancel.then((_) {
        cancelled = true;
        if (!exited) child.kill(ProcessSignal.sigkill);
      }),
    );
    try {
      final file = await binary.open(mode: FileMode.write);
      var length = 0;
      try {
        await for (final bytes in child.stdout) {
          length += bytes.length;
          if (length > AgyRelease.maxArtifactBytes) {
            throw const AgyUnavailable('Antigravity executable is too large');
          }
          await file.writeFrom(bytes);
        }
      } finally {
        await file.close();
      }
      final code = await exit;
      if (cancelled) throw const RpcCancelled();
      if (code != 0 || length == 0) {
        throw const AgyUnavailable(
          'Could not unpack the Antigravity executable',
        );
      }
    } finally {
      timeout.cancel();
      if (!exited) child.kill(ProcessSignal.sigkill);
      await (exit, errors).wait;
    }
  }

  Future<({String path, String version})?> _locate(
    Map<String, String> env,
  ) async {
    try {
      final version = (await File(
        p.join(_bin, 'current'),
      ).readAsString()).trim();
      if (_safeVersion.hasMatch(version) && await _runnable(_binary(version))) {
        return (path: _binary(version), version: version);
      }
    } on FileSystemException {
      // No managed build. The user's login PATH may already supply one.
    }
    final path = env['PATH'] ?? env['Path'] ?? env['path'] ?? '';
    final home = AppPaths.home(env);
    final dirs = {
      for (final item in path.split(Platform.isWindows ? ';' : ':'))
        if (item.trim().isNotEmpty) item.trim(),
      if (Platform.isWindows)
        if (env['LOCALAPPDATA'] case final appData?
            when p.isAbsolute(appData)) ...[
          p.join(appData, 'agy', 'bin'),
          p.join(appData, 'Programs', 'antigravity'),
          p.join(appData, 'antigravity', 'bin'),
        ],
      if (p.isAbsolute(home)) ...[
        p.join(home, '.antigravity', 'bin'),
        p.join(home, '.local', 'bin'),
      ],
    };
    for (final dir in dirs) {
      if (!p.isAbsolute(dir)) continue;
      for (final name in _names) {
        final candidate = p.normalize(p.join(dir, name));
        if (await _runnable(candidate)) {
          return (path: candidate, version: 'system');
        }
      }
    }
    return null;
  }

  static Future<bool> _runnable(String path) async {
    final stat = await FileStat.stat(path);
    return stat.type == FileSystemEntityType.file &&
        (Platform.isWindows || stat.mode & 0x49 != 0);
  }

  static const _missing = AgyUnavailable(
    'Antigravity is not installed on this host',
    notInstalled: true,
  );

  @override
  Future<AcpTransport> start(String cwd) async {
    final environment = await ClaudeEnvironment.of();
    final binary = (await _locate(environment))?.path;
    if (binary == null) throw _missing;
    await Directory(_home).create(recursive: true);
    try {
      final process = await Process.start(
        binary,
        ['acp', '--disable-telemetry', '--gemini-dir', _home],
        workingDirectory: cwd,
        environment: processEnvironment(environment, linux: Platform.isLinux),
        includeParentEnvironment: false,
      );
      return AgyProcessTransport(process);
    } on ProcessException catch (error) {
      throw AgyUnavailable(
        'Antigravity could not start on this host',
        detail: error.message,
      );
    }
  }

  /// Deletes what Antigravity kept on this host of the conversation [id]:
  /// its artifacts under the server's private data directory.
  Future<void> deleteSession(String id) => deleteProbeSession(id);

  /// Removes the artifacts of a probe session after its ACP process exits.
  Future<void> deleteProbeSession(String id) async {
    if (!RegExp(r'^[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$')
        .hasMatch(id)) {
      return;
    }
    final data = p.join(_home, 'antigravity-cli');
    for (final entry in [
      p.join(data, 'brain', id),
      p.join(data, 'annotations', '$id.pbtxt'),
      for (final suffix in ['', '-journal', '-wal', '-shm'])
        p.join(data, 'conversations', '$id.db$suffix'),
    ]) {
      try {
        final type = await FileSystemEntity.type(entry, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          await Directory(entry).delete(recursive: true);
        } else if (type == FileSystemEntityType.file) {
          await File(entry).delete();
        }
      } on FileSystemException {
        // Already gone or still being released by the CLI.
      }
    }
  }

  Future<List<AgyModel>> models(Future<void> cancel) => _probe(
    const ['models'],
    (stdout) {
      final models = parseAgyModels(stdout);
      return models.isEmpty ? null : models;
    },
    cancel,
    failure: 'Antigravity did not list its models on this host',
    timeout: 'Antigravity model discovery timed out on this host',
  );

  Future<AgyQuota> quota(Future<void> cancel) => _probe(
    const ['usage', '--json'],
    parseAgyUsageOutput,
    cancel,
    failure: 'Antigravity did not report its quota on this host',
    timeout: 'Antigravity quota discovery timed out on this host',
  );

  Future<void> signIn(
    Future<void> cancel,
    void Function(
      AgyAuthorization,
      Future<void> Function(String, String?) submit,
    )
    announce,
  ) async {
    if (_signingIn) {
      throw const AgyUnavailable('Antigravity sign-in is already running');
    }
    _signingIn = true;
    var cancelled = false;
    unawaited(cancel.then((_) => cancelled = true));
    try {
      final base = await ClaudeEnvironment.of();
      final binary = (await _locate(base))?.path;
      if (cancelled) throw const RpcCancelled();
      if (binary == null) throw _missing;
      await Directory(_home).create(recursive: true);
      if (cancelled) throw const RpcCancelled();
      final Process child;
      try {
        child = await Process.start(
          binary,
          ['acp', '--login', '--disable-telemetry', '--gemini-dir', _home],
          workingDirectory: _home,
          environment: processEnvironment(base, linux: Platform.isLinux),
          includeParentEnvironment: false,
        );
      } on ProcessException {
        throw const AgyUnavailable('Antigravity sign-in could not start');
      }
      child.stdin.done.ignore();
      final http = HttpClient()
        ..findProxy = ((_) => 'DIRECT')
        ..connectionFactory = (uri, _, _) async {
          // Resolve the supported callback names to loopback without DNS.
          if (uri.host == 'localhost') {
            return ConnectionTask.fromSocket(
              _connectLocalhost(uri.port),
              () {},
            );
          }
          final address = uri.host == '::1'
              ? InternetAddress.loopbackIPv6
              : InternetAddress.loopbackIPv4;
          return Socket.startConnect(address, uri.port);
        };
      var authorized = false;
      var submitted = false;
      var finished = false;
      void receive(String line) {
        if (authorized || cancelled || finished) return;
        final challenge = AgyAuthorization.fromLine(line);
        if (challenge == null) return;
        authorized = true;
        announce(challenge, (code, state) async {
          if (submitted ||
              cancelled ||
              finished ||
              !AgyAuthorization.validCode(code) ||
              (challenge.manual ? state != null : state != challenge.state)) {
            throw const AgyUnavailable(
              'Antigravity authorization was not accepted',
            );
          }
          submitted = true;
          try {
            if (challenge.manual) {
              child.stdin.writeln(code);
              await child.stdin.flush();
            } else {
              final destination = challenge.redirect;
              final request = await http
                  .getUrl(
                    destination.replace(
                      queryParameters: {'code': code, 'state': state!},
                    ),
                  )
                  .timeout(const Duration(seconds: 5));
              if (cancelled || finished) {
                request.abort();
                throw const RpcCancelled();
              }
              request.followRedirects = false;
              final response = await request.close().timeout(
                const Duration(seconds: 5),
              );
              // The CLI may exit as soon as it handles the callback.
              if (response.statusCode < 200 || response.statusCode >= 400) {
                throw const AgyUnavailable('Antigravity callback was rejected');
              }
              response.drain<void>().ignore();
            }
          } on Object {
            throw const AgyUnavailable(
              'Antigravity authorization was not accepted',
            );
          }
        });
      }

      // Inspect bounded lines and publish only the validated authorization URL.
      final output = _readAuthorization(child.stdout, receive);
      final errors = _readAuthorization(child.stderr, receive);
      var exited = false;
      final exit = child.exitCode.then((code) {
        exited = true;
        return code;
      });
      final done = (exit, output, errors).wait;
      try {
        if (cancelled) throw const RpcCancelled();
        final (code, _, _) = await Future.any([
          done,
          cancel.then<Never>((_) => throw const RpcCancelled()),
        ]).timeout(signInTimeout);
        if (cancelled) throw const RpcCancelled();
        if (code != 0) {
          throw const AgyUnavailable('Antigravity sign-in did not finish');
        }
      } on TimeoutException {
        throw const AgyUnavailable('Antigravity sign-in timed out');
      } finally {
        finished = true;
        http.close(force: true);
        if (!exited) killProcessTree(child.pid, ProcessSignal.sigkill);
        child.stdin.close().ignore();
        await done
            .then<void>((_) {}, onError: (Object _) {})
            .timeout(const Duration(seconds: 3), onTimeout: () {});
      }
    } finally {
      _signingIn = false;
    }
  }

  static Future<Socket> _connectLocalhost(int port) async {
    const timeout = Duration(seconds: 2);
    try {
      return await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: timeout,
      );
    } on SocketException {
      return Socket.connect(
        InternetAddress.loopbackIPv6,
        port,
        timeout: timeout,
      );
    }
  }

  static Future<void> _readAuthorization(
    Stream<List<int>> stream,
    void Function(String) receive,
  ) async {
    const limit = 8192;
    final line = StringBuffer();
    var overflowed = false;
    await for (final chunk in stream.transform(
      const Utf8Decoder(allowMalformed: true),
    )) {
      for (final char in chunk.codeUnits) {
        if (char == 10 || char == 13) {
          if (!overflowed && line.isNotEmpty) receive(line.toString());
          line.clear();
          overflowed = false;
        } else if (line.length < limit) {
          line.writeCharCode(char);
        } else {
          overflowed = true;
        }
      }
    }
    if (!overflowed && line.isNotEmpty) receive(line.toString());
  }

  /// Timeout and RPC cancellation end the probe. CLI diagnostics remain on
  /// the host.
  Future<T> _probe<T>(
    List<String> args,
    T? Function(String) parse,
    Future<void> cancel, {
    required String failure,
    required String timeout,
  }) async {
    var cancelled = false;
    unawaited(cancel.then((_) => cancelled = true));
    final base = await ClaudeEnvironment.of();
    final binary = (await _locate(base))?.path;
    if (cancelled) throw const RpcCancelled();
    if (binary == null) throw _missing;
    final env = processEnvironment(base, linux: Platform.isLinux);
    await Directory(_home).create(recursive: true);
    Directory? temporary;
    try {
      temporary = await Directory.systemTemp.createTemp('nexus-agy-probe-');
    } on FileSystemException {
      // Still probe without the optional diagnostics log.
    }
    final log = temporary == null
        ? null
        : File(p.join(temporary.path, 'probe.log'));
    try {
      return await _withGeminiHome(env, (effective) async {
        if (cancelled) throw const RpcCancelled();
        Future<(int, String, String)> runOnce(List<String> arguments) async {
          final Process child;
          try {
            child = await Process.start(
              binary,
              arguments,
              workingDirectory: _home,
              environment: effective,
              includeParentEnvironment: false,
            );
          } on ProcessException {
            throw const AgyUnavailable(
              'Antigravity could not start on this host',
            );
          }
          unawaited(child.stdin.done.catchError((Object _) {}));
          unawaited(child.stdin.close().catchError((Object _) {}));
          final output = _limitedOutput(child.stdout);
          final errors = _limitedOutput(child.stderr);
          var exited = false;
          final exit = child.exitCode.then((code) {
            exited = true;
            return code;
          });
          final done = (exit, output, errors).wait;
          var finished = false;
          try {
            final (code, stdout, stderr) = await Future.any([
              done,
              cancel.then<Never>((_) => throw const RpcCancelled()),
            ]).timeout(probeTimeout);
            finished = true;
            return (code, stdout, stderr);
          } on TimeoutException {
            throw AgyUnavailable(timeout);
          } finally {
            if (!finished) {
              if (!exited) {
                if (Platform.isWindows) {
                  killProcessTree(child.pid);
                } else {
                  child.kill(ProcessSignal.sigkill);
                }
              }
              await done
                  .timeout(const Duration(seconds: 3))
                  .then<void>((_) {}, onError: (Object _) {});
            }
          }
        }

        var said = '';
        Future<T?> attempt(List<String> arguments) async {
          final (code, stdout, stderr) = await runOnce(arguments);
          if (code == 0) {
            final result = parse(stdout);
            if (result != null) return result;
          }
          said = '$stdout\n$stderr';
          return null;
        }

        final first = await attempt([
          if (log != null) ...['--log-file', log.path],
          ...args,
        ]);
        if (first != null) return first;
        if (log != null && !isAgySignInRequired(said) && !log.existsSync()) {
          // Older CLIs do not support --log-file: retry without it.
          final fallback = await attempt(args);
          if (fallback != null) return fallback;
        }
        if (isAgySignInRequired(said)) {
          // A network failure while refreshing or validating the cached token
          // prints a sign-in prompt too: keep the signed-in state.
          if (log != null && agyLogHasNetworkAuthError(log.path)) {
            throw AgyUnavailable(failure);
          }
          throw const AgyUnavailable(
            'Sign in to Antigravity on the SSH host',
            signIn: true,
          );
        }
        throw AgyUnavailable(failure);
      });
    } finally {
      if (temporary != null) {
        try {
          await temporary.delete(recursive: true);
        } on FileSystemException {
          // Best-effort cleanup of the temporary diagnostics directory.
        }
      }
    }
  }

  static Future<String> _limitedOutput(Stream<List<int>> stream) async {
    const limit = 1 << 20;
    final bytes = <int>[];
    await for (final chunk in stream) {
      if (bytes.length == limit) continue;
      bytes.addAll(chunk.take(limit - bytes.length));
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// `models` has no --gemini-dir option. Point it at the same file-token
  /// store as ACP without copying tokens or changing the host's real HOME.
  Future<T> _withGeminiHome<T>(
    Map<String, String> env,
    Future<T> Function(Map<String, String>) use,
  ) async {
    if (Platform.isWindows ||
        (env['AGY_CLI_FORCE_FILE_TOKEN_STORAGE'] ?? '').isEmpty &&
            !await File(
              p.join(_home, 'antigravity-cli', 'antigravity-oauth-token'),
            ).exists()) {
      return use(env);
    }
    final temporary = await Directory.systemTemp.createTemp('nexus-agy-');
    final gemini = Link(p.join(temporary.path, '.gemini'));
    try {
      await gemini.create(_home);
      final originalHome = env['HOME'];
      return await use({
        ...env,
        if (originalHome != null && originalHome.isNotEmpty) ...{
          'XDG_CONFIG_HOME':
              env['XDG_CONFIG_HOME'] ?? p.join(originalHome, '.config'),
          'XDG_CACHE_HOME':
              env['XDG_CACHE_HOME'] ?? p.join(originalHome, '.cache'),
          'XDG_DATA_HOME':
              env['XDG_DATA_HOME'] ?? p.join(originalHome, '.local', 'share'),
        },
        'HOME': temporary.path,
      });
    } finally {
      // This is our fresh directory; never follow the link into the token store.
      await temporary
          .delete(recursive: true)
          .catchError((Object _) => temporary);
    }
  }

  /// Headless Linux uses the file token in --gemini-dir rather than waiting
  /// for the system keyring. A host's explicit configuration still wins.
  static Map<String, String> processEnvironment(
    Map<String, String> base, {
    required bool linux,
  }) => {
    ...base,
    'AGY_CLI_DISABLE_AUTO_UPDATE': 'true',
    if (linux &&
        (base['AGY_CLI_FORCE_FILE_TOKEN_STORAGE'] ?? '').isEmpty &&
        (base['DISPLAY'] ?? '').isEmpty &&
        (base['WAYLAND_DISPLAY'] ?? '').isEmpty)
      'AGY_CLI_FORCE_FILE_TOKEN_STORAGE': '1',
  };

  @override
  void warm() {}
}
