import 'package:bao_link/bao_link.dart';
import 'package:baocode/link/link_host.dart';
import 'package:baocode/link/screen_viewing_authorization.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_link_platform.dart';

void main() {
  late LinkHost host;
  late FakeLinkPlatform platform;
  late LinkIdentity phone;
  late ScreenViewingDisplay display;
  late ValueNotifier<List<ScreenViewingDisplay>> displays;
  late ScreenViewingAuthorization authorization;

  setUp(() async {
    platform = FakeLinkPlatform();
    display = ScreenViewingDisplay('Display 2');
    displays = ValueNotifier([display]);
    host = LinkHost(
      workspace: Workspace.mock(),
      platform: platform,
      screenDisplays: displays,
    );
    await host.load();
    phone = LinkIdentity.generate();
    authorization = host.screenViewingAuthorization;
  });

  tearDown(() {
    host.dispose();
    displays.dispose();
  });

  Future<(LinkPeer, LinkConnection)> connect() async {
    final node = platform.phone(phone);
    addTearDown(node.close);
    final transport = await node.connect(LinkAddress(host.id));
    final incoming = platform.node!.connections.last;
    final peer = await LinkPeer.connect(transport);
    addTearDown(peer.close);
    return (peer, incoming);
  }

  Future<(LinkPeer, LinkConnection)> pair() async {
    final offer = (await host.beginPairing())!;
    final (peer, incoming) = await connect();
    await peer.call(LinkMethods.hello, {
      'name': 'Fixture phone',
      'token': encodeKey(offer.token),
    });
    await peer.call(LinkMethods.confirm);
    return (peer, incoming);
  }

  ScreenViewingRequest? request(
    LinkConnection incoming, {
    ScreenViewingDisplay? target,
  }) => host.requestScreenViewing(incoming, display: target ?? display);

  test(
    'only the paired incoming connection and known target can request',
    () async {
      await host.setEnabled(true);
      final (unpaired, notPaired) = await connect();
      await expectLater(
        unpaired.call(LinkMethods.hello),
        throwsA(isA<LinkRemoteException>()),
      );
      expect(request(notPaired), isNull);
      await unpaired.close();

      final (peer, incoming) = await pair();
      expect(authorization.current, isNull, reason: 'Pairing is not consent');
      expect(request(peer.connection), isNull);
      expect(
        request(incoming, target: ScreenViewingDisplay(display.label)),
        isNull,
      );
      for (final method in ['screenStatus', 'screenStream']) {
        await expectLater(
          peer.call(method),
          throwsA(
            isA<LinkRemoteException>().having(
              (error) => error.code,
              'code',
              'unknown',
            ),
          ),
        );
      }
      expect(authorization.current, isNull);
      final ticket = request(incoming)!;
      expect(ticket.device, 'Fixture phone');
      expect(ticket.display, 'Display 2');
      expect(authorization.isAllowed(ticket), isFalse);
      expect(request(incoming), isNull);
      authorization.deny(ticket);
      expect(await ticket.decision, isFalse);
    },
  );

  test('closing the transport revokes before a late approval and requires new consent', () async {
    final (peer, incoming) = await pair();
    final pending = request(incoming)!;
    // The transport closes immediately; LinkPeer's done callback may not yet run.
    peer.connection.close();
    authorization.approve(pending);
    expect(await pending.decision, isFalse);
    await pending.ended;
    expect(request(incoming), isNull);

    final (freshPeer, freshIncoming) = await connect();
    await freshPeer.call(LinkMethods.hello);
    final fresh = request(freshIncoming)!;
    authorization.approve(pending);
    expect(authorization.current, same(fresh));
    expect(authorization.isAllowed(fresh), isFalse);
    authorization.approve(fresh);
    expect(authorization.markViewing(fresh), isTrue);
    await freshPeer.close();
    await fresh.ended.timeout(const Duration(seconds: 1));
    expect(authorization.isAllowed(fresh), isFalse);
    expect(authorization.current, isNull);
  });

  test(
    'a replacement link for the same phone supersedes the active grant',
    () async {
      final (_, incoming) = await pair();
      final old = request(incoming)!;
      authorization.approve(old);
      expect(authorization.markViewing(old), isTrue);

      final (replacement, newIncoming) = await connect();
      expect(request(newIncoming), isNull, reason: 'Hello has not completed');
      await replacement.call(LinkMethods.hello);
      await old.ended.timeout(const Duration(seconds: 1));
      expect(request(incoming), isNull);
      final fresh = request(newIncoming)!;
      expect(authorization.isAllowed(old), isFalse);
      expect(authorization.isAllowed(fresh), isFalse);
      expect(host.phones, hasLength(1));
      authorization.invalidate(old);
      expect(authorization.current, same(fresh));
      authorization.deny(fresh);
    },
  );

  test(
    'display removal or same-label replacement cannot carry consent over',
    () async {
      final (_, incoming) = await pair();
      final pending = request(incoming)!;
      final extra = ScreenViewingDisplay('Display 1');
      displays.value = [display, extra];
      expect(authorization.current, same(pending));
      displays.value = [extra];
      expect(authorization.current, isNull);
      authorization.approve(pending);
      expect(await pending.decision, isFalse);
      expect(request(incoming), isNull);

      final replacement = ScreenViewingDisplay(display.label);
      displays.value = [replacement];
      expect(request(incoming), isNull);
      final fresh = request(incoming, target: replacement)!;
      authorization.approve(fresh);
      expect(authorization.markViewing(fresh), isTrue);
      displays.value = [ScreenViewingDisplay(display.label)];
      expect(authorization.current, isNull);
      expect(authorization.isAllowed(fresh), isFalse);
      await fresh.ended;
      expect(request(incoming, target: replacement), isNull);
    },
  );

  for (final fromPhone in [false, true]) {
    test(
      'unpairing from ${fromPhone ? 'phone' : 'desktop'} revokes before disconnect',
      () async {
        final (peer, incoming) = await pair();
        final ticket = request(incoming)!;
        authorization.approve(ticket);
        expect(authorization.markViewing(ticket), isTrue);
        if (fromPhone) {
          await peer.call(LinkMethods.unpair);
          expect(incoming.isClosed, isFalse);
        } else {
          host.unpair(host.phones.single);
        }
        expect(host.phones, isEmpty);
        expect(authorization.current, isNull);
        expect(authorization.isAllowed(ticket), isFalse);
        expect(request(incoming), isNull);
        await ticket.ended;
      },
    );
  }

  test('endpoint rebind revokes while keeping the phone paired', () async {
    final (_, incoming) = await pair();
    final ticket = request(incoming)!;
    authorization.approve(ticket);
    expect(authorization.markViewing(ticket), isTrue);
    await host.setPortmap(false);
    await ticket.ended.timeout(const Duration(seconds: 1));
    expect(host.phones, hasLength(1));
    expect(request(incoming), isNull);
    final (next, afterRebind) = await connect();
    await next.call(LinkMethods.hello);
    final fresh = request(afterRebind)!;
    expect(authorization.isAllowed(fresh), isFalse);
    authorization.deny(fresh);
  });
}
