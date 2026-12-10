import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';

import '../protocol.dart' show RemotePlatform;
import '../rpc/rpc_peer.dart' show RpcCancelled;
import 'agy_runtime.dart' show AgyUnavailable;

/// Server-side adaptation of BaoCode #016's Google release feed and SHA-512
/// verification. Release origin, target and digest are never taken from RPC.
class AgyRelease {
  AgyRelease()
    : this._(Uri.parse(_feed), Uri.parse(_downloads), Platform.isWindows);

  @visibleForTesting
  AgyRelease.forTesting(Uri feed, Uri downloads)
    : this._(feed, downloads, false);

  AgyRelease._(this._manifestBase, this._artifactBase, this._useWindowsTls);

  static const _feed =
      'https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/';
  static const _downloads =
      'https://storage.googleapis.com/antigravity-public/antigravity-cli/';
  static const maxArtifactBytes = 512 << 20;
  static const _idle = Duration(seconds: 30);
  static final _version = RegExp(r'^\d{1,9}\.\d{1,9}\.\d{1,9}$');
  static final _sha = RegExp(r'^[a-fA-F0-9]{128}$');
  static final _segment = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');

  final Uri _manifestBase;
  final Uri _artifactBase;
  final bool _useWindowsTls;

  static String? targetOf(RemotePlatform platform) => switch (platform) {
    RemotePlatform(os: 'linux', libc: 'musl') => null,
    RemotePlatform(os: 'linux', arch: 'x64') => 'linux_amd64',
    RemotePlatform(os: 'linux', arch: 'arm64') => 'linux_arm64',
    RemotePlatform(os: 'darwin', arch: 'x64') => 'darwin_amd64',
    RemotePlatform(os: 'darwin', arch: 'arm64') => 'darwin_arm64',
    RemotePlatform(os: 'win', arch: 'x64') => 'windows_amd64',
    RemotePlatform(os: 'win', arch: 'arm64') => 'windows_arm64',
    _ => null,
  };

  /// Fetches the current manifest and writes the verified artifact to an
  /// exclusively owned staging file. Both requests reject redirects.
  Future<String> download(String target, File part, Future<void> cancel) async {
    final client = _useWindowsTls
        ? null
        : (HttpClient()
            ..connectionTimeout = _idle
            ..autoUncompress = false);
    Process? curl;
    var cancelled = false;
    var timedOut = false;
    void abort() {
      client?.close(force: true);
      curl?.kill();
    }

    Stream<List<int>> fetch(Uri uri) async* {
      if (client != null) {
        yield* await _get(client, uri);
        return;
      }
      final windows = Platform.environment['SystemRoot'] ?? r'C:\Windows';
      // Use the Windows system TLS verifier in headless SSH sessions. Disable
      // curl's config file and accept only HTTPS without following redirects.
      final process = await Process.start('$windows\\System32\\curl.exe', [
        '--disable',
        '--silent',
        '--globoff',
        '--proto',
        '=https',
        '--connect-timeout',
        '${_idle.inSeconds}',
        '--write-out',
        '%{stderr}%{http_code}',
        '--',
        uri.toString(),
      ]);
      curl = process;
      try {
        if (cancelled || timedOut) return;
        final status = utf8.decodeStream(process.stderr);
        status.ignore();
        yield* process.stdout;
        final code = await process.exitCode;
        final response = await status;
        if (code == 28) throw TimeoutException('Antigravity download');
        if (code != 0) throw HttpException('Windows HTTPS failed ($code)');
        if (response != '200') {
          throw AgyUnavailable(
            'Antigravity release service returned HTTP $response',
          );
        }
      } finally {
        process.kill();
        curl = null;
      }
    }

    final deadline = Timer(const Duration(minutes: 10), () {
      timedOut = true;
      abort();
    });
    unawaited(
      cancel.then((_) {
        cancelled = true;
        abort();
      }),
    );
    try {
      // Give an already completed cancel future a turn before any request.
      await Future<void>.value();
      if (cancelled) throw const RpcCancelled();
      final response = fetch(_manifestBase.resolve('$target.json'));
      final manifest = <int>[];
      await for (final chunk in response.timeout(_idle)) {
        if (manifest.length + chunk.length > 16 << 10) throw _invalidManifest;
        manifest.addAll(chunk);
      }
      final decoded = jsonDecode(utf8.decode(manifest));
      if (decoded
          case {
            'version': final String version,
            'url': final String url,
            'sha512': final String checksum,
          }
          when _version.hasMatch(version) && _sha.hasMatch(checksum)) {
        final artifact = _artifactUri(url, target);
        if (artifact == null) throw _invalidManifest;
        // This file belongs to the calling install's fresh staging directory.
        final bytes = fetch(artifact);
        final digests = _DigestSink();
        final hash = sha512.startChunkedConversion(digests);
        final file = await part.open(mode: FileMode.write);
        try {
          var length = 0;
          await for (final chunk in bytes.timeout(_idle)) {
            length += chunk.length;
            if (length > maxArtifactBytes) {
              throw const AgyUnavailable('Antigravity download is too large');
            }
            hash.add(chunk);
            await file.writeFrom(chunk);
          }
          hash.close();
          if (length == 0 || '${digests.value}' != checksum.toLowerCase()) {
            throw const AgyUnavailable(
              'Antigravity download failed SHA-512 verification',
            );
          }
        } finally {
          await file.close();
        }
        if (cancelled) throw const RpcCancelled();
        if (timedOut) throw TimeoutException('Antigravity download');
        return version;
      }
      throw _invalidManifest;
    } on Object catch (error) {
      if (cancelled) throw const RpcCancelled();
      if (timedOut || error is TimeoutException) {
        throw const AgyUnavailable('Antigravity download timed out');
      }
      if (error is FormatException) throw _invalidManifest;
      if (error is SocketException ||
          error is HttpException ||
          error is TlsException ||
          error is ProcessException) {
        throw const AgyUnavailable(
          'Could not reach the Antigravity release service',
        );
      }
      rethrow;
    } finally {
      deadline.cancel();
      abort();
    }
  }

  Uri? _artifactUri(String url, String target) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.originOrNull != _artifactBase.origin ||
        uri.authority != _artifactBase.authority ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !uri.path.startsWith(_artifactBase.path) ||
        uri.pathSegments.any((segment) => !_segment.hasMatch(segment)) ||
        !uri.path.endsWith(
          target.startsWith('windows_') ? '.exe' : '.tar.gz',
        )) {
      return null;
    }
    return uri;
  }

  static Future<HttpClientResponse> _get(HttpClient client, Uri uri) async {
    final request = await client.getUrl(uri).timeout(_idle);
    request.followRedirects = false;
    final response = await request.close().timeout(_idle);
    if (response.statusCode != HttpStatus.ok) {
      throw AgyUnavailable(
        'Antigravity release service returned HTTP ${response.statusCode}',
      );
    }
    if (response.contentLength > maxArtifactBytes) {
      throw const AgyUnavailable('Antigravity download is too large');
    }
    return response;
  }

  static const _invalidManifest = AgyUnavailable(
    'Invalid Antigravity release manifest',
  );
}

extension on Uri {
  String? get originOrNull => switch (scheme) {
    'https' || 'http' when host.isNotEmpty => origin,
    _ => null,
  };
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
