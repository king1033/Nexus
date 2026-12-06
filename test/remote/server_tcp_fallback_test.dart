import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bao_remote/server.dart' show ServerSession;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'stdio fallback preserves input arriving while the bridge dials',
    () async {
      const timeout = Duration(seconds: 5);
      final directory = await Directory.systemTemp.createTemp(
        'nexus-fallback-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(listener.close);
      const prefix = 'test-token\nfirst-';
      final bridged = Completer<void>();
      final received = Completer<String>();
      listener.listen((socket) {
        addTearDown(socket.destroy);
        final bytes = <int>[];
        socket.listen((chunk) {
          bytes.addAll(chunk);
          if (!bridged.isCompleted && bytes.length >= prefix.length) {
            bridged.complete();
          }
          if (!received.isCompleted && bytes.contains(0)) {
            received.complete(utf8.decode(bytes));
            socket.destroy();
          }
        });
      });
      final session = ServerSession(
        id: 'cafebabe',
        runDirectory: directory.path,
      );
      await File(session.portPath).writeAsString('${listener.port} test-token');

      final dialing = Completer<void>();
      final releaseDial = Completer<void>();
      final listening = Completer<void>();
      final input = StreamController<List<int>>(
        sync: true,
        onListen: listening.complete,
      );
      addTearDown(() async {
        if (!releaseDial.isCompleted) releaseDial.complete();
        await input.close().timeout(timeout);
      });
      final bridge = IOOverrides.runWithIOOverrides(
        () => session.runTcpSession(
          resume: true,
          daemon: () async => throw StateError('Expected an existing daemon'),
          serve: (_) => throw StateError('Expected a TCP bridge'),
        ),
        _BridgeIo(_Input(input.stream), dialing, releaseDial.future),
      );

      // Split the command across events, include trailing bytes in the same
      // event as the newline, and hold the dial while more bytes arrive.
      await listening.future.timeout(timeout);
      input.add(utf8.encode('fall'));
      input.add(utf8.encode('back\nfirst-'));
      await dialing.future.timeout(timeout);
      input.add(utf8.encode('second-'));
      releaseDial.complete();
      await bridged.future.timeout(timeout);
      input.add(utf8.encode('last\u0000'));

      expect(
        await received.future.timeout(timeout),
        'test-token\nfirst-second-last\u0000',
      );
      expect(await bridge.timeout(timeout), 0);
    },
  );
}

class _Input extends StreamView<List<int>> implements Stdin {
  _Input(super.stream);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _BridgeIo extends IOOverrides {
  _BridgeIo(this.stdin, this.dialing, this.releaseDial);

  @override
  final Stdin stdin;
  final Completer<void> dialing;
  final Future<void> releaseDial;
  var _connections = 0;

  @override
  Future<Socket> socketConnect(
    dynamic host,
    int port, {
    dynamic sourceAddress,
    int sourcePort = 0,
    Duration? timeout,
  }) async {
    if (++_connections == 2) {
      dialing.complete();
      await releaseDial;
    }
    return super.socketConnect(
      host,
      port,
      sourceAddress: sourceAddress,
      sourcePort: sourcePort,
      timeout: timeout,
    );
  }
}
