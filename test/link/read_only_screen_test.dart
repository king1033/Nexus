import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bao_link/bao_link.dart';
import 'package:baocode/link/link_host.dart';
import 'package:baocode/link/read_only_screen.dart';
import 'package:baocode/link/screen_viewing_authorization.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

import 'fake_link_platform.dart';

const _deadline = Duration(seconds: 3);
const _stream = LinkMethods.screenStream;
const _status = LinkMethods.screenStatus;

Matcher _remote(String code) =>
    isA<LinkRemoteException>().having((e) => e.code, 'code', code);

Future<void> _until(bool Function() ready) async {
  final clock = Stopwatch()..start();
  while (!ready()) {
    if (clock.elapsed > _deadline) throw TimeoutException('Fixture stalled');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

class _Capture implements ReadOnlyScreenCapture {
  final closed = Completer<void>();
  int pulls = 0;
  int firstFlags = 3;
  Future<void>? closeGate;

  @override
  Future<ReadOnlyScreenFrame> nextFrame() async {
    final flags = ++pulls == 1 ? firstFlags : 3;
    return ReadOnlyScreenFrame(
      Uint8List.fromList([0, 0, 0, 1, 0x65]),
      42,
      flags,
    );
  }

  @override
  Future<void> close() async {
    await closeGate;
    if (!closed.isCompleted) closed.complete();
  }
}

class _Control implements ScreenControlSession {
  @override
  final ValueNotifier<bool> localInputActive = ValueNotifier(false);
  final packets = <Uint8List>[];
  final termination = Completer<void>();
  @override
  Future<void> get ended => termination.future;
  int closes = 0;

  @override
  Future<void> send(Uint8List packet) async => packets.add(packet);

  Future<bool> Function(int, int)? switchMode;

  @override
  Future<bool> setResolution(int width, int height) async =>
      await switchMode?.call(width, height) ?? false;

  @override
  Future<void> close() async => closes++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LinkHost host;
  late FakeLinkPlatform platform;
  late ValueNotifier<List<ScreenViewingDisplay>> displays;
  late ScreenViewingAuthorization authorization;
  late List<_Capture> captures;
  late StartReadOnlyScreenCapture start;
  late ListScreenModes listModes;
  late StartScreenControl startControl;

  setUp(() async {
    platform = FakeLinkPlatform();
    displays = ValueNotifier([ScreenViewingDisplay('Fixture display')]);
    captures = [];
    listModes = (_) async => [
      {
        'width': 1920,
        'height': 1080,
        'scale': 1.0,
        'refreshHz': 60,
        'current': true,
      },
    ];
    start = (display, revoked) async {
      expect(
        displays.value.any((target) => identical(target, display)),
        isTrue,
      );
      final capture = _Capture();
      captures.add(capture);
      return capture;
    };
    startControl = (_, _, _) async => throw StateError('Unexpected control');
    host = LinkHost(
      workspace: Workspace.mock(),
      platform: platform,
      screenDisplays: displays,
      startScreenCapture: (display, revoked) => start(display, revoked),
      listScreenModes: (display) => listModes(display),
      startScreenControl: (display, id, revoked) =>
          startControl(display, id, revoked),
    );
    authorization = host.screenViewingAuthorization;
    await host.load();
    await host.setEnabled(true);
    addTearDown(() {
      host.dispose();
      displays.dispose();
    });
  });

  Future<LinkPeer> connect({bool paired = true}) async {
    final offer = paired ? (await host.beginPairing())! : null;
    final phone = platform.phone(LinkIdentity.generate());
    addTearDown(phone.close);
    final peer = await LinkPeer.connect(
      await phone.connect(LinkAddress(host.id)),
    );
    addTearDown(peer.close);
    if (offer != null) {
      await peer.call(LinkMethods.hello, {'token': encodeKey(offer.token)});
      await peer.call(LinkMethods.confirm);
    }
    return peer;
  }

  Future<ScreenViewingRequest> pending() async {
    await _until(() => authorization.current != null);
    return authorization.current!;
  }

  Future<LinkScreenCapability?> capability(LinkPeer peer) async =>
      LinkState.fromJson(
        await peer.call(LinkMethods.state) as Map<String, Object?>,
      ).screen;

  test('only paired peers see availability; default is off and opt-in pushes state', () async {
    final stranger = await connect(paired: false);
    await expectLater(
      stranger.call(_status),
      throwsA(isA<LinkRemoteException>()),
    );
    await expectLater(
      stranger.call(LinkMethods.state),
      throwsA(isA<LinkRemoteException>()),
    );
    final peer = await connect();
    expect((await capability(peer))!.enabled, isFalse);
    final hidden = await peer.call(_status) as Map<String, Object?>;
    expect(hidden['displays'], isEmpty);
    await expectLater(peer.openChannel(_stream), throwsA(_remote('disabled')));

    final changed = peer.events.firstWhere((e) => e.name == LinkEvents.state);
    host.setScreenViewingEnabled(true);
    final state = LinkState.fromJson(
      (await changed.timeout(_deadline)).data as Map<String, Object?>,
    );
    expect(state.screen!.enabled, isTrue);
    expect(state.screen!.canControl, isFalse);
    expect(state.screen!.permissionInput, isFalse);
    await expectLater(
      stranger.openChannel(_stream),
      throwsA(_remote(LinkErrors.unknown)),
    );
    await expectLater(
      peer.openChannel(_stream, {'mode': 'control'}),
      throwsA(_remote('disabled')),
    );
    await expectLater(
      peer.openChannel(_stream, {'displayId': '1'}),
      throwsA(_remote('notFound')),
    );
    await expectLater(
      peer.openChannel(_stream, {'displayId': 65535}),
      throwsA(_remote('notFound')),
    );
    expect(captures, isEmpty);
    expect(authorization.current, isNull);
  });

  test(
    'preview cannot forward input and control yields to local activity',
    () async {
      final peer = await connect();
      final stranger = await connect(paired: false);
      final input = _Control();
      var starts = 0;
      startControl = (display, id, _) async {
        expect(display, same(displays.value.single));
        expect(id, greaterThan(0));
        starts++;
        return input;
      };
      host.setScreenControlEnabled(true);
      expect(host.screenControlEnabled, isFalse);
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      expect((await capability(peer))!.canControl, isTrue);
      const control = {'mode': 'control'};
      await expectLater(
        stranger.openChannel(_stream, control),
        throwsA(_remote(LinkErrors.unknown)),
      );

      final previewOpen = peer.openChannel(_stream);
      final previewTicket = await pending();
      expect(previewTicket.control, isFalse);
      authorization.approve(previewTicket);
      final preview = await previewOpen;
      expect(preview.handshake, containsPair('canControl', false));
      final key = Uint8List.fromList([0x10, 5, 4, 0, 0, 0, 1, 0]);
      final text = Uint8List.fromList([0x10, 6, 3, 0, 0xe4, 0xb8, 0xad]);
      final previewPackets = <Uint8List>[];
      preview.incoming.listen(previewPackets.add, onError: (Object _) {});
      await _until(() => previewPackets.any((p) => p.first == 1));
      final ack = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(ack).setUint32(1, 1, Endian.little);
      await preview.send(ack);
      await preview.send(text);
      authorization.invalidate(previewTicket);
      await preview.done.timeout(_deadline);
      await captures.single.closed.future.timeout(_deadline);
      expect(starts, 0);

      final denied = expectLater(
        peer.openChannel(_stream, control),
        throwsA(_remote('denied')),
      );
      final deniedTicket = await pending();
      expect(deniedTicket.control, isTrue);
      authorization.deny(deniedTicket);
      await denied;
      expect(starts, 0);

      final opening = peer.openChannel(_stream, control);
      final ticket = await pending();
      expect(starts, 0);
      authorization.approve(ticket);
      final channel = await opening;
      expect(channel.handshake, containsPair('canControl', true));
      expect(starts, 1);
      expect(await peer.call(_status), containsPair('controlling', true));
      final packets = <Uint8List>[];
      channel.incoming.listen(packets.add, onError: (Object _) {});
      await channel.send(text);
      await _until(() => packets.any((p) => p.first == 1));
      expect(input.packets, isEmpty);
      expect(packets.firstWhere((p) => p.first == 1)[9], 7);
      await channel.send(ack);
      await channel.send(Uint8List(4101)..setAll(0, [0x10, 6, 1, 16]));
      await channel.send(key);
      await _until(() => input.packets.isNotEmpty);
      expect(input.packets, [key]);

      input.localInputActive.value = true;
      await channel.send(text);
      bool reported(bool value) => packets.any(
        (p) =>
            p.first == 2 &&
            (jsonDecode(utf8.decode(p.sublist(1)))
                    as Map)['localInputActive'] ==
                value,
      );
      await _until(() => reported(true));
      expect(input.packets, hasLength(1));
      input.localInputActive.value = false;
      await channel.send(text);
      await _until(() => input.packets.length >= 2);
      expect(input.packets, [key, text]);
      input.termination.complete();
      await channel.done.timeout(_deadline);
      await _until(() => input.closes == 1);
      expect(authorization.current, isNull);
      expect(host.screenViewingEnabled, isTrue);
      expect((await capability(peer))!.canControl, isTrue);
      host.setScreenControlEnabled(false);
      expect((await capability(peer))!.canControl, isFalse);
    },
  );

  test(
    'disconnect during control startup closes the late controller',
    () async {
      final peer = await connect();
      final input = _Control();
      final started = Completer<void>();
      final startup = Completer<ScreenControlSession>();
      startControl = (_, _, _) {
        started.complete();
        return startup.future;
      };
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      final opening = expectLater(
        peer.openChannel(_stream, {'mode': 'control'}),
        throwsA(isA<LinkClosedException>()),
      );
      final ticket = await pending();
      authorization.approve(ticket);
      await started.future.timeout(_deadline);
      await peer.close();
      await opening;
      await ticket.ended.timeout(_deadline);
      startup.complete(input);
      await captures.single.closed.future.timeout(_deadline);
      expect(input.closes, 1);
      expect(input.packets, isEmpty);
      expect(authorization.current, isNull);
    },
  );

  test(
    'clipboard needs the active connection and local consent each time',
    () async {
      final owner = await connect();
      final other = await connect();
      final input = _Control();
      startControl = (_, _, _) async => input;
      const read = LinkMethods.screenClipboardRead;
      const write = LinkMethods.screenClipboardWrite;
      final calls = <String>[];
      final delayedRead = Completer<Map<String, String>>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        calls.add(call.method);
        if (call.method == 'Clipboard.getData') {
          return calls.length == 2 ? {'text': '测试文本'} : delayedRead.future;
        }
        expect(call.method, 'Clipboard.setData');
        expect(call.arguments, {'text': '测试文本'});
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      await expectLater(owner.call(read), throwsA(_remote('disabled')));
      final opening = owner.openChannel(_stream, {'mode': 'control'});
      final ticket = await pending();
      authorization.approve(ticket);
      final channel = await opening;
      var frame = 0;
      channel.incoming.listen((packet) {
        if (packet.first == 1) {
          frame = ByteData.sublistView(packet).getUint32(1, Endian.little);
        }
      }, onError: (Object _) {});
      await _until(() => frame > 0);
      await expectLater(owner.call(read), throwsA(_remote('unavailable')));
      final ack = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(ack).setUint32(1, frame, Endian.little);
      await channel.send(ack);
      await expectLater(other.call(read), throwsA(_remote('disabled')));
      await expectLater(
        owner.call(write, {'text': 'x' * 65537}),
        throwsA(_remote('invalid')),
      );
      input.localInputActive.value = true;
      await expectLater(owner.call(read), throwsA(_remote('unavailable')));
      input.localInputActive.value = false;

      final declined = expectLater(
        owner.call(read),
        throwsA(_remote('denied')),
      );
      await _until(() => authorization.clipboard != null);
      final first = authorization.clipboard!;
      authorization.decideClipboard(first, true);
      expect(authorization.clipboard, same(first));
      await expectLater(
        owner.call(write, {'text': '测试文本'}),
        throwsA(_remote('busy')),
      );
      final key = Uint8List.fromList([0x10, 5, 4, 0, 0, 0, 1, 0]);
      await channel.send(key);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(input.packets, isEmpty);
      expect(calls, isEmpty);
      authorization.decideClipboard(first, false);
      await declined;

      final writing = owner.call(write, {'text': '测试文本', 'paste': true});
      await _until(() => authorization.clipboard != null);
      final second = authorization.clipboard!;
      expect(second.write, isTrue);
      input.localInputActive.value = true;
      authorization.decideClipboard(first, true);
      expect(authorization.clipboard, same(second));
      authorization.decideClipboard(second, true);
      expect(await writing, {'ok': true, 'pasted': false});
      expect(calls, ['Clipboard.setData']);
      input.localInputActive.value = false;
      await channel.send(key);
      await _until(() => input.packets.length == 1);

      final successfulRead = owner.call(read);
      await _until(() => authorization.clipboard != null);
      expect(authorization.clipboard!.write, isFalse);
      input.localInputActive.value = true;
      authorization.decideClipboard(authorization.clipboard!, true);
      expect(await successfulRead, {'text': '测试文本'});
      input.localInputActive.value = false;

      final reading = expectLater(
        owner.call(read),
        throwsA(_remote('unavailable')),
      );
      await _until(() => authorization.clipboard != null);
      input.localInputActive.value = true;
      authorization.decideClipboard(authorization.clipboard!, true);
      await _until(() => calls.length == 3);
      await channel.close();
      await ticket.ended.timeout(_deadline);
      delayedRead.complete({'text': '不得发给手机'});
      await reading;
    },
  );

  test(
    'only the streaming grant can switch; input waits for the new frame',
    () async {
      final owner = await connect();
      final other = await connect();
      final controller = _Control();
      final changed = Completer<bool>();
      final modeCalls = <(int, int)>[];
      final original = start;
      start = (display, revoked) async {
        final capture = await original(display, revoked) as _Capture;
        if (captures.length == 2) capture.firstFlags = 0;
        return capture;
      };
      controller.switchMode = (w, h) async {
        modeCalls.add((w, h));
        if (w == 1024) return false;
        return changed.future;
      };
      startControl = (_, _, _) async => controller;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      const method = LinkMethods.screenSetResolution;
      const size = {'width': 1280, 'height': 720};
      await expectLater(owner.call(method, size), throwsA(_remote('disabled')));
      final opening = owner.openChannel(_stream, {'mode': 'control'});
      final ticket = await pending();
      await expectLater(owner.call(method, size), throwsA(_remote('disabled')));
      authorization.approve(ticket);
      final channel = await opening;
      final displayId = channel.handshake['activeDisplay'];
      final frames = <int>[];
      channel.incoming.listen((packet) {
        if (packet.first == 1) {
          frames.add(ByteData.sublistView(packet).getUint32(1, Endian.little));
        }
      }, onError: (Object _) {});
      Future<void> ack(int seq) {
        final packet = Uint8List(9)..[0] = 0x12;
        ByteData.sublistView(packet).setUint32(1, seq, Endian.little);
        return channel.send(packet);
      }

      await _until(() => frames.length == 2);
      expect(await owner.call(method, size), {'ok': false});
      await ack(1);
      await ack(2);
      await _until(() => frames.length > 2);
      await expectLater(other.call(method, size), throwsA(_remote('disabled')));
      await expectLater(
        owner.call(method, {...size, 'displayId': 65535}),
        throwsA(_remote('notFound')),
      );
      expect(await owner.call(method, {...size, 'width': '1280'}), {
        'ok': false,
      });
      expect(await owner.call(method, {...size, 'width': 1024}), {'ok': false});
      expect(modeCalls, [(1024, 720)]);
      expect(captures, hasLength(1));
      final switching = owner.call(method, size);
      await _until(() => modeCalls.length == 2);
      final previousFrame = frames.last;
      final key = Uint8List.fromList([0x10, 5, 4, 0, 0, 0, 1, 0]);
      await channel.send(key);
      expect(await owner.call(method, size), {'ok': false});
      expect(controller.packets, isEmpty);
      changed.complete(true);
      expect(await switching, {'ok': true, 'displayId': displayId, ...size});
      expect(captures, hasLength(2));
      expect(captures.first.closed.isCompleted, isTrue);
      await _until(() => frames.last > previousFrame);
      expect(captures.last.pulls, greaterThanOrEqualTo(2));
      await ack(previousFrame);
      await channel.send(key);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(controller.packets, isEmpty);
      await ack(frames.last);
      await channel.send(key);
      await _until(() => controller.packets.length == 1);
      await channel.close();
      await _until(() => controller.closes == 1);
      await captures.last.closed.future.timeout(_deadline);
    },
  );

  test(
    'revocation restores control while a replacement capture is pending',
    () async {
      final owner = await connect();
      final controller = _Control()..switchMode = (_, _) async => true;
      final replacing = Completer<void>();
      final replacement = Completer<ReadOnlyScreenCapture>();
      final original = start;
      start = (display, revoked) {
        if (captures.isEmpty) return original(display, revoked);
        replacing.complete();
        return replacement.future;
      };
      startControl = (_, _, _) async => controller;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      final opening = owner.openChannel(_stream, {'mode': 'control'});
      final ticket = await pending();
      authorization.approve(ticket);
      final channel = await opening;
      var frames = 0;
      channel.incoming.listen((packet) {
        if (packet.first == 1) frames++;
      }, onError: (Object _) {});
      await _until(() => frames == 2);
      final ack = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(ack).setUint32(1, 1, Endian.little);
      await channel.send(ack);
      await _until(() => frames == 3);
      final switching = owner.call(LinkMethods.screenSetResolution, {
        'width': 1280,
        'height': 720,
      });
      await replacing.future.timeout(_deadline);
      authorization.invalidate(ticket);
      expect(await switching, {'ok': false});
      await _until(() => controller.closes == 1);
      expect(captures.single.closed.isCompleted, isTrue);
      final lateCapture = _Capture();
      replacement.complete(lateCapture);
      await lateCapture.closed.future.timeout(_deadline);
      expect(lateCapture.pulls, 0);
    },
  );

  test(
    'an RDP target exposes preview only and still requires consent',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      displays.value = [ScreenViewingDisplay('RDP', viewOnly: true)];
      final status = await peer.call(_status) as Map<String, Object?>;
      expect(status['allowControl'], isFalse);
      expect((await capability(peer))!.permissionInput, isFalse);
      final id = status['activeDisplay'];
      expect(id, isA<int>());
      await expectLater(
        peer.openChannel(_stream, {'mode': 'control', 'displayId': id}),
        throwsA(_remote('disabled')),
      );
      expect(authorization.current, isNull);
      expect(captures, isEmpty);

      final opened = expectLater(
        peer.openChannel(_stream, {'displayId': id}),
        throwsA(isA<LinkRemoteException>()),
      );
      final request = await pending();
      expect(request.display, 'RDP');
      expect(request.control, isFalse);
      expect(captures, isEmpty);
      displays.value = [];
      await request.ended;
      await opened;
      displays.value = [ScreenViewingDisplay('RDP', viewOnly: true)];
      final recovered = await peer.call(_status) as Map<String, Object?>;
      expect(recovered['activeDisplay'], isNot(id));
      expect(authorization.current, isNull);
    },
  );

  test(
    'a paired peer gets noDisplay without prompting on an empty desktop',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      displays.value = [];
      for (final mode in ['preview', 'control']) {
        await expectLater(
          peer.openChannel(_stream, {'mode': mode}),
          throwsA(_remote('noDisplay')),
        );
      }
      expect(authorization.current, isNull);
      expect(captures, isEmpty);
    },
  );

  test('opted-in paired peers can list modes but cannot switch', () async {
    final peer = await connect();
    final stranger = await connect(paired: false);
    await expectLater(
      peer.call(LinkMethods.screenListModes),
      throwsA(_remote('disabled')),
    );
    host.setScreenViewingEnabled(true);
    await expectLater(
      stranger.call(LinkMethods.screenListModes),
      throwsA(isA<LinkRemoteException>()),
    );
    final status = await peer.call(_status) as Map<String, Object?>;
    final id = status['activeDisplay'];
    final modes = await peer.call(LinkMethods.screenListModes);
    expect(modes, {
      'displayId': id,
      'modes': await listModes(displays.value.single),
    });
    expect(
      await peer.call(LinkMethods.screenListModes, {'displayId': id}),
      modes,
    );
    await expectLater(
      peer.call(LinkMethods.screenListModes, {'displayId': '1'}),
      throwsA(_remote('notFound')),
    );
    await expectLater(
      peer.call(LinkMethods.screenListModes, {'displayId': 999}),
      throwsA(_remote('notFound')),
    );
    await expectLater(
      peer.call(LinkMethods.screenSetResolution, {
        'displayId': id,
        'width': 1280,
        'height': 720,
      }),
      throwsA(_remote('disabled')),
    );
    expect(authorization.current, isNull);
    expect(captures, isEmpty);
  });

  test(
    'late resolution replies cannot cross topology or opt-in changes',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      for (final invalidate in <void Function()>[
        () => displays.value = [ScreenViewingDisplay('Fixture display')],
        () {
          host.setScreenViewingEnabled(false);
          host.setScreenViewingEnabled(true);
        },
      ]) {
        final called = Completer<void>();
        final pending = Completer<List<Map<String, Object?>>>();
        listModes = (_) {
          called.complete();
          return pending.future;
        };
        final result = expectLater(
          peer.call(LinkMethods.screenListModes),
          throwsA(_remote('notFound')),
        );
        await called.future.timeout(_deadline);
        invalidate();
        pending.complete([
          {'width': 1920, 'height': 1080},
        ]);
        await result;
      }
    },
  );

  test(
    'approval precedes capture, JSON precedes video, and stop closes once',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      final selected = ScreenViewingDisplay('Fixture display 2');
      displays.value = [...displays.value, selected];
      final originalStart = start;
      start = (display, revoked) {
        expect(display, same(selected));
        return originalStart(display, revoked);
      };
      final status = await peer.call(_status) as Map<String, Object?>;
      final targets = (status['displays'] as List).cast<Map<String, Object?>>();
      final displayId = targets.last['id'] as int;
      expect(status['activeDisplay'], isNot(displayId));
      final opening = peer.openChannel(_stream, {
        'mode': 'preview',
        'displayId': displayId,
      }, _deadline);
      final request = await pending();
      expect(request.display, 'Fixture display 2');
      expect(captures, isEmpty);
      await expectLater(peer.openChannel(_stream), throwsA(_remote('busy')));
      authorization.approve(request);
      final channel = await opening;
      expect(channel.handshake, containsPair('codec', 'h264'));
      expect(channel.handshake, containsPair('canControl', false));
      expect(channel.handshake, containsPair('activeDisplay', displayId));
      final packets = <Uint8List>[];
      final errors = <Object>[];
      channel.incoming.listen(packets.add, onError: errors.add);
      await _until(() => packets.length == 3);
      expect(packets.first.first, 2);
      expect(packets.skip(1).map((p) => p.first), [1, 1]);
      final header = ByteData.sublistView(packets[1]);
      expect(header.getUint32(1, Endian.little), 1);
      expect(header.getUint32(5, Endian.little), 42);
      expect(header.getUint8(9), 3);
      expect(header.getUint16(10, Endian.little), 640);
      expect(header.getUint16(12, Endian.little), 360);
      expect(header.getUint16(14, Endian.little), displayId);
      expect((await capability(peer))!.viewing, isTrue);
      expect(
        await peer.call(_status),
        containsPair('activeDisplay', displayId),
      );
      final invalid = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(invalid).setUint32(1, 99, Endian.little);
      await channel.send(invalid);
      await Future<void>.delayed(const Duration(milliseconds: 175));
      expect(captures.single.pulls, 2);
      final ack = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(ack).setUint32(1, 1, Endian.little);
      await channel.send(ack);
      await _until(() => packets.length == 4);
      expect(captures.single.pulls, 3);
      expect(errors, isEmpty);
      host.setScreenViewingEnabled(false);
      await channel.done.timeout(_deadline);
      expect(errors, [isA<LinkClosedException>()]);
      await captures.single.closed.future.timeout(_deadline);
      expect(authorization.current, isNull);
      expect((await capability(peer))!.viewing, isFalse);
    },
  );

  test(
    'decline and media-stream timeout revoke without closing ordinary RPC',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      final declined = expectLater(
        peer.openChannel(_stream),
        throwsA(_remote('denied')),
      );
      authorization.deny(await pending());
      await declined;
      final cancelled = expectLater(
        peer.openChannel(_stream, const {}, const Duration(milliseconds: 300)),
        throwsA(isA<TimeoutException>()),
      );
      final ticket = await pending();
      await cancelled;
      await ticket.ended.timeout(_deadline);
      expect(authorization.current, isNull);
      expect((await capability(peer))!.enabled, isTrue);
      expect(captures, isEmpty);
    },
  );

  test(
    'removed display invalidates a startup and closes a late capture',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      final startup = Completer<ReadOnlyScreenCapture>();
      final entered = Completer<void>();
      start = (_, _) {
        entered.complete();
        return startup.future;
      };
      final cancelled = expectLater(
        peer.openChannel(_stream),
        throwsA(_remote('cancelled')),
      );
      final request = await pending();
      authorization.approve(request);
      await entered.future.timeout(_deadline);
      displays.value = [ScreenViewingDisplay('Fixture display')];
      await cancelled.timeout(_deadline);
      final lateCapture = _Capture();
      startup.complete(lateCapture);
      await lateCapture.closed.future.timeout(_deadline);
      expect(lateCapture.pulls, 0);
      expect((await capability(peer))!.viewing, isFalse);
    },
  );

  test('exit revokes a live preview and waits for capture cleanup', () async {
    final peer = await connect();
    host.setScreenViewingEnabled(true);
    final opening = peer.openChannel(_stream);
    authorization.approve(await pending());
    final channel = await opening;
    final streamErrors = <Object>[];
    channel.incoming.listen((_) {}, onError: streamErrors.add);
    final capture = captures.single;
    final released = Completer<void>();
    capture.closeGate = released.future;

    var finished = false;
    final quit = host.prepareForExit().then((_) => finished = true);
    expect(authorization.current, isNull);
    host.setScreenViewingEnabled(true);
    expect(host.screenViewingEnabled, isFalse);
    await channel.done.timeout(_deadline);
    expect(streamErrors, [isA<LinkClosedException>()]);
    expect(finished, isFalse);
    released.complete();
    await quit.timeout(_deadline);
    expect(capture.closed.isCompleted, isTrue);
    await expectLater(peer.openChannel(_stream), throwsA(_remote('disabled')));
  });

  test('exit waits for a revoked startup that returns a late helper', () async {
    final peer = await connect();
    host.setScreenViewingEnabled(true);
    final startup = Completer<ReadOnlyScreenCapture>();
    final entered = Completer<void>();
    start = (_, _) {
      entered.complete();
      return startup.future;
    };
    final opening = expectLater(
      peer.openChannel(_stream),
      throwsA(_remote('cancelled')),
    );
    final ticket = await pending();
    authorization.approve(ticket);
    await entered.future.timeout(_deadline);
    var finished = false;
    final quit = host.prepareForExit().then((_) => finished = true);
    await opening.timeout(_deadline);
    expect(finished, isFalse);
    final capture = _Capture();
    startup.complete(capture);
    await quit.timeout(_deadline);
    expect(capture.closed.isCompleted, isTrue);
    expect(capture.pulls, 0);
  });

  test('capture startup failure permits a new approval', () async {
    final peer = await connect();
    host.setScreenViewingEnabled(true);
    start = (_, _) async => throw StateError('fixture startup error');
    final failed = expectLater(
      peer.openChannel(_stream),
      throwsA(_remote('unavailable')),
    );
    final first = await pending();
    authorization.approve(first);
    await failed;
    expect(authorization.current, isNull);
    final denied = expectLater(
      peer.openChannel(_stream),
      throwsA(_remote('denied')),
    );
    final second = await pending();
    expect(second, isNot(same(first)));
    authorization.deny(second);
    await denied;
  });
}
