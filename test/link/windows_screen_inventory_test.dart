import 'dart:async';

import 'package:bao_link/bao_link.dart';
import 'package:baocode/link/link_host.dart';
import 'package:baocode/link/read_only_screen.dart';
import 'package:baocode/link/screen_viewing_authorization.dart';
import 'package:baocode/link/windows_screen_inventory.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_link_platform.dart';

const _channel = MethodChannel('nexus/screen-displays');
const _codec = StandardMethodCodec();

Map<String, Object?> _path(
  int source,
  String target, {
  String name = 'Panel',
}) => {
  'source':
      r'\\.\DISPLAY'
      '$source',
  'target': target,
  'name': name,
};

class _PreviewCapture implements ReadOnlyScreenCapture {
  @override
  ScreenFrameSize get size => (width: 640, height: 360);

  final closed = Completer<void>();

  @override
  Future<ReadOnlyScreenFrame> nextFrame() async =>
      ReadOnlyScreenFrame(Uint8List.fromList([0, 0, 0, 1, 0x65]), 42, 3);

  @override
  Future<void> close() async {
    if (!closed.isCompleted) closed.complete();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late WindowsScreenInventory inventory;
  late FutureOr<Object?> Function() enumerate;

  Future<Object?> activePaths() async {
    final result = await enumerate();
    return result is List ? {'state': 'console', 'paths': result} : result;
  }

  setUp(() {
    inventory = WindowsScreenInventory();
    enumerate = () => [_path(1, 'internal'), _path(2, 'external')];
    messenger.setMockMethodCallHandler(_channel, (call) async {
      expect(call.method, 'activePaths');
      return activePaths();
    });
  });

  tearDown(() {
    inventory.dispose();
    messenger.setMockMethodCallHandler(_channel, null);
  });

  Future<void> changed() => messenger.handlePlatformMessage(
    _channel.name,
    _codec.encodeMethodCall(const MethodCall('topologyChanged')),
    null,
  );

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  test(
    'mode queries bind the exact native display and expose only mode fields',
    () async {
      await inventory.start();
      final display = inventory.value.last;
      final reply = Completer<Object?>();
      messenger.setMockMethodCallHandler(_channel, (call) async {
        if (call.method == 'activePaths') return activePaths();
        expect(call.method, 'listModes');
        expect(call.arguments, {
          'source': display.source,
          'target': display.target,
        });
        return reply.future;
      });
      final modes = inventory.listModes(display);
      reply.complete([
        {
          'width': 1920,
          'height': 1080,
          'refreshHz': 60,
          'current': true,
          'target': display.target,
        },
        {'width': 0, 'height': 1080, 'refreshHz': 60, 'current': false},
        {'width': 1280, 'height': 720, 'refreshHz': '60'},
      ]);
      expect(await modes, [
        {
          'width': 1920,
          'height': 1080,
          'refreshHz': 60,
          'current': true,
          'scale': 1.0,
        },
      ]);
      await changed();
      await flush();
      expect(await inventory.listModes(display), isEmpty);
      messenger.setMockMethodCallHandler(_channel, null);
      expect(await inventory.listModes(inventory.value.last), isEmpty);
    },
  );

  test(
    'native controls are bound to the approved display and session',
    () async {
      await inventory.start();
      final display = inventory.value.last;
      final reply = Completer<bool>();
      final methods = <MethodCall>[];
      messenger.setMockMethodCallHandler(_channel, (call) async {
        methods.add(call);
        if (call.method == 'startControl') return reply.future;
        if (call.method == 'setControlResolution') return true;
        return null;
      });
      final revoked = Completer<void>();
      final starting = inventory.startControl(display, 5, revoked.future);
      await flush();
      expect(methods.single.method, 'startControl');
      expect(methods.single.arguments, {
        'displayId': 5,
        'session': 1,
        'source': display.source,
        'target': display.target,
      });
      final rejection = expectLater(starting, throwsStateError);
      revoked.complete();
      await flush();
      reply.complete(true);
      await rejection;
      expect(methods.map((call) => call.method), [
        'startControl',
        'stopControl',
      ]);
      expect(methods.last.arguments, {'session': 1});

      final live = await inventory.startControl(
        display,
        5,
        Completer<void>().future,
      );
      Future<void> yieldFor(int id, bool active) =>
          messenger.handlePlatformMessage(
            _channel.name,
            _codec.encodeMethodCall(
              MethodCall('controlYield', {'session': id, 'active': active}),
            ),
            null,
          );
      await yieldFor(1, true);
      expect(live.localInputActive.value, isFalse);
      await yieldFor(2, true);
      expect(live.localInputActive.value, isTrue);
      final input = Uint8List.fromList([0x10, 5, 4, 0, 0, 0, 1, 0]);
      await live.send(input);
      expect(await live.setResolution(1280, 720), isFalse);
      expect(methods.last.method, 'startControl');
      await yieldFor(2, false);
      expect(await live.setResolution(1280, 720), isTrue);
      expect(methods.last.method, 'setControlResolution');
      expect(methods.last.arguments, {
        'session': 2,
        'width': 1280,
        'height': 720,
      });
      await live.send(input);
      expect(methods.last.method, 'sendControlInput');
      expect(methods.last.arguments, {'session': 2, 'packet': input});
      Future<void> endFor(int id) => messenger.handlePlatformMessage(
        _channel.name,
        _codec.encodeMethodCall(MethodCall('controlEnded', id)),
        null,
      );
      var ended = false;
      unawaited(live.ended.then((_) => ended = true));
      await endFor(1);
      expect(ended, isFalse);
      await endFor(2);
      await live.ended;
      final sent = methods.length;
      await live.send(input);
      expect(await live.setResolution(1280, 720), isFalse);
      expect(methods, hasLength(sent));
      await live.close();
      await live.close();
      expect(methods.where((call) => call.method == 'stopControl').length, 2);
      expect(methods.last.arguments, {'session': 2});
    },
  );

  test(
    'same-model displays have distinct labels; ambiguous paths are omitted',
    () async {
      enumerate = () => [
        _path(1, 'internal'),
        _path(2, 'external'),
        _path(3, 'cloned'),
        _path(3, ''),
        _path(4, 'duplicate'),
        _path(5, 'DUPLICATE'),
        _path(6, ''),
        _path(7, 'unnamed', name: ''),
      ];
      await inventory.start();
      expect(inventory.value.map((path) => path.label), [
        'Panel · DISPLAY1',
        'Panel · DISPLAY2',
        'DISPLAY7',
      ]);
      expect(inventory.value.map((path) => path.target), [
        'internal',
        'external',
        'unnamed',
      ]);
      expect(inventory.value[1].source, r'\\.\DISPLAY2');
    },
  );

  test('only a successful empty console snapshot confirms headless', () async {
    expect(inventory.confirmedHeadless, isFalse);
    enumerate = () => [];
    await inventory.start();
    expect(inventory.confirmedHeadless, isTrue);

    for (final snapshot in <Object?>[
      {'state': 'rdp', 'paths': []},
      {'state': 'inactive', 'paths': []},
      {'state': 'other', 'paths': []},
      {'state': 'unrecognized', 'paths': []},
      {'state': 'console', 'paths': null},
      [_path(1, '')],
      [_path(1, 'mirrored'), _path(1, 'clone')],
    ]) {
      enumerate = () => snapshot;
      await changed();
      await flush();
      expect(inventory.value, isEmpty);
      expect(inventory.confirmedHeadless, isFalse, reason: '$snapshot');
    }
  });

  test(
    'a topology change immediately invalidates an empty console proof',
    () async {
      enumerate = () => [];
      await inventory.start();
      expect(inventory.confirmedHeadless, isTrue);

      final old = Completer<Object?>();
      enumerate = () => old.future;
      await changed();
      expect(inventory.value, isEmpty);
      expect(inventory.confirmedHeadless, isFalse);

      enumerate = () => {'state': 'rdp', 'paths': []};
      await changed();
      await flush();
      old.complete([]);
      await flush();
      expect(inventory.confirmedHeadless, isFalse);
    },
  );

  test(
    'old native replies cannot restore a display after a newer change',
    () async {
      await inventory.start();
      final first = Completer<Object?>();
      enumerate = () => first.future;
      await changed();
      expect(inventory.value, isEmpty);
      enumerate = () => [_path(1, 'internal')];
      await changed();
      await flush();
      final latest = inventory.value.single;
      first.complete([_path(2, 'stale')]);
      await flush();
      expect(inventory.value.single, same(latest));
      expect(latest.target, 'internal');
    },
  );

  test(
    'an empty fallback is throttled without delaying native notices',
    () async {
      var queries = 0;
      enumerate = () {
        queries++;
        return [];
      };
      await inventory.start();
      await inventory.refreshIfEmpty();
      await inventory.refreshIfEmpty();
      expect(queries, 2);
      expect(inventory.value, isEmpty);

      enumerate = () => [_path(7, 'local-virtual-target')];
      await changed();
      await flush();
      final display = inventory.value.single;
      await inventory.refreshIfEmpty();
      expect(inventory.value.single, same(display));
    },
  );

  test(
    'failed, malformed and missing native inventory leave viewing unavailable',
    () async {
      await inventory.start();
      expect(inventory.value, hasLength(2));
      enumerate = () => throw PlatformException(code: 'unavailable');
      await changed();
      await flush();
      expect(inventory.value, isEmpty);
      enumerate = () => [
        _path(1, 'internal'),
        {'source': 4},
      ];
      await changed();
      await flush();
      expect(inventory.value, isEmpty);
      messenger.setMockMethodCallHandler(_channel, null);
      await changed();
      await flush();
      expect(inventory.value, isEmpty);
    },
  );

  for (final disconnect in [false, true]) {
    test(
      disconnect
          ? 'a phone that disconnects during display refresh cannot capture'
          : 'a recovered local virtual output starts preview and revokes on removal',
      () async {
        var queries = 0;
        enumerate = () {
          queries++;
          return [];
        };
        await inventory.start();
        final platform = FakeLinkPlatform();
        final captures = <_PreviewCapture>[];
        final host = LinkHost(
          workspace: Workspace.mock(),
          platform: platform,
          screenDisplays: inventory,
          refreshScreenDisplays: inventory.refreshIfEmpty,
          startScreenCapture: (display, _, _) async {
            expect(display, same(inventory.value.single));
            final capture = _PreviewCapture();
            captures.add(capture);
            return capture;
          },
        );
        addTearDown(host.dispose);
        await host.load();
        await host.setEnabled(true);
        final offer = (await host.beginPairing())!;
        final phone = platform.phone(LinkIdentity.generate());
        addTearDown(phone.close);
        final peer = await LinkPeer.connect(
          await phone.connect(LinkAddress(host.id)),
        );
        addTearDown(peer.close);
        await peer.call(LinkMethods.hello, {'token': encodeKey(offer.token)});
        await peer.call(LinkMethods.confirm);

        Future<Map<String, Object?>> status() async =>
            await peer.call(LinkMethods.screenStatus) as Map<String, Object?>;
        expect((await status())['displays'], isEmpty);
        expect(queries, 1);
        host.setScreenViewingEnabled(true);
        final authorization = host.screenViewingAuthorization;
        expect(authorization.current, isNull);

        final reply = Completer<Object?>();
        final requested = Completer<void>();
        enumerate = () {
          queries++;
          if (!requested.isCompleted) requested.complete();
          return reply.future;
        };
        const deadline = Duration(seconds: 3);
        final opening = peer.openChannel(LinkMethods.screenStream, {
          'mode': 'preview',
        }, deadline);
        opening.ignore();
        await requested.future.timeout(deadline);
        expect(authorization.current, isNull);
        if (disconnect) {
          final sessions = <ScreenViewingRequest>[];
          authorization.addListener(() {
            if (authorization.current case final request?) {
              sessions.add(request);
            }
          });
          final rejected = expectLater(
            opening,
            throwsA(isA<LinkClosedException>()),
          );
          await peer.close();
          await rejected;
          reply.complete([_path(7, 'local-virtual-target')]);
          await flush();
          expect(inventory.value, hasLength(1));
          expect(sessions, isEmpty);
          expect(captures, isEmpty);
          return;
        }
        final statusWhileRefreshing = status();
        reply.complete([
          _path(7, 'local-virtual-target', name: 'Virtual display'),
        ]);
        final recovered = await statusWhileRefreshing;
        expect(queries, 2);
        final id = recovered['activeDisplay'];
        expect(id, isA<int>());
        expect(recovered['displays'], [
          containsPair('name', 'Virtual display · DISPLAY7'),
        ]);
        expect(recovered.toString(), isNot(contains('local-virtual-target')));

        final stream = await opening;
        final request = authorization.current!;
        expect(request.display, 'Virtual display · DISPLAY7');
        expect(request.phase, ScreenViewingPhase.viewing);
        expect(stream.handshake, containsPair('activeDisplay', id));
        stream.incoming.listen(
          (_) {},
          onError: (Object error) {
            expect(error, isA<LinkClosedException>());
          },
        );

        enumerate = () => [];
        await changed();
        await stream.done.timeout(deadline);
        await captures.single.closed.future.timeout(deadline);
        expect(authorization.current, isNull);
        expect((await status())['displays'], isEmpty);
      },
    );
  }

  test('native topology notification revokes host grants before enumeration returns', () async {
    await inventory.start();
    final platform = FakeLinkPlatform();
    final host = LinkHost(
      workspace: Workspace.mock(),
      platform: platform,
      screenDisplays: inventory,
      startScreenCapture: (_, _, _) async =>
          throw StateError('Unexpected capture'),
    );
    addTearDown(host.dispose);
    await host.load();
    final offer = (await host.beginPairing())!;
    host.setScreenViewingEnabled(true);
    final phone = platform.phone(LinkIdentity.generate());
    addTearDown(phone.close);
    final peer = await LinkPeer.connect(
      await phone.connect(LinkAddress(host.id)),
    );
    addTearDown(peer.close);
    final incoming = platform.node!.connections.single;
    await peer.call(LinkMethods.hello, {
      'name': 'Test phone',
      'token': encodeKey(offer.token),
    });
    await peer.call(LinkMethods.confirm);

    final old = inventory.value.last;
    final grant = host.requestScreenViewing(incoming, display: old)!;
    final authorization = host.screenViewingAuthorization;
    expect(authorization.markViewing(grant), isTrue);

    final replacement = Completer<Object?>();
    enumerate = () => replacement.future;
    await changed();
    expect(authorization.current, isNull);
    expect(authorization.isAllowed(grant), isFalse);
    await grant.ended;
    expect(host.requestScreenViewing(incoming, display: old), isNull);

    replacement.complete([_path(2, 'external')]);
    await flush();
    final next = inventory.value.single;
    expect(next.label, old.label);
    expect(next, isNot(same(old)));
    expect(host.requestScreenViewing(incoming, display: old), isNull);
    final fresh = host.requestScreenViewing(incoming, display: next)!;
    expect(authorization.isAllowed(fresh), isTrue);
    authorization.invalidate(fresh);
  });

  test('RDP reconnect requires a fresh grant for the same display', () async {
    const deadline = Duration(seconds: 3);
    final paths = [_path(1, 'rdp:target', name: 'RDP')];
    enumerate = () => {'state': 'rdp', 'paths': paths};
    await inventory.start();
    final platform = FakeLinkPlatform();
    final captures = <_PreviewCapture>[];
    final host = LinkHost(
      workspace: Workspace.mock(),
      platform: platform,
      screenDisplays: inventory,
      startScreenCapture: (display, _, _) async {
        expect(display, same(inventory.value.single));
        expect(display.isRdp, isTrue);
        expect(display.viewOnly, isFalse);
        final capture = _PreviewCapture();
        captures.add(capture);
        return capture;
      },
    );
    addTearDown(host.dispose);
    await host.load();
    await host.setEnabled(true);
    host.setScreenViewingEnabled(true);
    final offer = (await host.beginPairing())!;
    final phone = platform.phone(LinkIdentity.generate());
    addTearDown(phone.close);
    final peer = await LinkPeer.connect(
      await phone.connect(LinkAddress(host.id)),
    );
    addTearDown(peer.close);
    await peer.call(LinkMethods.hello, {'token': encodeKey(offer.token)});
    await peer.call(LinkMethods.confirm);

    final authorization = host.screenViewingAuthorization;
    Future<Map<String, Object?>> status() async =>
        await peer.call(LinkMethods.screenStatus) as Map<String, Object?>;
    Future<LinkChannel> open(Object? id) async =>
        peer.openChannel(LinkMethods.screenStream, {'displayId': id}, deadline);

    final oldId = (await status())['activeDisplay'];
    expect(oldId, isA<int>());
    final oldStream = await open(oldId);
    final frame = Completer<void>();
    oldStream.incoming.listen((packet) {
      if (packet.first == 1 && !frame.isCompleted) frame.complete();
    }, onError: (Object error) => expect(error, isA<LinkClosedException>()));
    await frame.future.timeout(deadline);
    final oldGrant = authorization.current!;
    expect(authorization.isAllowed(oldGrant), isTrue);

    final disconnected = Completer<Object?>();
    enumerate = () => disconnected.future;
    await changed();
    expect(inventory.value, isEmpty);
    expect(authorization.isAllowed(oldGrant), isFalse);
    await oldStream.done.timeout(deadline);
    await captures.single.closed.future.timeout(deadline);
    expect((await status())['displays'], isEmpty);

    enumerate = () => {'state': 'rdp', 'paths': paths};
    await changed();
    await flush();
    disconnected.complete({'state': 'inactive', 'paths': []});
    await flush();
    final newId = (await status())['activeDisplay'];
    expect(newId, isA<int>());
    expect(newId, isNot(oldId));
    await expectLater(
      peer.openChannel(LinkMethods.screenStream, {'displayId': 65535}),
      throwsA(
        isA<LinkRemoteException>().having((e) => e.code, 'code', 'notFound'),
      ),
    );
    expect(authorization.current, isNull);
    final newStream = await open('$oldId');
    expect(newStream.handshake, containsPair('activeDisplay', newId));
    expect(captures, hasLength(2));
    final newGrant = authorization.current!;
    expect(newGrant, isNot(same(oldGrant)));
    final newFrame = Completer<void>();
    newStream.incoming.listen((packet) {
      if (packet.first == 1 && !newFrame.isCompleted) newFrame.complete();
    }, onError: (Object error) => expect(error, isA<LinkClosedException>()));
    await newFrame.future.timeout(deadline);
    await newStream.close();
    await newGrant.ended.timeout(deadline);
    await captures.last.closed.future.timeout(deadline);

    enumerate = () => {
      'state': 'rdp',
      'paths': [...paths, _path(2, 'rdp:second-target', name: 'RDP 2')],
    };
    await changed();
    await flush();
    expect((await status())['displays'], hasLength(2));
    await expectLater(
      peer.openChannel(LinkMethods.screenStream, {'displayId': oldId}),
      throwsA(
        isA<LinkRemoteException>().having((e) => e.code, 'code', 'notFound'),
      ),
    );
    expect(authorization.current, isNull);
  });
}
