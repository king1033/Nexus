import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/client.dart';
import 'package:bao_remote/files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'remote_harness.dart';

void main() {
  late RemoteHarness remote;
  late String root;
  late File file;

  group('encoded files over JSON-RPC', () {
    setUp(() async {
      remote = await RemoteHarness.start();
      root = remote.dataDir.path;
      file = File(p.join(root, 'sample.txt'));
    });
    tearDown(() => remote.close());

    test('keeps GBK, writes explicit LF, and converts to UTF-8 BOM', () async {
      const text = '-- 远程服务端脚本配置\r\nlocal id = 1\r\n';
      final gbk = TextEncodings.encode(text, 'gbk');
      await file.writeAsBytes(gbk);
      final client = remote.client;
      final opened = await client.readEncoded(root, file.path);
      expect(
        (opened.text, opened.encoding, opened.guessed),
        (text, 'gbk', true),
      );

      final lf = text.replaceAll('\r\n', '\n');
      await client.writeEncoded(root, file.path, lf, expectedText: text);
      expect(await file.readAsBytes(), [
        for (final byte in gbk)
          if (byte != 13) byte,
      ]);

      await client.writeEncoded(
        root,
        file.path,
        lf,
        expectedText: lf,
        encoding: 'utf8bom',
      );
      expect(await file.readAsBytes(), [0xef, 0xbb, 0xbf, ...utf8.encode(lf)]);
      expect((await client.readEncoded(root, file.path)).encoding, 'utf8bom');
    });

    test('returns typed errors without changing the encoded file', () async {
      const gbk = [0xD6, 0xD0, 0xCE, 0xC4]; // 中文
      await file.writeAsBytes(gbk);
      final client = remote.client;
      final opened = await client.readEncoded(root, file.path, encoding: 'GBK');
      expect(
        (opened.text, opened.encoding, opened.guessed),
        ('中文', 'gbk', false),
      );
      await expectLater(
        client.writeEncoded(
          root,
          file.path,
          '${opened.text}😀',
          expectedText: opened.text,
        ),
        throwsA(isA<FormatException>()),
      );
      expect(await file.readAsBytes(), gbk);
      const external = [0xD6, 0xD0, 0xCE, 0xC5];
      await file.writeAsBytes(external);
      await expectLater(
        client.writeEncoded(
          root,
          file.path,
          opened.text,
          expectedText: opened.text,
        ),
        throwsA(isA<IdeFileConflictException>()),
      );
      expect(await file.readAsBytes(), external);
    });

    test(
      'legacy readers still reject GBK and legacy saves retain CRLF',
      () async {
        await file.writeAsString('one\r\ntwo\r\n');
        final client = remote.client;
        expect(await client.read(root, file.path), 'one\r\ntwo\r\n');
        await client.write(
          root,
          file.path,
          'three\n',
          expectedText: 'one\ntwo\n',
        );
        expect(await file.readAsString(), 'three\r\n');
        await file.writeAsBytes([0xD6, 0xD0]);
        await expectLater(
          client.read(root, file.path),
          throwsA(isA<IdeBinaryFileException>()),
        );
      },
    );
  });

  test('an old peer can still use legacy methods, without silently downgrading new ones', () async {
    final requests = StreamController<String>();
    final replies = StreamController<String>();
    final server = RpcPeer(requests.stream, replies.add);
    final client = RemoteClient(RpcPeer(replies.stream, requests.add));
    addTearDown(() async {
      server.close();
      client.peer.close();
      await requests.close();
      await replies.close();
    });
    var oldWrites = 0;
    server.handlers[RemoteProtocol.fsRead] = (_, _) => 'plain UTF-8';
    server.handlers[RemoteProtocol.fsWrite] = (_, _) {
      oldWrites++;
      return null;
    };
    final needsUpdate = throwsA(
      isA<RemoteException>().having(
        (error) => error.message,
        'message',
        contains('Update the remote server'),
      ),
    );
    expect(await client.read('/project', '/project/a.txt'), 'plain UTF-8');
    await expectLater(
      client.readEncoded('/project', '/project/a.txt'),
      needsUpdate,
    );
    await expectLater(
      client.writeEncoded('/project', '/project/a.txt', '中文', encoding: 'gbk'),
      needsUpdate,
    );
    expect(oldWrites, 0);
    await client.write('/project', '/project/a.txt', 'updated');
    expect(oldWrites, 1);
  });
}
