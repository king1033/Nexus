import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:bao_link/bao_link.dart';
import 'package:baocode/ide/ide_hover.dart';
import 'package:baocode/l10n/app_localizations.dart';
import 'package:baocode/link/link_host.dart';
import 'package:baocode/link/qr_view.dart';
import 'package:baocode/link/screen_viewing_authorization.dart';
import 'package:baocode/settings/pages/mobile_page.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../link/fake_link_platform.dart';

final _pairCode = find.byType(QrView);

void main() {
  testWidgets(
    'virtual display request requires local opt-in and reports the result',
    (tester) async {
      tester.view.physicalSize = const Size(780, 980);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final host = LinkHost(
        workspace: Workspace.mock(),
        platform: FakeLinkPlatform(),
        screenDisplays: const AlwaysStoppedAnimation(<ScreenViewingDisplay>[]),
        startScreenCapture: (_, _) async =>
            throw StateError('Unexpected capture'),
      );
      addTearDown(host.dispose);
      await host.load();
      await host.setEnabled(true);
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('nexus/screen-displays');
      final delivered = Completer<bool>();
      var requests = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'activateVirtualDisplay');
        expect(call.arguments, isNull);
        return ++requests == 1 ? false : delivered.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final shot = Platform.environment['NEXUS_VIRTUAL_DISPLAY_SHOT'];
      if (shot != null) {
        await tester.runAsync(() async {
          final font = FontLoader('Snapshot')
            ..addFont(
              File(r'C:\Windows\Fonts\msyh.ttc')
                  .readAsBytes()
                  .then(ByteData.sublistView),
            );
          await font.load();
          await (FontLoader(
            'codicon',
          )..addFont(rootBundle.load('assets/codicons/codicon.ttf'))).load();
        });
      }
      const frame = ValueKey('virtual-display-preview');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: shot == null ? null : ThemeData(fontFamily: 'Snapshot'),
          home: RepaintBoundary(
            key: frame,
            child: Scaffold(body: MobileSettingsPage(host: host)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final request = find.text('请求启用');
      await tester.ensureVisible(request);
      await tester.pumpAndSettle();
      await tester.tap(request);
      expect(requests, 0);

      host.setScreenViewingEnabled(true);
      await tester.pumpAndSettle();
      await tester.tap(request);
      await tester.pumpAndSettle();
      expect(find.textContaining('未能发送请求'), findsOneWidget);
      await tester.tap(request);
      await tester.pumpAndSettle();
      await tester.tap(request);
      expect(requests, 2);
      delivered.complete(true);
      await tester.pumpAndSettle();
      expect(find.textContaining('已发送启用请求'), findsOneWidget);
      expect(host.screenViewingAuthorization.current, isNull);
      expect(tester.takeException(), isNull);
      if (shot != null) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(frame),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final bytes = await image.toByteData(format: ImageByteFormat.png);
          File(shot).writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets('port mapping saves without a restart while off', (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = FakeLinkPlatform();
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.tap(find.text('Automatic Port Mapping'));
    await tester.pumpAndSettle();
    expect(find.text('Change automatic port mapping?'), findsNothing);
    expect(host.portmap, isFalse);
    expect(platform.kept['portmap'], isFalse);
    expect(platform.binds, 0);
  });

  testWidgets('port mapping confirms once and ignores taps while rebinding', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = FakeLinkPlatform();
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.tap(find.text('Allow Phones to Connect'));
    await tester.pumpAndSettle();
    expect(host.status, LinkHostStatus.listening);
    final row = find.text('Automatic Port Mapping');
    final confirm = find.text('Change automatic port mapping?');
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(host.portmap, isTrue);
    expect(platform.binds, 1);

    final gate = Completer<void>();
    platform.bindGate = gate.future;
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget);
    await tester.tap(find.text('Apply and Reconnect'));
    await tester.pumpAndSettle();
    expect(confirm, findsNothing);
    expect(host.portmap, isFalse);
    // StreamSubscription.cancel can complete on the root zone's microtask
    // queue, which pumping the fake clock alone does not drain.
    for (var i = 0; i < 5 && platform.binds < 2; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
    }
    expect(platform.binds, 2);
    expect(host.status, LinkHostStatus.starting);
    expect(platform.boundPortmap, isFalse);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(confirm, findsNothing);
    expect(platform.binds, 2);
    gate.complete();
    await tester.pumpAndSettle();
    expect(host.status, LinkHostStatus.listening);
    expect(platform.kept['portmap'], isFalse);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  for (final language in ['en', 'zh']) {
    testWidgets(
      'Nexus-first notice, third-party link and pairing in $language',
      (tester) async {
        tester.view.physicalSize = const Size(360, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final host = LinkHost(
          workspace: Workspace.mock(),
          platform: FakeLinkPlatform(),
        );
        addTearDown(host.dispose);
        await host.load();
        final opened = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: MobileSettingsPage(
                host: host,
                openDownload: (url) async {
                  opened.add(url);
                  return true;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final zh = language == 'zh';
        expect(
          find.text(zh ? 'Nexus 手机版' : 'Nexus for phones'),
          findsOneWidget,
        );
        expect(
          find.textContaining(zh ? 'Nexus 暂不支持' : 'Nexus does not support'),
          findsOneWidget,
        );
        expect(
          find.textContaining(zh ? '敬请期待。' : 'Coming soon.'),
          findsOneWidget,
        );
        // The page is about this computer's Nexus agents, not an app.
        expect(
          find.textContaining(zh ? 'Nexus 智能体' : 'Nexus agents'),
          findsOneWidget,
        );
        final baoCode = find.text(
          zh ? '前往 BaoCode 官网（第三方）' : 'Open the BaoCode website (third party)',
        );
        expect(baoCode, findsOneWidget);
        await tester.ensureVisible(baoCode);
        await tester.tap(baoCode);
        await tester.pump();
        // One third-party link, to BaoCode's own site: no phone downloads here.
        expect(opened, ['https://baocode.dev/']);
        expect(host.enabled, isFalse);
        expect(_pairCode, findsNothing);
        final pairing = find.text(zh ? '显示配对二维码' : 'Show Pairing QR Code');
        await tester.scrollUntilVisible(
          pairing,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(pairing, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('shows a code to pair with, then the safety code to compare', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = FakeLinkPlatform();
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.pump();
    expect(find.text('Off'), findsOneWidget);

    await tester.tap(find.text('Show Pairing QR Code'));
    await tester.pump();
    await tester.pump();
    expect(host.enabled, isTrue);
    expect(_pairCode, findsOneWidget);
    expect(
      find.text('On, reachable through relay-hk1.baocode.dev'),
      findsOneWidget,
    );

    // The code clicked: its link copied, for a phone that cannot scan it.
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(_pairCode);
    await tester.pump();
    expect(copied, host.offer!.uri);
    expect(find.text('Copied'), findsOneWidget);

    // A phone scans it.
    final phone = LinkIdentity.generate();
    final offer = host.offer!;
    var answered = false;
    () async {
      final connection = await platform.phone(phone).connect(offer.address);
      final peer = await LinkPeer.connect(connection);
      await peer.call(LinkMethods.hello, {
        'name': 'iPhone',
        'token': encodeKey(offer.token),
      });
      answered = true;
    }();
    for (var i = 0; i < 20 && !answered; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(answered, isTrue);
    final code = safetyCode(offer.key, phone.publicKey);
    expect(find.text('Compare with iPhone'), findsOneWidget);
    expect(find.text(code.join('  ')), findsOneWidget);

    await tester.tap(find.text("Codes Don't Match"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    expect(host.pending, isNull);
    expect(_pairCode, findsNothing);
    // The phone let go, once told.
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('a phone that found it nearby is allowed here', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = FakeLinkPlatform();
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.pump();
    expect(find.text('Find on the Local Network'), findsOneWidget);
    await tester.tap(find.text('Show Pairing QR Code'));
    await tester.pump();
    await tester.pump();

    final phone = LinkIdentity.generate();
    final key = host.offer!.key;
    final address = host.offer!.address;
    Object? confirmed;
    () async {
      final connection = await platform.phone(phone).connect(address);
      final peer = await LinkPeer.connect(connection);
      await peer.call(LinkMethods.hello, {'name': 'Pixel', 'request': true});
      confirmed = await peer.call(LinkMethods.confirm);
    }();
    for (var i = 0; i < 20 && host.pending?.needsApproval != true; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    await tester.pump();
    expect(find.text('Pixel Wants to Pair'), findsOneWidget);
    expect(
      find.text(safetyCode(key, phone.publicKey).join('  ')),
      findsOneWidget,
    );
    await tester.tap(find.text('Allow'));
    for (var i = 0; i < 20 && confirmed == null; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(confirmed, isA<Map>());
    expect(host.phones.single.name, 'Pixel');
    await tester.pump();
    expect(find.text('Paired with Pixel.'), findsOneWidget);
    // The path is counted once it has settled.
    await tester.pump(const Duration(seconds: 16));
  });

  testWidgets('phones paired before the rebuild are shown to pair again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = FakeLinkPlatform()
      ..kept = {
        'version': 1,
        'identity': {'privateKey': 'AAAA', 'publicKey': 'AAAA'},
        'phones': [
          {'key': 'AAAA', 'name': 'Old iPhone', 'system': 'iOS 18'},
        ],
      };
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.pump();
    expect(find.text('Old iPhone'), findsOneWidget);
    expect(find.textContaining('Needs pairing again'), findsOneWidget);
    await tester.tap(find.text('Pair Again'));
    await tester.pump();
    await tester.pump();
    expect(_pairCode, findsOneWidget);
    host.endPairing();
    await tester.pump();

    await tester.tap(find.text('Remove'));
    await tester.pump();
    expect(find.text('Old iPhone'), findsNothing);
    expect(find.text('No phone is paired yet.'), findsOneWidget);
  });

  testWidgets('the relays folded; open, how they are chosen, and those '
      'listed: added, moved and removed; a custom address only once Custom '
      'is picked', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const hk1 = 'relay-hk1.baocode.dev';
    const hkRelay = 'https://$hk1';
    const existing = 'https://relay.other.example';
    final platform = FakeLinkPlatform()
      ..kept = {
        'enabled': true,
        'relayMode': 'pinned',
        'pinnedRelays': [existing],
      };
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.pump();
    expect(find.text('Your List · relay.other.example'), findsOneWidget);
    expect(find.text('Add Relay'), findsNothing);
    await tester.tap(find.text('Relays'));
    await tester.pump();

    Future<void> pick(String now, String label) async {
      await tester.tap(find.text(now));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    Future<void> typeIn(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump();
    }

    Future<void> press(String tooltip, int index) async {
      await tester.tap(
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is IdeActionButton && widget.tooltip == tooltip,
            )
            .at(index),
      );
      await tester.pump();
      await tester.pump();
    }

    // Start with an existing custom list and add the built-in relay.
    expect(find.text('1. relay.other.example'), findsOneWidget);
    expect(find.text('Custom · In use'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await pick('Choose…', hk1);
    expect(host.relays, [existing, hkRelay]);
    expect(find.text('2. $hk1'), findsOneWidget);

    // Custom, last: its address typed, added once it is one.
    await pick('Choose…', 'Custom');
    expect(find.byType(TextField), findsOneWidget);
    await typeIn('not an address');
    expect(find.textContaining('Not a relay address'), findsOneWidget);
    expect(host.relays, hasLength(2));
    await typeIn('relay.example.com:8443');
    expect(host.relays.last, 'https://relay.example.com:8443');
    expect(find.text('3. relay.example.com:8443'), findsOneWidget);
    expect(find.textContaining('Not a relay address'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    // Moved up to the first: bound to it alone.
    await press('Move Up', 2);
    await press('Move Up', 1);
    expect(host.relays, ['https://relay.example.com:8443', existing, hkRelay]);
    expect(host.activeRelay, 'https://relay.example.com:8443');
    await tester.tap(find.text('Relays'));
    await tester.pump();
    expect(
      find.text(
        'Your List · relay.example.com:8443 → relay.other.example → $hk1',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Relays'));
    await tester.pump();

    // Removed down to one: that one cannot be.
    await press('Remove', 0);
    await press('Remove', 0);
    expect(host.relays, [hkRelay]);
    await press('Remove', 0);
    expect(host.relays, [hkRelay]);
  });

  testWidgets('direct only: no relay kept, its port typed and kept alone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final platform = FakeLinkPlatform();
    final host = LinkHost(workspace: Workspace.mock(), platform: platform);
    addTearDown(host.dispose);
    await host.load();
    await host.setEnabled(true);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MobileSettingsPage(host: host)),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Relays'));
    await tester.pump();

    Future<void> pick(String now, String label) async {
      await tester.tap(find.text(now));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    Future<void> typeIn(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump();
    }

    expect(find.text('Add Relay'), findsNothing);
    expect(
      find.textContaining('There is no second built-in relay'),
      findsOneWidget,
    );
    await pick('Automatic', 'Direct Only');
    expect(host.relayMode, LinkRelayMode.direct);
    expect(host.relays, isEmpty);
    expect(find.text('On, direct only'), findsOneWidget);
    // The port, and where it can be reached: none yet, its address is the
    // LAN's alone.
    expect(find.text('Direct Port'), findsOneWidget);
    expect(find.text('Direct Address'), findsOneWidget);
    expect(find.textContaining('No public address yet'), findsOneWidget);

    await typeIn('51000');
    expect(host.linkPort, 51000);
    await typeIn('80');
    expect(host.linkPort, 51000);
    expect(find.textContaining('1024 to 65535'), findsOneWidget);

    await pick('Direct Only', 'Automatic');
    expect(host.relays, defaultLinkRelays);
    expect(find.text('Direct Port'), findsNothing);
  });
}
