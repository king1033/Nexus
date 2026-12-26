import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:bao_remote/acp.dart'
    show
        AgyOnboardingLogWatcher,
        AgyProcessTransport,
        AgySignInBrowserShim,
        agyLogHasNetworkAuthError,
        isAgySignInRequired,
        isAgyWebSocketOnboardingRegression,
        parseAgyUsageOutput;
import 'package:bao_remote/local.dart' show ClaudeEnvironment;
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import '../../network/network_proxy_io.dart';
import '../../platform/child_process_registry.dart';
import '../../platform/data_dir.dart';
import '../../workspace/editor_launcher.dart' show openExternal;
import '../acp/acp_connection.dart';
import 'agy_local_credentials_io.dart';
import 'agy_runtime.dart';

AgyRuntime localAgyRuntime() => LocalAgyRuntime();

/// Broadcast stream emitting updated local Antigravity quotas (or `null`
/// after sign-out), so open quota bars and settings stay in sync.
Stream<AgyQuota?> get localAgyQuotaUpdates => LocalAgyRuntime.quotaUpdates;

/// agy on this machine, kept under `<data>/antigravity`: its builds in
/// `bin/<version>`, its conversations and settings in `home` (agy's
/// `--gemini-dir`).
class LocalAgyRuntime implements AgyRuntime, AgyCredentialSync {
  LocalAgyRuntime({
    String? root,
    Future<Map<String, String>> Function()? environment,
    @visibleForTesting Future<void> Function(String url)? openUrl,
    @visibleForTesting this.probeCredential,
  }) : _rootOverride = root,
       _environment = environment ?? ClaudeEnvironment.of,
       _openUrlOverride = openUrl;

  final String? _rootOverride;
  final Future<Map<String, String>> Function() _environment;
  final Future<void> Function(String url)? _openUrlOverride;

  @visibleForTesting
  final Future<LocalAgyCredential?> Function({
    required Map<String, String> environment,
    required String geminiDir,
  })?
  probeCredential;

  String? _lastCredentialFingerprint;
  String? _lastCredentialAccount;
  String? _effectiveFingerprint;
  Future<AgyCredentialSyncResult>? _syncInFlight;

  String get root =>
      _rootOverride ?? p.join(DataDirectory.current.path, 'antigravity');

  /// agy's `--gemini-dir`: what it keeps, apart from the terminal's.
  String get home => p.join(root, 'home');

  String get _bin => p.join(root, 'bin');

  /// Which build is in use, by its version.
  File get _current => File(p.join(_bin, 'current'));

  static String get _exe => Platform.isWindows ? '.exe' : '';

  String _executableOf(String version) =>
      p.join(_bin, version, 'antigravity$_exe');

  /// The processes running, kept track of across runs (see
  /// [ChildProcessRegistry]).
  static final registry = ChildProcessRegistry(
    file: File(DataDirectory.current.processRegistryFile('antigravity')),
    recognizes: (command) =>
        command.contains(' acp') && command.contains('antigravity'),
  );

  /// The running ones, to end as the app quits.
  static final Set<Process> _live = {};

  @override
  Future<String?> version() async {
    try {
      final version = (await _current.readAsString()).trim();
      if (version.isEmpty || !File(_executableOf(version)).existsSync()) {
        return null;
      }
      return version;
    } on FileSystemException {
      return null;
    }
  }

  Future<String> _executable() async {
    final version = await this.version();
    if (version == null) {
      throw const AgyUnavailable(
        'Antigravity is not installed',
        notInstalled: true,
      );
    }
    return _executableOf(version);
  }

  Future<Map<String, String>> _runEnvironment() async => {
    ...await _environment(),
    ...await NetworkProxy.instance.environment(),
    // BaoCode updates it (see [install]): agy's own updater would swap the
    // build under the sessions running on it.
    'AGY_CLI_DISABLE_AUTO_UPDATE': 'true',
  };

  /// `agy acp` as each conversation runs it: its conversations in [home].
  List<String> get _acpArguments => [
    'acp',
    '--disable-telemetry',
    '--gemini-dir',
    home,
  ];

  @override
  Future<AgyCredentialSyncResult> syncCredentials() => _syncInFlight ??=
      _syncCredentials().whenComplete(() => _syncInFlight = null);

