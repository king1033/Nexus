import 'dart:convert';
import 'dart:io';

import 'package:baocode/kernel/antigravity/agy_local_credentials_io.dart';
import 'package:baocode/kernel/antigravity/agy_runtime.dart';
import 'package:baocode/kernel/antigravity/agy_runtime_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

String _tokenJson({
  required String email,
  required String refresh,
  String access = 'access-1',
}) => jsonEncode({
  'token': {
    'access_token': access,
    'token_type': 'Bearer',
    'refresh_token': refresh,
    'expiry': '2026-12-02T11:00:00Z',
    'expires_in': 3600,
  },
  'auth_method': 'oauth',
  'id_token_email': email,
});

void main() {
  group('agy_local_credentials_io helpers', () {
    test('parseAgyCredentialJson ignores access_token refreshes and detects switches', () {
      final a1 = parseAgyCredentialJson(
        utf8.encode(
          _tokenJson(
            email: 'alice@gmail.com',
            refresh: 'ref-a',
            access: 'tok-1',
          ),
        ),
      );
      final a2 = parseAgyCredentialJson(
        utf8.encode(
          _tokenJson(
            email: 'alice@gmail.com',
            refresh: 'ref-a',
            access: 'tok-2',
          ),
        ),
      );
      final b = parseAgyCredentialJson(
        utf8.encode(_tokenJson(email: 'bob@gmail.com', refresh: 'ref-b')),
      );

      expect(a1.email, 'alice@gmail.com');
      expect(a1.fingerprint, a2.fingerprint);
      expect(b.email, 'bob@gmail.com');
      expect(b.fingerprint, isNot(a1.fingerprint));

      final raw = parseAgyCredentialJson(utf8.encode('opaque-token'));
      expect(raw.email, isNull);
      expect(raw.fingerprint, isNotEmpty);

      // Cockpit Tools writes a JWT `id_token` without `id_token_email`.
      final header = base64Url.encode(utf8.encode('{"alg":"RS256"}'));
      final payload = base64Url.encode(
        utf8.encode('{"sub":"123","email":"cockpit@gmail.com"}'),
      );
      final jwtBlob = jsonEncode({
        'token': {
          'access_token': 'acc-1',
          'token_type': 'Bearer',
          'refresh_token': 'ref-cockpit',
          'expiry': '2026-12-03T11:00:00Z',
        },
        'auth_method': 'oauth',
        'id_token': '$header.$payload.sig',
      });
      final cockpit = parseAgyCredentialJson(utf8.encode(jwtBlob));
      expect(cockpit.email, 'cockpit@gmail.com');
      expect(cockpit.fingerprint, isNotEmpty);
    });

    test(
      'maskEmail and extractJwtEmail handle addresses and malformed tokens',
      () {
        expect(maskEmail('alice.smith@gmail.com'), 'al***th@gmail.com');
        expect(maskEmail('bob@gmail.com'), 'b***@gmail.com');
        expect(maskEmail('abcd@gmail.com'), 'a***d@gmail.com');
        expect(maskEmail('not-an-email'), 'not-an-email');

        final payload = base64Url
            .encode(utf8.encode('{"email":" Person@Example.com "}'))
            .replaceAll('=', '');
        expect(extractJwtEmail('h.$payload.s'), 'Person@Example.com');
        expect(extractJwtEmail('h.!!!.s'), isNull);
        expect(extractJwtEmail('opaque'), isNull);
        expect(extractJwtEmail(42), isNull);
      },
    );

    test('parseMacOsKeychainMdat extracts modification timestamp', () {
      const sample = '''
keychain: "/Users/me/Library/Keychains/login.keychain-db"
class: "genp"
attributes:
    "acct"<blob>="antigravity"
    "mdat"<timedate>=0x32303236313230323032313530305A00  "20261202021500Z\\000"
    "svce"<blob>="gemini"
''';
      expect(parseMacOsKeychainMdat(sample), '20261202021500Z');
      expect(parseMacOsKeychainMdat('no mdat here'), isNull);
    });

    test('readFileAgyCredential returns newest non-empty token between geminiDir and ~/.gemini', () {
      final tmp = Directory.systemTemp.createTempSync('agy-local-cred-');
      addTearDown(() => tmp.deleteSync(recursive: true));

      final userHome = Directory(p.join(tmp.path, 'home'))..createSync();
      final geminiDir = Directory(p.join(tmp.path, 'isolated'))..createSync();
      final env = {'HOME': userHome.path, 'USERPROFILE': userHome.path};

      expect(
        readFileAgyCredential(environment: env, geminiDir: geminiDir.path),
        isNull,
      );

      final userToken =
          File(
              p.join(
                userHome.path,
                '.gemini',
                'antigravity-cli',
                'antigravity-oauth-token',
              ),
            )
            ..parent.createSync(recursive: true)
            ..writeAsStringSync(
              _tokenJson(email: 'alice@gmail.com', refresh: 'ref-a'),
            );
      final t1 = DateTime.now().toUtc().subtract(const Duration(minutes: 5));
      userToken.setLastModifiedSync(t1);

      final first = readFileAgyCredential(
        environment: env,
        geminiDir: geminiDir.path,
      );
      expect(first?.email, 'alice@gmail.com');

      final isoToken =
          File(
              p.join(
                geminiDir.path,
                'antigravity-cli',
                'antigravity-oauth-token',
              ),
            )
            ..parent.createSync(recursive: true)
            ..writeAsStringSync(
              _tokenJson(email: 'bob@gmail.com', refresh: 'ref-b'),
            );
      isoToken.setLastModifiedSync(
        DateTime.now().toUtc().add(const Duration(seconds: 10)),
      );

      final second = readFileAgyCredential(
        environment: env,
        geminiDir: geminiDir.path,
      );
      expect(second?.email, 'bob@gmail.com');
    });

    test('readWindowsAgyCredential returns null for missing target', () {
      expect(
        readWindowsAgyCredential(target: 'nexus:nonexistent-test-target'),
        isNull,
      );
    });
  });

  group('LocalAgyRuntime.syncCredentials', () {
    test('detects local account switch and ignores same fingerprint', () async {
      final tmp = Directory.systemTemp.createTempSync('agy-local-sync-');
      addTearDown(() => tmp.deleteSync(recursive: true));

      LocalAgyCredential? current = (
        fingerprint: 'fp-alice',
        email: 'alice@gmail.com',
      );
      final runtime = LocalAgyRuntime(
        root: tmp.path,
        environment: () async => const {},
        probeCredential: ({required environment, required geminiDir}) async =>
            current,
      );

      // Baseline observation: records fingerprint without reporting a switch.
      final first = await runtime.syncCredentials();
      expect(first.changed, isFalse);
      expect(first.switched, isFalse);
      expect(first.account, 'alice@gmail.com');
      expect(first.fingerprint, 'fp-alice');

      // Same credential: no-op.
      final second = await runtime.syncCredentials();
      expect(second.changed, isFalse);
      expect(second.fingerprint, 'fp-alice');

      // Switched to bob: reports changed + switched with new account & fp.
      current = (fingerprint: 'fp-bob', email: 'bob@gmail.com');
      final third = await runtime.syncCredentials();
      expect(third.changed, isTrue);
      expect(third.switched, isTrue);
      expect(third.account, 'bob@gmail.com');
      expect(third.fingerprint, 'fp-bob');
      expect(runtime.signedInAccount, 'bob@gmail.com');

      // Subsequent poll on bob: steady state.
      final fourth = await runtime.syncCredentials();
      expect(fourth.changed, isFalse);
      expect(fourth.fingerprint, 'fp-bob');
    });

    test(
      'invalidates stale disk cache when account switched while app was closed',
      () async {
        final tmp = Directory.systemTemp.createTempSync('agy-local-stale-');
        addTearDown(() => tmp.deleteSync(recursive: true));

        final cache = File(p.join(tmp.path, 'account_cache.json'));
        await cache.writeAsString(
          jsonEncode({
            'account': 'old@gmail.com',
            'models': [
              {'id': 'gemini-4-neon', 'label': 'Gemini 4 Neon', 'efforts': []},
            ],
          }),
        );
        final runtime = LocalAgyRuntime(
          root: tmp.path,
          environment: () async => const {},
          probeCredential: ({required environment, required geminiDir}) async =>
              (fingerprint: 'fp-new', email: 'new@gmail.com'),
        );

        expect(runtime.signedInAccount, 'old@gmail.com');
        final result = await runtime.syncCredentials();
        expect(result.changed, isTrue);
        expect(result.switched, isFalse);
        expect(result.account, 'new@gmail.com');
        expect(runtime.signedInAccount, 'new@gmail.com');
        expect(cache.existsSync(), isFalse);
      },
    );

    test('metadata-only probe ignores same-account refresh and detects a switch through models', () async {
      final binary = await _fakeAgent();
      final tmp = Directory.systemTemp.createTempSync('agy-local-mdat-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      await _installFake(tmp, binary);
      final trace = File(p.join(tmp.path, 'trace.jsonl'));

      var mdat = 'keychain-mdat:20261202010000Z';
      final account = File(p.join(tmp.path, 'home', 'account'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('alice@gmail.com');
      await File(p.join(tmp.path, 'home', 'catalog')).writeAsString('model');
      final runtime = LocalAgyRuntime(
        root: tmp.path,
        environment: () async => {
          ...Platform.environment,
          'HOME': tmp.path,
          'NEXUS_TEST_ACP_TRACE': trace.path,
        },
        probeCredential: ({required environment, required geminiDir}) async =>
            (fingerprint: mdat, email: null),
      );
      addTearDown(runtime.stopAll);

      // Populate the initial cached account.
      expect((await runtime.models(refresh: true)).single.id, 'model-fast');
      expect(runtime.signedInAccount, 'alice@gmail.com');
      final baseline = await runtime.syncCredentials();
      expect(baseline.changed, isFalse);
      expect(baseline.account, 'alice@gmail.com');

      // mdat updated, but still alice (access token refresh): no switch.
      mdat = 'keychain-mdat:20261202020000Z';
      final refreshed = await runtime.syncCredentials();
      expect(refreshed.changed, isFalse);
      expect(refreshed.switched, isFalse);
      expect(refreshed.account, 'alice@gmail.com');
      expect(_modelProbeCount(trace), 2);

      // mdat updated AND account changed to bob: reports switch.
      mdat = 'keychain-mdat:20261202030000Z';
      account.writeAsStringSync('bob@gmail.com');
      final switched = await runtime.syncCredentials();
      expect(switched.changed, isTrue);
      expect(switched.switched, isTrue);
      expect(switched.account, 'bob@gmail.com');
      expect(switched.fingerprint, 'account:bob@gmail.com');
      expect(runtime.signedInAccount, 'bob@gmail.com');
      expect(_modelProbeCount(trace), 3);
    });

    test('coalesces concurrent syncCredentials calls on a switch', () async {
      final binary = await _fakeAgent();
      final tmp = Directory.systemTemp.createTempSync('agy-local-coalesce-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      await _installFake(tmp, binary);
      final trace = File(p.join(tmp.path, 'trace.jsonl'));

      var mdat = 'keychain-mdat:20261202010000Z';
      await Directory(p.join(tmp.path, 'home')).create(recursive: true);
      final account = File(p.join(tmp.path, 'home', 'account'))
        ..writeAsStringSync('alice@gmail.com');
      await File(p.join(tmp.path, 'home', 'catalog')).writeAsString('model');
      final runtime = LocalAgyRuntime(
        root: tmp.path,
        environment: () async => {
          ...Platform.environment,
          'HOME': tmp.path,
          'NEXUS_TEST_ACP_TRACE': trace.path,
        },
        probeCredential: ({required environment, required geminiDir}) async =>
            (fingerprint: mdat, email: null),
      );
      addTearDown(runtime.stopAll);

      await runtime.models(refresh: true);
      expect(_modelProbeCount(trace), 1);

      mdat = 'keychain-mdat:20261202020000Z';
      account.writeAsStringSync('bob@gmail.com');
      final results = await Future.wait([
        runtime.syncCredentials(),
        runtime.syncCredentials(),
      ]);
      expect(_modelProbeCount(trace), 2);
      expect(results[0].switched, isTrue);
      expect(results[1].switched, isTrue);
      expect(results[0].fingerprint, 'account:bob@gmail.com');
      expect(results[1].fingerprint, 'account:bob@gmail.com');

      // Calling models() on a metadata-only switch fetches only once more.
      mdat = 'keychain-mdat:20261202030000Z';
      account.writeAsStringSync('carol@gmail.com');
      final models = await runtime.models();
      expect(_modelProbeCount(trace), 3);
      expect(models.single.id, 'model-fast');
      expect(runtime.signedInAccount, 'carol@gmail.com');
    });
  });
}

int _modelProbeCount(File trace) {
  if (!trace.existsSync()) return 0;
  return trace
      .readAsLinesSync()
      .where((line) => line.contains('"models"'))
      .length;
}

Future<String> _fakeAgent() async {
  final suffix = Platform.isWindows ? '.exe' : '';
  final workspaceTemp = await Directory(p.absolute('.tmp')).create();
  final dir = await workspaceTemp.createTemp('agy-local-bin-');
  final flutter = Platform.environment['FLUTTER_ROOT'];
  final dart = flutter == null
      ? 'dart$suffix'
      : p.join(flutter, 'bin', 'cache', 'dart-sdk', 'bin', 'dart$suffix');
  final output = p.join(dir.path, 'fake-agy$suffix');
  final built = await Process.run(dart, [
    'compile',
    'exe',
    'test/fixtures/agy/fake_agent.dart',
    '-o',
    output,
  ]);
  if (built.exitCode != 0) {
    throw StateError(
      'fake agent build failed: ${built.stdout}\n${built.stderr}',
    );
  }
  addTearDown(() => dir.delete(recursive: true));
  return output;
}

Future<void> _installFake(Directory root, String binary) async {
  final suffix = Platform.isWindows ? '.exe' : '';
  final bin = await Directory(p.join(root.path, 'bin', '1.0.0'))
      .create(recursive: true);
  await File(binary).copy(p.join(bin.path, 'antigravity$suffix'));
  await File(p.join(root.path, 'bin', 'current')).writeAsString('1.0.0');
}
