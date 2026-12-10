import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/acp.dart' show AgyUnavailable;
import 'package:bao_remote/client.dart';
import 'package:bao_remote/local.dart' show ClaudeEnvironment;
import 'package:bao_remote/server.dart' show RemoteServer, ServerAgyRuntime;
import 'package:bao_remote/src/acp/agy_release.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'remote_harness.dart';

void main() {
  test('installation targets only supported native Google builds', () {
    expect(
      AgyRelease.targetOf(const RemotePlatform('linux', 'x64')),
      'linux_amd64',
    );
    expect(
      AgyRelease.targetOf(const RemotePlatform('darwin', 'arm64')),
      'darwin_arm64',
    );
    expect(
      AgyRelease.targetOf(const RemotePlatform('win', 'arm64')),
      'windows_arm64',
    );
    expect(AgyRelease.targetOf(const RemotePlatform('linux', 'arm')), isNull);
    expect(
      AgyRelease.targetOf(const RemotePlatform('linux', 'arm64', libc: 'musl')),
      isNull,
    );
  });

  group('managed Antigravity install over RPC', () {
    const version = '1.2.3';
    final name = Platform.isWindows ? 'antigravity.exe' : 'antigravity';
    final asset = Platform.isWindows ? 'release.exe' : 'release.tar.gz';
    final body = utf8.encode('offline fixture, never executed');
    late Directory root;
    late Directory bin;
    late File marker;
    late List<int> bytes;
    late HttpServer feed;
    late Uri origin;
    late MemoryLink link;
    late ServerAgyRuntime runtime;
    late List<String> requests;
    late String digest;
    late Uri assetUrl;
    late bool redirect;
    late bool stall;
    late Completer<void> sent;
    late Completer<void> finish;

    setUp(() async {
      root = Directory.systemTemp.createTempSync('nexus-agy-install-');
      bin = Directory(p.join(root.path, 'antigravity', 'bin'));
      marker = File(p.join(bin.path, 'current'));
      ClaudeEnvironment.use({
        'HOME': root.path,
        'USERPROFILE': root.path,
        'PATH': p.join(root.path, 'manual'),
      });
      if (Platform.isWindows) {
        bytes = body;
      } else {
        final fixture = Directory(p.join(root.path, 'fixture'))..createSync();
        File(p.join(fixture.path, name)).writeAsBytesSync(body);
        final archive = File(p.join(root.path, asset));
        final tar = await Process.run('tar', [
          '-czf',
          archive.path,
          '-C',
          fixture.path,
          name,
        ]);
        expect(tar.exitCode, 0, reason: '${tar.stderr}');
        bytes = await archive.readAsBytes();
      }
      requests = [];
      digest = sha512.convert(bytes).toString();
      redirect = false;
      stall = false;
      sent = Completer<void>();
      finish = Completer<void>();
      feed = await HttpOverrides.runZoned(
        () => HttpServer.bind(InternetAddress.loopbackIPv4, 0),
        createHttpClient: LoopbackHttpOverrides().createHttpClient,
      );
      origin = Uri.parse('http://127.0.0.1:${feed.port}');
      assetUrl = origin.resolve('/downloads/$asset');
      feed.listen((request) async {
        requests.add(request.uri.path);
        final response = request.response;
        try {
          if (request.uri.path.startsWith('/manifests/')) {
            response.write(
              jsonEncode({
                'version': version,
                'url': assetUrl.toString(),
                'sha512': digest,
              }),
            );
          } else if (redirect && request.uri.path == '/downloads/$asset') {
            response.statusCode = HttpStatus.found;
            response.headers.set(HttpHeaders.locationHeader, '/unexpected');
          } else if (stall) {
            response.contentLength = bytes.length;
            response.add(bytes.take(8).toList());
            await response.flush();
            sent.complete();
            await finish.future;
          } else {
            response.add(bytes);
          }
          await response.close();
        } on Object {
          // A cancelled request closes its side of the loopback connection.
        }
      });
      runtime = ServerAgyRuntime(
        dataRoot: root.path,
        release: AgyRelease.forTesting(
          origin.resolve('/manifests/'),
          origin.resolve('/downloads/'),
        ),
      );
      link = await HttpOverrides.runZoned(
        () => MemoryLink.open(root.path, agyRuntime: runtime),
        createHttpClient: LoopbackHttpOverrides().createHttpClient,
      );
    });

    tearDown(() async {
      finish.complete();
      await link.server.shutdown();
      await link.drop();
      await feed.close(force: true);
      ClaudeEnvironment.use(null);
      await root.delete(recursive: true);
    });

    Iterable<FileSystemEntity> staging() => bin.existsSync()
        ? bin.listSync().where(
            (entry) => p.basename(entry.path).startsWith('.install-'),
          )
        : const [];

    test(
      'only explicit install fetches a release and activates it once',
      () async {
        expect(link.client.hello!.agyInstall, isTrue);
        expect(await link.client.locateAgy(), isNull);
        await expectLater(
          link.client.listAgyModels(),
          throwsA(isA<AgyUnavailable>()),
        );
        await expectLater(
          link.client.peer.request(RemoteProtocol.agyInstall, {
            'url': '$assetUrl',
          }),
          throwsA(
            isA<RemoteException>().having(
              (error) => error.code,
              'code',
              RpcError.invalidParams,
            ),
          ),
        );
        expect(requests, isEmpty);
        expect(await link.client.installAgy(), version);
        expect(await marker.readAsString(), '$version\n');
        final installed = File(p.join(bin.path, version, name));
        expect(await link.client.locateAgy(), installed.path);
        expect(await installed.readAsBytes(), body);
        expect(await link.client.installAgy(), version);
        expect(requests, hasLength(2));
        expect(staging(), isEmpty);
      },
    );

    test('a manual CLI is reused without network traffic', () async {
      final existing = File(p.join(root.path, 'manual', name));
      existing.parent.createSync();
      existing.writeAsBytesSync(body);
      if (!Platform.isWindows) {
        expect(
          (await Process.run('chmod', ['755', existing.path])).exitCode,
          0,
        );
      }
      expect(await link.client.installAgy(), 'system');
      expect(await link.client.locateAgy(), existing.path);
      expect(requests, isEmpty);
      expect(bin.existsSync(), isFalse);
    });

    test(
      'checksum failure and redirect cannot publish or delete user files',
      () async {
        final existing = File(p.join(bin.path, version, 'keep'));
        existing.parent.createSync(recursive: true);
        existing.writeAsStringSync('untouched');
        final oldMarker = marker..writeAsStringSync('0.0.1');
        final fails = throwsA(isA<AgyUnavailable>());
        digest = '0' * 128;
        await expectLater(link.client.installAgy(), fails);
        digest = sha512.convert(bytes).toString();
        redirect = true;
        await expectLater(link.client.installAgy(), fails);
        expect(requests, isNot(contains('/unexpected')));
        redirect = false;
        assetUrl = origin.resolve('/other/$asset');
        await expectLater(link.client.installAgy(), fails);
        expect(requests, isNot(contains('/other/$asset')));
        assetUrl = origin.resolve('/downloads/$asset');
        await expectLater(link.client.installAgy(), fails);
        expect(await oldMarker.readAsString(), '0.0.1');
        expect(await existing.readAsString(), 'untouched');
        expect(staging(), isEmpty);
      },
    );

    test(
      'cancellation during download cleans staging and permits retry',
      () async {
        stall = true;
        final cancel = Completer<void>();
        final task = expectLater(
          link.client.installAgy(cancel: cancel.future),
          throwsA(isA<RpcCancelled>()),
        );
        await sent.future;
        await expectLater(
          link.client.installAgy(),
          throwsA(isA<AgyUnavailable>()),
        );
        cancel.complete();
        await task;
        await until(() => staging().isEmpty);
        expect(marker.existsSync(), isFalse);
        stall = false;
        expect(await link.client.installAgy(), version);
      },
    );
  }, skip: AgyRelease.targetOf(RemoteServer.currentPlatform()) == null);
}