  Future<AgyCredentialSyncResult> _syncCredentials() async {
    final env = await _runEnvironment();
    final probed = await (probeCredential ?? probeLocalAgyCredential)(
      environment: env,
      geminiDir: home,
    );
    if (probed == null) return AgyCredentialSyncResult.unchanged;

    final prevProbe = _lastCredentialFingerprint;
    final prevAccount = _lastCredentialAccount ?? signedInAccount;
    _lastCredentialFingerprint = probed.fingerprint;

    if (prevProbe == null) {
      final account = probed.email ?? prevAccount;
      if (account != null) _lastCredentialAccount = account;
      _effectiveFingerprint ??= probed.email != null
          ? probed.fingerprint
          : (account != null ? 'account:$account' : probed.fingerprint);
      // Disk caches may have been written for a different account before this
      // app started (e.g. switched externally while Nexus was closed): clear
      // them so models and quota reflect the current account.
      final staleCache =
          probed.email != null &&
          prevAccount != null &&
          probed.email != prevAccount;
      if (staleCache) {
        dropSpare();
        _clearAccount();
      }
      return AgyCredentialSyncResult(
        changed: staleCache,
        switched: false,
        account: account,
        fingerprint: _effectiveFingerprint,
      );
    }

    if (probed.fingerprint == prevProbe) {
      return AgyCredentialSyncResult(
        changed: false,
        account: probed.email ?? _lastCredentialAccount ?? signedInAccount,
        fingerprint: _effectiveFingerprint ?? probed.fingerprint,
      );
    }

    var account = probed.email;
    var refreshedModels = false;
    if (account == null) {
      // Metadata-only probe (macOS Keychain mdat without -w): refresh models
      // once to distinguish a true account switch from a same-account access
      // token refresh.
      final currentRoot = root;
      final generation = _authGeneration;
      final listing = _listing ??= _listModels(currentRoot, generation)
          .whenComplete(() {
            if (_authGeneration == generation) _listing = null;
          });
      try {
        await listing;
        account = _catalog?.account;
        refreshedModels = true;
      } on Object {
        // Best-effort lookup; proceed with switch handling below.
      }
      if (prevAccount != null && account != null && account == prevAccount) {
        return AgyCredentialSyncResult(
          changed: false,
          account: account,
          fingerprint: _effectiveFingerprint,
        );
      }
    }

    dropSpare();
    if (refreshedModels) {
      _resetQuota();
    } else {
      _clearAccount();
    }
    _lastCredentialAccount = account;
    _effectiveFingerprint = probed.email != null
        ? probed.fingerprint
        : (account != null ? 'account:$account' : probed.fingerprint);
    return AgyCredentialSyncResult(
      changed: true,
      switched: true,
      account: account,
      fingerprint: _effectiveFingerprint,
    );
  }

  @override
  Future<AcpTransport> start(String cwd) async {
    if (!Directory(cwd).existsSync()) {
      throw AgyUnavailable('The folder $cwd is gone');
    }
    await syncCredentials();
    if (_takeSpare() case final spare?) {
      warm();
      return spare;
    }
    final transport = await _launch(cwd);
    warm();
    return transport;
  }

  Future<AgyProcessTransport> _launch(
    String cwd, {
    Map<String, String>? environment,
    List<String> extraArguments = const [],
  }) async {
    await registry.reaped;
    final executable = await _executable();
    await Directory(home).create(recursive: true);
    try {
      final process = await Process.start(
        executable,
        [..._acpArguments, ...extraArguments],
        workingDirectory: cwd,
        environment: environment ?? await _runEnvironment(),
        includeParentEnvironment: Platform.isWindows,
      );
      _live.add(process);
      unawaited(registry.add(process.pid));
      return AgyProcessTransport(
        process,
        onExit: () {
          _live.remove(process);
          unawaited(registry.remove(process.pid));
        },
      );
    } on ProcessException catch (error) {
      throw AgyUnavailable(
        'Antigravity could not start',
        detail: '$executable\n${error.message}',
      );
    }
  }

  // --- A spare -------------------------------------------------------------------

  /// An agy up and booted, kept a while for the next conversation to start
  /// on at once: its backend boots on the first session asked of it,
  /// asking Google for the account and its models (seconds). Made as one
  /// is started, and on [warm].
  static AgyProcessTransport? _spare;
  static Timer? _spareEnds;
  static bool _warming = false;
  static const _spareFor = Duration(minutes: 10);
  static const _wait = Duration(seconds: 60);

