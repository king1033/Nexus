import 'dart:async';
import 'dart:io';

import 'package:bao_remote/acp.dart' show AgyAuthorization;

/// Receives one browser response for an SSH CLI's loopback challenge.
/// Does not forward HTTP requests or accept connections on external interfaces.
class AgyBrowserCallback {
  AgyBrowserCallback._();

  final _servers = <HttpServer>[];
  final _result = Completer<String?>();
  Future<String?> get code => _result.future;
  var _received = false;

  static Future<AgyBrowserCallback> bind(AgyAuthorization challenge) async {
    if (challenge.manual) throw ArgumentError('Expected a loopback challenge');
    final callback = AgyBrowserCallback._();
    final redirect = challenge.redirect;
    try {
      for (final address in [
        if (redirect.host != '::1') InternetAddress.loopbackIPv4,
        if (redirect.host != '127.0.0.1') InternetAddress.loopbackIPv6,
      ]) {
        final server = await HttpServer.bind(
          address,
          redirect.port,
          v6Only: true,
        );
        callback._servers.add(server);
        server.listen(
          (request) => unawaited(callback._receive(request, challenge)),
          onError: (Object _) => unawaited(callback.close()),
        );
      }
      return callback;
    } catch (_) {
      await callback.close();
      rethrow;
    }
  }

  Future<void> _receive(HttpRequest request, AgyAuthorization challenge) async {
    final response = request.response;
    try {
      response.headers
        ..contentType = ContentType.text
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set('Referrer-Policy', 'no-referrer');
      if (_received ||
          request.method != 'GET' ||
          request.headers.value(HttpHeaders.hostHeader) !=
              challenge.redirect.authority ||
          request.uri.path != challenge.redirect.path ||
          request.uri.hasAuthority ||
          request.uri.toString().length > 8192) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      final params = request.uri.queryParametersAll;
      final state = params['state'];
      final codes = params['code'];
      final errors = params['error'];
      final code =
          codes?.length == 1 && AgyAuthorization.validCode(codes!.single)
          ? codes.single
          : null;
      final denied = codes == null && errors?.length == 1;
      if (state?.length != 1 ||
          state!.single != challenge.state ||
          !(denied || code != null && errors == null)) {
        response.statusCode = HttpStatus.badRequest;
        await response.close();
        return;
      }
      _received = true;
      try {
        response.write('Authorization response received. Return to Nexus.');
        await response.close();
      } finally {
        if (!_result.isCompleted) _result.complete(code);
      }
    } on Object {
      response.close().ignore();
    }
  }

  Future<void> close() async {
    if (!_result.isCompleted) _result.complete(null);
    final servers = [..._servers];
    _servers.clear();
    await Future.wait([
      for (final server in servers) server.close(force: true),
    ]);
  }
}
