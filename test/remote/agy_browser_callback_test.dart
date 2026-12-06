import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/acp.dart' show AgyAuthorization;
import 'package:baocode/remote/agy_browser_callback.dart';
import 'package:flutter_test/flutter_test.dart';

import 'remote_harness.dart' show LoopbackHttpOverrides;

Uri authorization(String redirect) => Uri.https(
  'accounts.google.com',
  '/o/oauth2/v2/auth',
  {'client_id': 'fixture', 'state': 'fixture-state', 'redirect_uri': redirect},
);

Future<int> availablePort(InternetAddress address) async {
  final reserved = await ServerSocket.bind(address, 0);
  final port = reserved.port;
  await reserved.close();
  return port;
}

void main() {
  test('authorization parser checks provider, redirect and unique state', () {
    final url = authorization('https://antigravity.google/oauth-callback');
    final line = '\x1b[33mContinue in the browser: ($url).\x1b[0m';
    expect(AgyAuthorization.fromLine(line)?.manual, isTrue);
    expect(AgyAuthorization.parse('$url&state=again'), isNull);
    expect(AgyAuthorization.parse('$url#fragment'), isNull);
    expect(
      AgyAuthorization.parse(url.replace(host: 'example.test').toString()),
      isNull,
    );
    for (final redirect in [
      'http://192.0.2.1:4321/callback',
      'http://127.0.0.1:80/callback',
      'http://127.0.0.1:4321/callback?existing=query',
      'http://secret@localhost:4321/callback',
      'https://antigravity.google/unrelated',
    ]) {
      expect(
        AgyAuthorization.parse(authorization(redirect).toString()),
        isNull,
      );
    }
  });

  for (final host in ['127.0.0.1', '::1', 'localhost']) {
    test('browser callback validates the path and state for $host', () async {
      final address = host == '::1'
          ? InternetAddress.loopbackIPv6
          : InternetAddress.loopbackIPv4;
      final port = await availablePort(address);
      final redirect = Uri(
        scheme: 'http',
        host: host,
        port: port,
        path: '/callback',
      );
      final challenge = AgyAuthorization.parse(
        authorization('$redirect').toString(),
      )!;
      final listener = await AgyBrowserCallback.bind(challenge);
      addTearDown(listener.close);
      final browser = HttpOverrides.runWithHttpOverrides(
        () => HttpClient()..findProxy = (_) => 'DIRECT',
        LoopbackHttpOverrides(),
      );
      addTearDown(() => browser.close(force: true));
      Future<(int, String)> get(Uri uri) async {
        // For localhost, mimic a browser that prefers IPv6 over IPv4.
        final target = host == 'localhost' ? uri.replace(host: '::1') : uri;
        final request = await browser.getUrl(target);
        request.headers.set(HttpHeaders.hostHeader, redirect.authority);
        final response = await request.close();
        expect(
          response.headers.value(HttpHeaders.cacheControlHeader),
          'no-store',
        );
        return (
          response.statusCode,
          await response.transform(utf8.decoder).join(),
        );
      }

      final valid = redirect.replace(
        queryParameters: {'code': 'fixture-code', 'state': 'fixture-state'},
      );
      expect(
        (await get(valid.replace(path: '/different'))).$1,
        HttpStatus.notFound,
      );
      expect(
        (await get(Uri.parse('$valid&state=repeat'))).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await get(Uri.parse('$valid&code=other'))).$1,
        HttpStatus.badRequest,
      );
      expect(
        (await get(
          valid.replace(
            queryParameters: {'code': 'fixture-code', 'state': 'wrong'},
          ),
        )).$1,
        HttpStatus.badRequest,
      );
      final (status, body) = await get(valid);
      expect(status, HttpStatus.ok);
      expect(body, isNot(contains('fixture-code')));
      expect(await listener.code, 'fixture-code');
      expect((await get(valid)).$1, HttpStatus.notFound);
    });
  }

  test(
    'an occupied callback port prevents binding and close cancels a listener',
    () async {
      final address = InternetAddress.loopbackIPv4;
      final busy = await ServerSocket.bind(address, 0);
      addTearDown(busy.close);
      final challenge = AgyAuthorization.parse(
        authorization('http://127.0.0.1:${busy.port}/callback').toString(),
      )!;
      await expectLater(
        AgyBrowserCallback.bind(challenge),
        throwsA(isA<SocketException>()),
      );
      await busy.close();
      final listener = await AgyBrowserCallback.bind(challenge);
      await listener.close();
      expect(await listener.code, isNull);
      final reused = await ServerSocket.bind(address, challenge.redirect.port);
      await reused.close();
    },
  );
}