  static AgyProcessTransport? _takeSpare() {
    _spareEnds?.cancel();
    final spare = _spare;
    _spare = null;
    return spare == null || spare.ended ? null : spare;
  }

  static void _keepSpare(AgyProcessTransport transport) {
    if (_spare case final kept? when !kept.ended) {
      transport.close();
      return;
    }
    _spare = transport;
    _spareEnds?.cancel();
    _spareEnds = Timer(_spareFor, dropSpare);
  }

  /// Ends the spare: one booted before a sign-in has the account before.
  static void dropSpare() => _takeSpare()?.close();

  @override
  void warm() => unawaited(_warm());

  Future<void> _warm() async {
    if (_warming || (_spare?.ended == false)) return;
    _warming = true;
    try {
      if (await version() == null) return;
      await Directory(home).create(recursive: true);
      final transport = await _launch(home);
      final connection = _query(transport);
      try {
        await connection.request('initialize', agyHello).timeout(_wait);
        // Its backend boots on the first session asked of it.
        await connection.request('session/list', {}).timeout(_wait);
      } on Object {
        connection.close();
        return;
      }
      connection.detach();
      _keepSpare(transport);
    } on Object {
      // None then: the next starts its own.
    } finally {
      _warming = false;
    }
  }

  /// A connection that answers nothing agy asks.
  static AcpConnection _query(AcpTransport transport) => AcpConnection(
    transport,
    onRequest: (method, _) async =>
        throw AcpError(-32601, 'Method not found: $method'),
    onNotification: (_, _) {},
  );

  // --- Installing ----------------------------------------------------------------

  /// Google's release feed: `<feed>/<os>_<arch>.json` tells the version,
  /// its download and its SHA-512 (as `agy update` reads it).
  static const feed =
      'https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests';

  /// Where its builds are, the only place a download is taken from.
  static const _downloads =
      'https://storage.googleapis.com/antigravity-public/antigravity-cli/';

  static String get _target {
    final os = switch (Platform.operatingSystem) {
      'macos' => 'darwin',
      final os => os,
    };
    final arch = switch (Abi.current()) {
      Abi.macosArm64 || Abi.linuxArm64 || Abi.windowsArm64 => 'arm64',
      _ => 'amd64',
    };
    return '${os}_$arch';
  }

  Future<Map<String, Object?>> _manifest(HttpClient client) async {
    final request = await client.getUrl(Uri.parse('$feed/$_target.json'));
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    if (response.statusCode != 200) {
      throw AgyUnavailable(
        'Antigravity’s release feed answered ${response.statusCode}',
      );
    }
    return switch (jsonDecode(text)) {
      final Map<String, Object?> json => json,
      _ => const {},
    };
  }

  Future<T> _feed<T>(Future<T> Function(HttpClient client) use) async {
    final client = HttpClient();
    try {
      return await use(client);
    } on SocketException catch (error) {
      throw AgyUnavailable(
        'Antigravity’s release feed could not be reached',
        detail: error.message,
      );
    } on HandshakeException catch (error) {
      throw AgyUnavailable(
        'Antigravity’s release feed could not be reached',
        detail: error.message,
      );
    } finally {
      client.close();
    }
  }

  @override
  Future<String> latestVersion() => _feed((client) async {
    final version = (await _manifest(client))['version'];
    if (version is! String || !_versionPattern.hasMatch(version)) {
      throw const AgyUnavailable('Antigravity’s release feed said nothing');
    }
    return version;
  });

  static final _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');

  @override
  Future<void> install({void Function(double progress)? onProgress}) =>
      _feed((client) async {
        final manifest = await _manifest(client);
        final (version, url, sha) = (
          manifest['version'],
          manifest['url'],
          manifest['sha512'],
        );
        if (version is! String ||
            !_versionPattern.hasMatch(version) ||
            url is! String ||
            !url.startsWith(_downloads) ||
            sha is! String) {
          throw const AgyUnavailable('Antigravity’s release feed said nothing');
        }
        final folder = Directory(p.join(_bin, version));
        final target = File(_executableOf(version));
        if (!target.existsSync()) {
          await _download(client, url, sha, folder, target, onProgress);
        }
        final before = await this.version();
        await _current.writeAsString(version, flush: true);
        dropSpare();
        // The build before, unless sessions still run on it: then the
        // next install takes it.
        if (before != null && before != version && _live.isEmpty) {
          await Directory(p.join(_bin, before))
              .delete(recursive: true)
              .catchError((_) => Directory(''));
        }
      });

