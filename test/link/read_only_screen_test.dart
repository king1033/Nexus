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
  @override
  ScreenFrameSize size = (width: 640, height: 360);

  final closed = Completer<void>();
  int pulls = 0;
  int firstFlags = 3;
  Future<void>? closeGate;
  Future<ReadOnlyScreenFrame?> Function()? read;

  @override
  Future<ReadOnlyScreenFrame?> nextFrame() async {
    pulls++;
    if (read case final override?) return override();
    final flags = pulls == 1 ? firstFlags : 3;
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
  Future<void> send(Uint8List packet) async {
    packets.add(packet);
    await sendGate;
  }

  Future<void>? sendGate;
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
  late PrepareVirtualScreen prepare;
  late bool confirmedHeadless;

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
    start = (display, revoked, profile) async {
      expect(
        displays.value.any((target) => identical(target, display)),
        isTrue,
      );
      final capture = _Capture();
      captures.add(capture);
      return capture;
    };
    startControl = (_, _, _) async => throw StateError('Unexpected control');
    prepare = (_) async => null;
    confirmedHeadless = false;
    host = LinkHost(
      workspace: Workspace.mock(),
      platform: platform,
      screenDisplays: displays,
      startScreenCapture: (display, revoked, profile) =>
          start(display, revoked, profile),
      listScreenModes: (display) => listModes(display),
      canPrepareVirtualDisplay: () => confirmedHeadless,
      prepareVirtualDisplay: (isCurrent) => prepare(isCurrent),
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

  test('paired screen quality changes keep the same grant and update frame dimensions', () async {
    final peer = await connect();
    host.setScreenViewingEnabled(true);
    final profiles = <ScreenCaptureProfile>[];
    start = (display, _, profile) async {
      expect(display, same(displays.value.single));
      profiles.add(profile);
      return (_Capture()
        ..size = (
          width: profile.maxWidth.clamp(2, 1920),
          height: profile.maxHeight.clamp(2, 1080),
        ));
    };
    final channel = await peer.openChannel(_stream, {
      'maxW': 1280,
      'maxH': 720,
      'bitrateKbps': 3000,
    }, _deadline);
    expect(channel.handshake, containsPair('width', 1280));
    expect(channel.handshake, containsPair('height', 720));
    final grant = authorization.current;
    final frames = <ByteData>[];
    channel.incoming.listen((bytes) {
      if (bytes.first == 1) frames.add(ByteData.sublistView(bytes));
    }, onError: (Object _) {});
    await _until(() => frames.isNotEmpty);
    expect(frames.first.getUint16(10, Endian.little), 1280);
    await channel.send(Uint8List.fromList([0x11, 0xff]));
    await channel.send(
      Uint8List.fromList([
        0x11,
        ...utf8.encode(
          jsonEncode({
            'maxWidth': 99999,
            'maxHeight': 2160,
            'fps': 'invalid',
            'bitrateKbps': 6000,
            'mode': 'control',
            'displayId': 65535,
          }),
        ),
      ]),
    );
    await _until(
      () => frames.any((frame) => frame.getUint16(10, Endian.little) == 1920),
    );
    final next = frames.firstWhere(
      (frame) => frame.getUint16(10, Endian.little) == 1920,
    );
    expect(next.getUint16(12, Endian.little), 1080);
    expect(
      next.getUint16(14, Endian.little),
      frames.first.getUint16(14, Endian.little),
    );
    expect(next.getUint8(9), 3);
    expect(profiles, [
      (maxWidth: 1280, maxHeight: 720, fps: 15, bitrateKbps: 3000),
      (maxWidth: 3840, maxHeight: 2160, fps: 15, bitrateKbps: 6000),
    ]);
    expect(authorization.current, same(grant));
    await channel.close();
  });

  test(
    'RDP preview advertises control when enabled and switches on request',
    () async {
      final display = ScreenViewingDisplay('RDP', isRdp: true);
      displays.value = [display];
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      final input = _Control();
      var starts = 0;
      startControl = (target, id, _) async {
        expect(target, same(display));
        starts++;
        return input;
      };
      final channel = await peer.openChannel(_stream, {'mode': 'preview'});
      final ticket = authorization.current!;
      final statuses = <Map<String, Object?>>[];
      var frame = 0;
      var controlFrame = 0;
      channel.incoming.listen((packet) {
        if (packet.first == 2) {
          statuses.add(
            jsonDecode(utf8.decode(packet.sublist(1))) as Map<String, Object?>,
          );
        } else if (packet.first == 1) {
          frame = ByteData.sublistView(packet).getUint32(1, Endian.little);
          if ((packet[9] & 4) != 0) controlFrame = frame;
        }
      }, onError: (Object _) {});
      Future<void> mode(String value, [int? displayId]) => channel.send(
        Uint8List.fromList([
          0x11,
          ...utf8.encode(jsonEncode({'mode': value, 'displayId': ?displayId})),
        ]),
      );
      Future<void> ack(int seq) {
        final packet = Uint8List(9)..[0] = 0x12;
        ByteData.sublistView(packet).setUint32(1, seq, Endian.little);
        return channel.send(packet);
      }

      expect(channel.handshake, containsPair('canControl', false));
      await _until(() => frame > 0);
      final beforeOptIn = frame;
      await mode('control');
      await _until(() => frame > beforeOptIn);
      expect(starts, 0);
      host.setScreenControlEnabled(true);
      await _until(() => statuses.last['canControl'] == true);
      expect(statuses.last['mode'], 'preview');
      await mode('control', 65535);
      final previewFrame = frame;
      await _until(() => frame > previewFrame);
      expect(starts, 0);
      await ack(frame);
      await mode('control', channel.handshake['activeDisplay'] as int);
      await _until(() => controlFrame > 0);
      expect(statuses.last['mode'], 'control');
      expect(authorization.current, same(ticket));
      final key = Uint8List.fromList([0x10, 5, 4, 0, 0, 0, 1, 0]);
      await channel.send(key);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(input.packets, isEmpty);
      await ack(controlFrame);
      await channel.send(key);
      await _until(() => input.packets.length == 1);
      await mode('preview');
      await _until(() => statuses.last['mode'] == 'preview');
      expect(statuses.last['canControl'], isTrue);
      expect(input.closes, 1);
      expect(ticket.control, isFalse);
      input.termination.complete();
      final previewAgain = frame;
      await _until(() => frame > previewAgain);
      expect(channel.isClosed, isFalse);
      await channel.close();
    },
  );

  test(
    'a pointer burst does not end remote control or drop button edges',
    () async {
      final peer = await connect();
      final input = _Control();
      final blocked = Completer<void>();
      input.sendGate = blocked.future;
      addTearDown(() {
        if (!blocked.isCompleted) blocked.complete();
      });
      startControl = (_, _, _) async => input;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      final channel = await peer.openChannel(_stream, {'mode': 'control'});
      final ticket = authorization.current!;
      var frame = 0;
      channel.incoming.listen((packet) {
        if (packet.first == 1) {
          frame = ByteData.sublistView(packet).getUint32(1, Endian.little);
        }
      }, onError: (Object _) {});
      await _until(() => frame > 0);
      final ack = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(ack).setUint32(1, frame, Endian.little);
      await channel.send(ack);
      final display = channel.handshake['activeDisplay'] as int;
      final move = Uint8List(12)..setAll(0, [0x10, 1]);
      ByteData.sublistView(move)
        ..setUint16(2, display, Endian.little)
        ..setFloat32(4, 0.5, Endian.little)
        ..setFloat32(8, 0.5, Endian.little);
      await channel.send(move);
      await _until(() => input.packets.isNotEmpty);
      Uint8List button(int down) {
        final packet = Uint8List(14)..setAll(0, [0x10, 3, 0, 0, 0, down]);
        ByteData.sublistView(packet)
          ..setUint16(2, display, Endian.little)
          ..setFloat32(6, -1, Endian.little)
          ..setFloat32(10, -1, Endian.little);
        return packet;
      }

      await channel.send(button(1));
      for (var index = 0; index < 80; index++) {
        await channel.send(move);
      }
      await channel.send(button(0));
      expect(channel.isClosed, isFalse);
      expect(authorization.current, same(ticket));
      blocked.complete();
      await _until(
        () => input.packets.last[1] == 3 && input.packets.last[5] == 0,
      );
      expect(input.packets.where((p) => p[1] == 3).map((p) => p[5]), [1, 0]);
      expect(input.packets.where((p) => p[1] == 1).length, lessThan(32));
      expect(input.closes, 0);
      await channel.close();
    },
  );

  for (final path in [LinkPathKind.lan, LinkPathKind.relay]) {
    test('video keeps flowing without frame ACKs on ${path.name}', () async {
      platform.network.path = LinkPath(path);
      final peer = await connect();
      final input = _Control();
      startControl = (_, _, _) async => input;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      final channel = await peer.openChannel(_stream, {'mode': 'control'});
      final ticket = authorization.current!;
      var lastFrame = 0;
      channel.incoming.listen((packet) {
        if (packet.first == 1) {
          lastFrame = ByteData.sublistView(packet).getUint32(1, Endian.little);
        }
      }, onError: (Object _) {});
      await _until(() => lastFrame >= 3);
      final firstFrames = lastFrame;
      // Wait beyond the old ACK timeout while the receiver consumes frames.
      await Future<void>.delayed(const Duration(milliseconds: 5300));
      expect(channel.isClosed, isFalse);
      expect(authorization.current, same(ticket));
      expect(lastFrame, greaterThan(firstFrames));

      final key = Uint8List.fromList([0x10, 5, 4, 0, 0, 0, 1, 0]);
      final ack = Uint8List(9)..[0] = 0x12;
      ByteData.sublistView(ack).setUint32(1, 0xffffffff, Endian.little);
      await channel.send(ack);
      await channel.send(key);
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(input.packets, isEmpty);
      ByteData.sublistView(ack).setUint32(1, lastFrame, Endian.little);
      await channel.send(ack);
      await channel.send(key);
      await _until(() => input.packets.length == 1);
      await channel.close();
      await ticket.ended.timeout(_deadline);
      await captures.single.closed.future.timeout(_deadline);
      expect(input.closes, 1);
    });
  }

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
      peer.openChannel(_stream, {'displayId': true}),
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
    'RDP preview cannot forward input and control yields to local activity',
    () async {
      displays.value = [ScreenViewingDisplay('RDP', isRdp: true)];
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

      final preview = await peer.openChannel(_stream, const {}, _deadline);
      final previewTicket = authorization.current!;
      expect(previewTicket.control, isFalse);
      expect(preview.handshake, containsPair('canControl', true));
      expect(preview.handshake, containsPair('mode', 'preview'));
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

      final phases = <ScreenViewingPhase>[];
      authorization.addListener(() {
        if (authorization.current case final session?) {
          phases.add(session.phase);
        }
      });
      final channel = await peer.openChannel(_stream, control, _deadline);
      expect(phases, [ScreenViewingPhase.starting, ScreenViewingPhase.viewing]);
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
      start = (display, revoked, profile) async {
        final capture = await original(display, revoked, profile) as _Capture;
        if (captures.length == 2) capture.firstFlags = 0;
        return capture;
      };
      controller.switchMode = (w, h) async {
        modeCalls.add((w, h));
        if (w == 1024) return false;
        return changed.future;
      };
      final ready = Completer<ScreenControlSession>();
      startControl = (_, _, _) => ready.future;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      const method = LinkMethods.screenSetResolution;
      const size = {'width': 1280, 'height': 720};
      await expectLater(owner.call(method, size), throwsA(_remote('disabled')));
      final opening = owner.openChannel(_stream, {
        'mode': 'control',
      }, _deadline);
      await pending();
      try {
        await expectLater(
          owner.call(method, size),
          throwsA(_remote('disabled')),
        );
      } finally {
        ready.complete(controller);
      }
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
      start = (display, revoked, profile) {
        if (captures.isEmpty) return original(display, revoked, profile);
        replacing.complete();
        return replacement.future;
      };
      startControl = (_, _, _) async => controller;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      final opening = owner.openChannel(_stream, {'mode': 'control'});
      final ticket = await pending();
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
    'a read-only target opens opted-in preview and rejects control',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      displays.value = [
        ScreenViewingDisplay('Read-only fixture', viewOnly: true),
      ];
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

      final channel = await peer.openChannel(_stream, {
        'displayId': id,
      }, _deadline);
      final request = authorization.current!;
      expect(request.display, 'Read-only fixture');
      expect(request.control, isFalse);
      expect(channel.handshake, containsPair('canControl', false));
      channel.incoming.listen(
        (_) {},
        onError: (Object error) {
          expect(error, isA<LinkClosedException>());
        },
      );
      displays.value = [];
      await request.ended;
      await channel.done.timeout(_deadline);
      await captures.single.closed.future.timeout(_deadline);
      displays.value = [
        ScreenViewingDisplay('Read-only fixture', viewOnly: true),
      ];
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
      var attempts = 0;
      prepare = (_) async {
        attempts++;
        return null;
      };
      for (final mode in ['preview', 'control']) {
        await expectLater(
          peer.openChannel(_stream, {'mode': mode}),
          throwsA(_remote('noDisplay')),
        );
      }
      expect(attempts, 0);
      expect(authorization.current, isNull);
      expect(captures, isEmpty);
    },
  );

  test(
    'an eligible paired stream leases a display until capture closes',
    () async {
      final peer = await connect();
      final stranger = await connect(paired: false);
      final display = ScreenViewingDisplay('Managed display');
      final starting = Completer<void>();
      final assigned = Completer<void>();
      final released = Completer<void>();
      var attempts = 0;
      displays.value = [];
      confirmedHeadless = true;
      prepare = (isCurrent) async {
        expect(++attempts, 1);
        expect(isCurrent(), isTrue);
        starting.complete();
        await assigned.future;
        displays.value = [display];
        return ScreenVirtualDisplayLease(display, ({required immediate}) async {
          expect(immediate, isFalse);
          expect(captures.single.closed.isCompleted, isTrue);
          displays.value = [];
          released.complete();
        });
      };
      host.setScreenViewingEnabled(true);
      expect((await peer.call(_status) as Map)['displays'], isEmpty);
      await expectLater(
        stranger.openChannel(_stream),
        throwsA(_remote(LinkErrors.unknown)),
      );
      await expectLater(
        peer.openChannel(_stream, {'displayId': 57}),
        throwsA(_remote('noDisplay')),
      );
      expect(attempts, 0);

      final opening = peer.openChannel(_stream, {
        'display': 'active',
      }, _deadline);
      await starting.future.timeout(_deadline);
      await expectLater(peer.openChannel(_stream), throwsA(_remote('busy')));
      assigned.complete();
      final channel = await opening;
      final frame = await channel.incoming
          .firstWhere((bytes) => bytes[0] == 0x01)
          .timeout(_deadline);
      expect(frame.sublist(16), [0, 0, 0, 1, 0x65]);
      expect(authorization.current!.display, 'Managed display');
      await channel.close();
      await released.future.timeout(_deadline);
      expect((await peer.call(_status) as Map)['displays'], isEmpty);
    },
  );

  test('a competing output prevents a virtual display stream', () async {
    final peer = await connect();
    final managed = ScreenViewingDisplay('Managed');
    final releases = <bool>[];
    displays.value = [];
    confirmedHeadless = true;
    prepare = (_) async {
      displays.value = [managed, ScreenViewingDisplay('Physical')];
      return ScreenVirtualDisplayLease(managed, ({required immediate}) async {
        releases.add(immediate);
      });
    };
    host.setScreenViewingEnabled(true);
    await expectLater(peer.openChannel(_stream), throwsA(_remote('noDisplay')));
    expect(captures, isEmpty);
    expect(releases, [true]);
  });

  test(
    'a virtual display without a keyframe is released immediately',
    () async {
      final peer = await connect();
      final managed = ScreenViewingDisplay('Managed');
      final capture = _Capture()..read = (() async => null);
      final releases = <bool>[];
      displays.value = [];
      confirmedHeadless = true;
      prepare = (_) async {
        displays.value = [managed];
        return ScreenVirtualDisplayLease(managed, ({required immediate}) async {
          expect(capture.closed.isCompleted, isTrue);
          releases.add(immediate);
        });
      };
      start = (_, _, _) async => capture;
      host.setScreenViewingEnabled(true);
      await expectLater(
        peer.openChannel(_stream, const {}, const Duration(seconds: 8)),
        throwsA(_remote('noDisplay')),
      );
      expect(capture.pulls, greaterThan(1));
      expect(releases, [true]);
      expect(authorization.current, isNull);
    },
  );

  test('revoking an active virtual stream releases without a delay', () async {
    final peer = await connect();
    final managed = ScreenViewingDisplay('Managed');
    final release = Completer<bool>();
    displays.value = [];
    confirmedHeadless = true;
    prepare = (_) async {
      displays.value = [managed];
      return ScreenVirtualDisplayLease(managed, ({required immediate}) async {
        expect(captures.single.closed.isCompleted, isTrue);
        release.complete(immediate);
      });
    };
    host.setScreenViewingEnabled(true);
    final channel = await peer.openChannel(_stream, const {}, _deadline);
    final frame = Completer<void>();
    channel.incoming.listen((bytes) {
      if (bytes[0] == 0x01 && !frame.isCompleted) frame.complete();
    }, onError: (Object _) {});
    await frame.future.timeout(_deadline);
    host.setScreenViewingEnabled(false);
    expect(await release.future.timeout(_deadline), isTrue);
  });

  test(
    'disabling automatic display releases a lease that arrives late',
    () async {
      final peer = await connect();
      final display = ScreenViewingDisplay('Late display');
      final started = Completer<void>();
      final continueAcquiring = Completer<void>();
      var wasReleased = false;
      displays.value = [];
      confirmedHeadless = true;
      prepare = (isCurrent) async {
        started.complete();
        await continueAcquiring.future;
        expect(isCurrent(), isFalse);
        return ScreenVirtualDisplayLease(display, ({required immediate}) async {
          expect(immediate, isTrue);
          wasReleased = true;
        });
      };
      host.setScreenViewingEnabled(true);
      final failure = expectLater(
        peer.openChannel(_stream),
        throwsA(_remote('cancelled')),
      );
      await started.future.timeout(_deadline);
      await host.setAutomaticVirtualDisplay(false);
      expect(platform.kept['automaticVirtualDisplay'], isFalse);
      continueAcquiring.complete();
      await failure;
      expect(wasReleased, isTrue);
      await expectLater(
        peer.openChannel(_stream),
        throwsA(_remote('noDisplay')),
      );
      expect(captures, isEmpty);
    },
  );

  test(
    'legacy preview selectors open the chosen display without approval',
    () async {
      final peer = await connect();
      displays.value = [
        ScreenViewingDisplay('Primary'),
        ScreenViewingDisplay('Secondary'),
      ];
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      final status = await peer.call(_status) as Map<String, Object?>;
      final available = status['displays'] as List<Object?>;
      final first = (available.first as Map<String, Object?>)['id'];
      final second = (available.last as Map<String, Object?>)['id'];
      for (final (params, name, id) in [
        ({'display': 'active'}, 'Primary', first),
        ({'displayId': '$second'}, 'Secondary', second),
      ]) {
        final modes = await peer.call(LinkMethods.screenListModes, {
          'displayId': params.values.single,
        }) as Map<String, Object?>;
        expect(modes['displayId'], id);
        final channel = await peer.openChannel(_stream, params, _deadline);
        final request = authorization.current!;
        expect(request.display, name);
        expect(request.control, isFalse);
        expect(authorization.isAllowed(request), isTrue);
        expect(captures, hasLength(id == first ? 1 : 2));
        expect(channel.handshake, containsPair('activeDisplay', id));
        final activeModes = await peer.call(LinkMethods.screenListModes, {
          'displayId': 'active',
        }) as Map<String, Object?>;
        expect(activeModes['displayId'], id);
        await channel.close();
        await request.ended;
        await captures.last.closed.future;
      }
      for (final invalid in ['active', '$second']) {
        await expectLater(
          peer.openChannel(_stream, {'mode': 'control', 'displayId': invalid}),
          throwsA(_remote('notFound')),
        );
      }
      expect(authorization.current, isNull);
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
      peer.call(LinkMethods.screenListModes, {'displayId': 'unknown'}),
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

  test('opted-in preview starts without a prompt, sends status first and stops on opt-out', () async {
    final peer = await connect();
    host.setScreenViewingEnabled(true);
    final selected = ScreenViewingDisplay('Fixture display 2');
    displays.value = [...displays.value, selected];
    final entered = Completer<void>();
    final ready = Completer<void>();
    final phases = <ScreenViewingPhase>[];
    authorization.addListener(() {
      if (authorization.current case final request?) phases.add(request.phase);
    });
    final originalStart = start;
    start = (display, revoked, profile) async {
      expect(display, same(selected));
      entered.complete();
      await ready.future;
      return originalStart(display, revoked, profile);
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
    try {
      expect(request.display, 'Fixture display 2');
      expect(phases, [ScreenViewingPhase.starting]);
      expect(authorization.isAllowed(request), isTrue);
      await entered.future.timeout(_deadline);
      expect(captures, isEmpty);
      await expectLater(peer.openChannel(_stream), throwsA(_remote('busy')));
    } finally {
      // Release the fixture even when a pre-start assertion fails.
      ready.complete();
      if (request.phase == ScreenViewingPhase.pending) {
        authorization.deny(request);
        await opening.then<void>((_) {}, onError: (Object _) {});
      }
    }
    final channel = await opening;
    expect(phases, [ScreenViewingPhase.starting, ScreenViewingPhase.viewing]);
    expect(channel.handshake, containsPair('codec', 'h264'));
    expect(channel.handshake, containsPair('canControl', false));
    expect(channel.handshake, containsPair('activeDisplay', displayId));
    final packets = <Uint8List>[];
    final errors = <Object>[];
    channel.incoming.listen(packets.add, onError: errors.add);
    await _until(() => packets.length >= 3);
    expect(packets.take(3).map((p) => p.first), [2, 1, 1]);
    final header = ByteData.sublistView(packets[1]);
    expect(header.getUint32(1, Endian.little), 1);
    expect(header.getUint32(5, Endian.little), 42);
    expect(header.getUint8(9), 3);
    expect(header.getUint16(10, Endian.little), 640);
    expect(header.getUint16(12, Endian.little), 360);
    expect(header.getUint16(14, Endian.little), displayId);
    expect((await capability(peer))!.viewing, isTrue);
    expect(await peer.call(_status), containsPair('activeDisplay', displayId));
    expect(errors, isEmpty);
    host.setScreenViewingEnabled(false);
    await channel.done.timeout(_deadline);
    expect(errors, [isA<LinkClosedException>()]);
    await captures.single.closed.future.timeout(_deadline);
    expect(authorization.current, isNull);
    expect((await capability(peer))!.viewing, isFalse);
  });

  test(
    'turning control off ends the session and leaves preview enabled',
    () async {
      final peer = await connect();
      final input = _Control();
      startControl = (_, _, _) async => input;
      host.setScreenViewingEnabled(true);
      host.setScreenControlEnabled(true);
      const control = {'mode': 'control'};
      final stream = await peer.openChannel(_stream, control, _deadline);
      stream.incoming.listen((_) {}, onError: (Object _) {});
      final ticket = authorization.current!;
      host.setScreenControlEnabled(false);
      await ticket.ended.timeout(_deadline);
      await stream.done.timeout(_deadline);
      await captures.single.closed.future.timeout(_deadline);
      expect(input.closes, 1);
      expect(authorization.current, isNull);
      expect((await capability(peer))!.enabled, isTrue);
      await expectLater(
        peer.openChannel(_stream, control),
        throwsA(_remote('disabled')),
      );
      final preview = await peer.openChannel(_stream, const {}, _deadline);
      expect(preview.handshake, containsPair('canControl', false));
      await preview.close();
      await captures.last.closed.future.timeout(_deadline);
    },
  );

  test(
    'removed display invalidates a startup and closes a late capture',
    () async {
      final peer = await connect();
      host.setScreenViewingEnabled(true);
      final startup = Completer<ReadOnlyScreenCapture>();
      final entered = Completer<void>();
      start = (_, _, _) {
        entered.complete();
        return startup.future;
      };
      final cancelled = expectLater(
        peer.openChannel(_stream),
        throwsA(_remote('cancelled')),
      );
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
    final channel = await peer.openChannel(_stream, const {}, _deadline);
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
    start = (_, _, _) {
      entered.complete();
      return startup.future;
    };
    final opening = expectLater(
      peer.openChannel(_stream),
      throwsA(_remote('cancelled')),
    );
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

  test('capture startup failure permits a fresh preview', () async {
    final peer = await connect();
    host.setScreenViewingEnabled(true);
    final originalStart = start;
    start = (_, _, _) async => throw StateError('fixture startup error');
    await expectLater(
      peer.openChannel(_stream, const {}, _deadline),
      throwsA(_remote('unavailable')),
    );
    expect(authorization.current, isNull);
    start = originalStart;
    final channel = await peer.openChannel(_stream, const {}, _deadline);
    expect(authorization.current!.phase, ScreenViewingPhase.viewing);
    await channel.close();
    await captures.single.closed.future.timeout(_deadline);
  });
}