  Future<void> _download(
    HttpClient client,
    String url,
    String sha,
    Directory folder,
    File target,
    void Function(double progress)? onProgress,
  ) async {
    if (folder.existsSync()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    final download = File(p.join(folder.path, 'download.part'));
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw AgyUnavailable(
          'Antigravity could not be downloaded (${response.statusCode})',
        );
      }
      final total = response.contentLength;
      var received = 0;
      final sink = download.openWrite();
      final digest = _DigestSink();
      final hasher = sha512.startChunkedConversion(digest);
      await for (final chunk in response) {
        sink.add(chunk);
        hasher.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call(received / total);
      }
      await sink.close();
      hasher.close();
      if ('${digest.value}' != sha.toLowerCase()) {
        throw const AgyUnavailable(
          'Antigravity’s download did not match its checksum',
        );
      }
      if (url.endsWith('.tar.gz')) {
        final result = await Process.run('tar', [
          '-xzf',
          download.path,
          '-C',
          folder.path,
        ]);
        await download.delete();
        final binary = File(p.join(folder.path, 'antigravity'));
        if (result.exitCode != 0 || !binary.existsSync()) {
          throw AgyUnavailable(
            'Antigravity could not be unpacked',
            detail: '${result.stderr}',
          );
        }
        if (binary.path != target.path) await binary.rename(target.path);
        await Process.run('chmod', ['755', target.path]);
      } else {
        await download.rename(target.path);
      }
    } on Object {
      if (folder.existsSync()) {
        await folder.delete(recursive: true).catchError((_) => folder);
      }
      rethrow;
    }
  }

  // --- The account -----------------------------------------------------------------

  String? _catalogRoot;
  _AccountCatalog? _catalog;
  Future<List<AgyModel>>? _listing;
  Future<List<AgyModel>>? _modelsRequest;
  var _authGeneration = 0;

  void _useCatalogRoot(String currentRoot) {
    if (_catalogRoot == currentRoot) return;
    _catalogRoot = currentRoot;
    _authGeneration++;
    _listing = null;
    _catalog = _AccountCatalog.read(currentRoot);
    _resetQuota();
  }

  final _quotaChanges = StreamController<void>.broadcast();
  ({AgyQuota quota, DateTime time})? _quota;
  Future<AgyQuota>? _quotaRequest;

  /// Broadcasts quota updates (or `null` after sign-out) so both the settings
  /// page and open chat quota bars stay in sync without re-spawning `agy`.
  static final StreamController<AgyQuota?> _quotaUpdates =
      StreamController<AgyQuota?>.broadcast();

  static Stream<AgyQuota?> get quotaUpdates => _quotaUpdates.stream;

  @override
  Stream<void> get quotaChanges => _quotaChanges.stream;

  @override
  AgyQuota? get cachedQuota {
    _useCatalogRoot(root);
    return _quota?.quota;
  }

  @override
  Future<AgyQuota> quota({bool refresh = false}) async {
    final currentRoot = root;
    _useCatalogRoot(currentRoot);
    final synced = (await syncCredentials()).changed;
    if (_quota case (:final quota, :final time)?
        when !refresh &&
            !synced &&
            DateTime.now().difference(time) < const Duration(minutes: 1)) {
      return quota;
    }
    if (_quotaRequest case final running?) return running;
    final generation = _authGeneration;
    return _quotaRequest = _readQuota(currentRoot, generation).whenComplete(() {
      if (_authGeneration == generation) _quotaRequest = null;
    });
  }

  Future<AgyQuota> _readQuota(String currentRoot, int generation) async {
    final executable = await _executable();
    final profile = await Directory(home).create(recursive: true);
    final environment = await _runEnvironment();
    Directory? temporary;
    try {
      temporary = await Directory.systemTemp.createTemp('nexus-agy-quota-');
    } on FileSystemException {
      // Still query without the optional diagnostics log.
    }
    final log = temporary == null
        ? null
        : File(p.join(temporary.path, 'usage.log'));
    try {
      Future<(int, String, String)> run(List<String> args) =>
          _runProbe(executable, profile.path, environment, args);
      var said = '';
      Future<AgyQuota?> attempt(List<String> args) async {
        final (code, output, errors) = await run(args);
        if (generation != _authGeneration || root != currentRoot) {
          throw const AgyUnavailable(
            'Antigravity sign-in changed during discovery',
          );
        }
        if (parseAgyUsageOutput(output) case final result? when code == 0) {
          _quota = (quota: result, time: DateTime.now());
          _quotaChanges.add(null);
          _quotaUpdates.add(result);
          return result;
        }
        said = '$output\n$errors';
        return null;
      }

      // The dedicated `usage --json` command stays silent when token refresh
      // fails; `--print /usage` starts a browser sign-in in that case. Retry
      // without `--log-file` for older CLIs that do not support it.
      final first = await attempt([
        if (log != null) ...['--log-file', log.path],
        'usage',
        '--json',
      ]);
      if (first != null) return first;
      if (log != null && !isAgySignInRequired(said) && !log.existsSync()) {
        final fallback = await attempt(const ['usage', '--json']);
        if (fallback != null) return fallback;
      }
      if (isAgySignInRequired(said)) {
        // A network failure while refreshing or validating the cached token
        // prints a sign-in prompt too: keep the signed-in state.
        if (log != null && agyLogHasNetworkAuthError(log.path)) {
          throw const AgyUnavailable('Antigravity did not report its quota');
        }
        _clearAccount();
        throw const AgyUnavailable('Sign in to Antigravity', signIn: true);
      }
      throw const AgyUnavailable('Antigravity did not report its quota');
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

  void _resetQuota() {
    _quotaRequest = null;
    if (_quota == null) return;
    _quota = null;
    _quotaChanges.add(null);
    _quotaUpdates.add(null);
  }

  @override
  String? get signedInAccount {
    _useCatalogRoot(root);
    return _catalog?.account ?? _lastCredentialAccount;
  }

  @override
  Future<List<AgyModel>> models({bool refresh = false}) {
    final currentRoot = root;
    _useCatalogRoot(currentRoot);
    if (_listing case final running?) return running;
    if (_modelsRequest case final running?) return running;
    late final Future<List<AgyModel>> tracked;
    tracked = _syncAndListModels(currentRoot, refresh).whenComplete(() {
      if (identical(_modelsRequest, tracked)) _modelsRequest = null;
    });
    return _modelsRequest = tracked;
  }

  Future<List<AgyModel>> _syncAndListModels(
    String currentRoot,
    bool refresh,
  ) async {
    final before = _catalog;
    await syncCredentials();
    if (_catalog case final catalog?
        when !refresh || !identical(catalog, before)) {
      return catalog.models;
    }
    if (_listing case final running?) return running;
    final generation = _authGeneration;
    final operation = _listModels(currentRoot, generation);
    return _listing = operation.whenComplete(() {
      if (_authGeneration == generation) _listing = null;
    });
  }

  Future<List<AgyModel>> _listModels(String currentRoot, int generation) async {
    final executable = await _executable();
    final profile = await Directory(home).create(recursive: true);
    final environment = await _runEnvironment();
    Directory? temporary;
    try {
      temporary = await Directory.systemTemp.createTemp('nexus-agy-models-');
    } on FileSystemException {
      // The catalog is still available without the optional account log.
    }
    final log = temporary == null
        ? null
        : File(p.join(temporary.path, 'models.log'));
    try {
      Future<(int, String, String)> run(List<String> args) =>
          _runProbe(executable, profile.path, environment, args);
      var (code, output, errors) = await run([
        if (log != null) ...['--log-file', log.path],
        'models',
      ]);
      if (log != null &&
          !isAgySignInRequired('$output\n$errors') &&
          !log.existsSync()) {
        // Older CLIs do not support --log-file: retry without it.
        (code, output, errors) = await run(const ['models']);
      }
      if (generation != _authGeneration || root != currentRoot) {
        throw const AgyUnavailable(
          'Antigravity sign-in changed during discovery',
        );
      }
      final models = code == 0 ? parseAgyModels(output) : const <AgyModel>[];
      if (models.isNotEmpty) {
        final catalog = _AccountCatalog(
          _readAccount(log),
          List.unmodifiable(models),
        );
        _catalog = catalog;
        catalog.save(currentRoot);
        return catalog.models;
      }
      if (isAgySignInRequired('$output\n$errors')) {
        // A network failure while refreshing or validating the cached token
        // prints a sign-in prompt too: keep the signed-in state.
        if (log != null && agyLogHasNetworkAuthError(log.path)) {
          throw const AgyUnavailable('Antigravity listed no models');
        }
        _clearAccount();
        throw const AgyUnavailable('Sign in to Antigravity', signIn: true);
      }
      throw const AgyUnavailable('Antigravity listed no models');
    } finally {
      if (temporary != null) {
        try {
          await temporary.delete(recursive: true);
        } on FileSystemException {
          // The CLI has already exited.
        }
      }
    }
  }

  void _clearAccount() {
    final currentRoot = root;
    _useCatalogRoot(currentRoot);
    _authGeneration++;
    _listing = null;
    _catalog = null;
    _resetQuota();
    _AccountCatalog.clear(currentRoot);
  }

  void _clearCredentialIdentity() {
    _lastCredentialFingerprint = null;
    _lastCredentialAccount = null;
    _effectiveFingerprint = null;
  }

  static String? _readAccount(File? log) {
    if (log == null) return null;
    const limit = 256 * 1024;
    try {
      if (FileSystemEntity.typeSync(log.path, followLinks: false) !=
          FileSystemEntityType.file) {
        return null;
      }
      final input = log.openSync();
      try {
        final size = input.lengthSync();
        input.setPositionSync(size > limit ? size - limit : 0);
        final text = utf8.decode(input.readSync(limit), allowMalformed: true);
        const email =
            r'([A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(?:\.[A-Za-z0-9\-]+)+)';
        for (final prefix in [
          r'applyAuthResult:\s*email=',
          r'authenticated successfully as\s+',
        ]) {
          final account = RegExp('$prefix$email')
              .allMatches(text)
              .lastOrNull
              ?.group(1);
          if (account != null && account.length <= 254) return account;
        }
      } finally {
        input.closeSync();
      }
    } on FileSystemException {
      // Account display is optional.
    }
    return null;
  }

  static Future<(int, String, String)> _runProbe(
    String executable,
    String cwd,
    Map<String, String> environment,
    List<String> arguments,
  ) async {
    final Process child;
    try {
      child = await Process.start(
        executable,
        arguments,
        workingDirectory: cwd,
        environment: environment,
        includeParentEnvironment: Platform.isWindows,
      );
    } on ProcessException {
      throw const AgyUnavailable('Antigravity could not start');
    }
    child.stdin.done.ignore();
    child.stdin.close().ignore();
    final done = (
      child.exitCode,
      _readProbeOutput(child.stdout),
      _readProbeOutput(child.stderr),
    ).wait;
    try {
      return await done.timeout(_wait);
    } on TimeoutException {
      child.kill(ProcessSignal.sigkill);
      await done
          .timeout(const Duration(seconds: 3))
          .then<void>((_) {}, onError: (Object _) {});
      throw const AgyUnavailable('Antigravity did not finish the query');
    }
  }

  static Future<String> _readProbeOutput(Stream<List<int>> stream) async {
    const limit = 1024 * 1024;
    final bytes = <int>[];
    await for (final chunk in stream) {
      bytes.addAll(chunk.take(limit - bytes.length));
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// Runs [use] on an agy of its own, initialized, and ends it.
  Future<T> _session<T>(
    Future<T> Function(AcpConnection connection) use, {
    Map<String, String>? environment,
    List<String> extraArguments = const [],
  }) async {
    dropSpare();
    await Directory(home).create(recursive: true);
    final transport = await _launch(
      home,
      environment: environment,
      extraArguments: extraArguments,
    );
    final connection = _query(transport);
    try {
      await connection.request('initialize', agyHello).timeout(_wait);
      return await use(connection);
    } finally {
      connection.close();
    }
  }

  @override
  Future<void> signIn({Future<void>? cancel}) async {
    final baseEnv = await _runEnvironment();
    final shim = await AgySignInBrowserShim.prepare(baseEnv);
    AgyOnboardingLogWatcher? logWatcher;
    if (shim == null &&
        Platform.isWindows &&
        isAgyWebSocketOnboardingRegression(await version())) {
      logWatcher = await AgyOnboardingLogWatcher.start(
        onUrl: (url) async {
          if (_openUrlOverride case final open?) {
            await open(url);
          } else {
            await openExternal(url);
          }
        },
      );
    }
    try {
      await _session(
        (connection) async {
          // Given up: its agy ended, the browser's sign-in with it.
          unawaited(cancel?.then((_) => connection.close()));
          try {
            await connection
                .request('authenticate', {'methodId': 'oauth-personal'})
                .timeout(const Duration(minutes: 10));
            _clearAccount();
            _clearCredentialIdentity();
          } on TimeoutException {
            throw const AgyUnavailable('Signing in to Antigravity timed out');
          } on AcpError catch (error) {
            throw AgyUnavailable(
              'Signing in to Antigravity did not finish',
              detail: error.message,
            );
          }
        },
        environment: shim?.environment ?? baseEnv,
        extraArguments: logWatcher?.arguments ?? const [],
      );
    } finally {
      await logWatcher?.dispose();
      await shim?.dispose();
    }
  }

  @override
  Future<void> signOut() => _session((connection) async {
    try {
      await connection.request('logout', {}).timeout(_wait);
      _clearAccount();
      _clearCredentialIdentity();
    } on AcpError catch (error) {
      throw AgyUnavailable(
        'Signing out of Antigravity did not finish',
        detail: error.message,
      );
    }
  });

  @override
  Future<void> deleteSession(String sessionId) async {
    if (sessionId.length < 8 || sessionId.contains(RegExp(r'[/\\.]'))) return;
    final data = Directory(p.join(home, 'antigravity-cli'));
    if (!data.existsSync()) return;
    // Wherever agy keeps it, by its id: `conversations/<id>.db` and its
    // journal, `brain/<id>`, `annotations/<id>.pbtxt`.
    final doomed = <FileSystemEntity>[];
    try {
      await for (final entity in data.list(
        recursive: true,
        followLinks: false,
      )) {
        if (p.basename(entity.path).startsWith(sessionId)) {
          doomed.add(entity);
        }
      }
    } on FileSystemException {
      // Gone already or unreadable.
    }
    for (final entity in doomed) {
      try {
        if (entity.existsSync()) await entity.delete(recursive: true);
      } on FileSystemException {
        // Gone already (a folder's, with it), or held: left.
      }
    }
  }

  @override
  Future<void> stopAll() async {
    _spareEnds?.cancel();
    _spare = null;
    for (final process in [..._live]) {
      process.kill();
    }
    _live.clear();
    await registry.flush();
  }
}

/// An `agy acp` process, its stdio as an [AcpTransport].
class _AccountCatalog {
  const _AccountCatalog(this.account, this.models);

  final String? account;
  final List<AgyModel> models;

  static File _file(String root) => File(p.join(root, 'account_cache.json'));

  static _AccountCatalog? read(String root) {
    try {
      final file = _file(root);
      if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          file.lengthSync() > 1024 * 1024) {
        return null;
      }
      if (jsonDecode(file.readAsStringSync()) case {
        'account': final String? account,
        'models': final List<Object?> rows,
      }) {
        final models = <AgyModel>[];
        for (final row in rows) {
          if (row
              case {
                'id': final String id,
                'label': final String label,
                'efforts': final List<Object?> efforts,
              }
              when id.isNotEmpty && efforts.every((level) => level is String)) {
            models.add(
              AgyModel(
                id,
                label,
                efforts: List.unmodifiable(efforts.cast<String>()),
              ),
            );
          } else {
            return null;
          }
        }
        if (models.isNotEmpty) {
          return _AccountCatalog(account, List.unmodifiable(models));
        }
      }
    } on FileSystemException {
      // No usable cache.
    } on FormatException {
      // Refresh from the CLI.
    }
    return null;
  }

  void save(String root) {
    final target = _file(root);
    Directory? temporary;
    try {
      temporary = Directory(root).createTempSync('.catalog-');
      final file = File(p.join(temporary.path, 'catalog.json'));
      file.writeAsStringSync(
        jsonEncode({
          'account': account,
          'models': [
            for (final model in models)
              {'id': model.id, 'label': model.label, 'efforts': model.efforts},
          ],
        }),
      );
      file.renameSync(target.path);
    } on FileSystemException {
      // The in-memory result remains usable.
    } finally {
      try {
        temporary?.deleteSync(recursive: true);
      } on FileSystemException {
        // Best-effort cleanup of the temporary directory.
      }
    }
  }

  static void clear(String root) {
    try {
      _file(root).deleteSync();
    } on FileSystemException {
      // Already absent or inaccessible.
    }
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
