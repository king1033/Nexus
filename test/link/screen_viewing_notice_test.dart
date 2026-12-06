import 'dart:io';
import 'dart:ui' as ui;

import 'package:baocode/ide/ide_switch.dart';
import 'package:baocode/l10n/app_localizations.dart';
import 'package:baocode/link/link_host.dart';
import 'package:baocode/link/screen_viewing_authorization.dart';
import 'package:baocode/link/screen_viewing_notice.dart';
import 'package:baocode/main.dart';
import 'package:baocode/settings/app_locale.dart';
import 'package:baocode/settings/app_settings.dart';
import 'package:baocode/settings/pages/mobile_page.dart';
import 'package:baocode/workspace/workspace.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_link_platform.dart';

final _allow = find.text('Allow this time');
final _deny = find.text('Deny');
final _stop = find.text('Stop viewing');
final _active = find.text('Screen viewing is active');
final _starting = find.text('Screen viewing approved · starting');

ScreenViewingRequest _request(
  ScreenViewingAuthorization authorization, {
  String device = 'Test phone',
  String display = 'Display 2 (1920 × 1080)',
  bool Function()? isValid,
  bool control = false,
}) => authorization.request(
  device: device,
  display: display,
  isValid: isValid ?? () => true,
  control: control,
)!;

Future<ScreenViewingAuthorization> _pumpNotice(WidgetTester tester) async {
  final authorization = ScreenViewingAuthorization();
  addTearDown(authorization.dispose);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) =>
          ScreenViewingNotice(authorization: authorization, child: child!),
      home: const Scaffold(body: Center(child: Text('Workspace'))),
    ),
  );
  return authorization;
}

void main() {
  test(
    'turning off the phone service revokes the current authorization',
    () async {
      final host = LinkHost(
        workspace: Workspace.mock(),
        platform: FakeLinkPlatform(),
      );
      addTearDown(host.dispose);
      await host.load();
      await host.setEnabled(true);
      final authorization = host.screenViewingAuthorization;
      final request = _request(authorization);
      authorization.approve(request);
      expect(authorization.markViewing(request), isTrue);
      await host.setEnabled(false);
      await request.ended;
      expect(authorization.isAllowed(request), isFalse);
      expect(authorization.current, isNull);
    },
  );

  testWidgets('denial and expiration leave no permission to start', (
    tester,
  ) async {
    final authorization = await _pumpNotice(tester);
    expect(_allow, findsNothing);
    expect(find.text('Workspace'), findsOneWidget);
    expect(
      authorization.request(
        device: 'Phone',
        display: 'Display',
        isValid: () => false,
      ),
      isNull,
    );
    expect(
      authorization.request(device: 'Phone', display: ' ', isValid: () => true),
      isNull,
    );

    final denied = _request(authorization);
    await tester.pump();
    expect(find.text('Device: Test phone'), findsOneWidget);
    expect(find.text('Display: Display 2 (1920 × 1080)'), findsOneWidget);
    expect(
      find.text('Viewing only. The device cannot control this computer.'),
      findsOneWidget,
    );
    expect(authorization.isAllowed(denied), isFalse);
    expect(authorization.markViewing(denied), isFalse);
    expect(
      authorization.request(
        device: 'Other',
        display: 'Other',
        isValid: () => true,
      ),
      isNull,
    );
    await tester.tap(_deny);
    await tester.pump();
    expect(await denied.decision, isFalse);
    await denied.ended;
    expect(_allow, findsNothing);

    final expired = _request(authorization);
    await tester.pump();
    final oldAllow = tester
        .widget<TextButton>(
          find.ancestor(of: _allow, matching: find.byType(TextButton)),
        )
        .onPressed!;
    await tester.pump(const Duration(seconds: 30));
    expect(_allow, findsNothing);
    final replacement = _request(authorization);
    oldAllow();
    expect(await expired.decision, isFalse);
    expect(authorization.current, same(replacement));
    expect(authorization.isAllowed(replacement), isFalse);
    authorization.deny(replacement);
  });

  testWidgets('connection loss blocks even a click before the UI refreshes', (
    tester,
  ) async {
    final authorization = await _pumpNotice(tester);
    var connected = true;
    final disconnected = _request(authorization, isValid: () => connected);
    await tester.pump();
    connected = false;
    await tester.tap(_allow);
    await tester.pump();
    expect(await disconnected.decision, isFalse);
    expect(authorization.isAllowed(disconnected), isFalse);
    expect(_allow, findsNothing);
    final fresh = _request(authorization);
    authorization.approve(disconnected);
    authorization.invalidate(disconnected);
    expect(authorization.current, same(fresh));
    expect(authorization.isAllowed(fresh), isFalse);
    authorization.invalidate(fresh);
  });

  testWidgets(
    'one approval, then active only after confirmed start, then stop',
    (tester) async {
      final authorization = await _pumpNotice(tester);
      final request = _request(authorization);
      await tester.pump();
      await tester.tap(_allow);
      await tester.tap(_allow); // Still the old button, before the next frame.
      await tester.pump();
      expect(await request.decision, isTrue);
      expect(authorization.isAllowed(request), isTrue);
      expect(_starting, findsOneWidget);
      expect(_active, findsNothing);
      expect(_allow, findsNothing);
      expect(_stop, findsOneWidget);

      expect(authorization.markViewing(request), isTrue);
      await tester.pump(const Duration(seconds: 31));
      expect(_active, findsOneWidget);
      final staleStop = tester
          .widget<TextButton>(
            find.ancestor(of: _stop, matching: find.byType(TextButton)),
          )
          .onPressed!;
      await tester.tap(_stop);
      await tester.pump();
      await request.ended;
      expect(authorization.isAllowed(request), isFalse);
      expect(_active, findsNothing);
      expect(_stop, findsNothing);
      final next = _request(authorization);
      staleStop();
      expect(authorization.current, same(next));
      authorization.deny(next);
    },
  );

  testWidgets(
    'stop while starting prevents a late startup from becoming active',
    (tester) async {
      final authorization = await _pumpNotice(tester);
      final request = _request(authorization);
      await tester.pump();
      await tester.tap(_allow);
      await tester.pump();
      await tester.tap(_stop);
      await tester.pump();
      await request.ended;
      expect(authorization.markViewing(request), isFalse);
      expect(_active, findsNothing);
      expect(_starting, findsNothing);
    },
  );

  testWidgets(
    'a failed validity check during startup ends the previous grant',
    (tester) async {
      final authorization = await _pumpNotice(tester);
      var displayPresent = true;
      final request = _request(authorization, isValid: () => displayPresent);
      await tester.pump();
      await tester.tap(_allow);
      displayPresent = false;
      expect(authorization.markViewing(request), isFalse);
      await request.ended;
      await tester.pump();
      expect(_active, findsNothing);
      expect(_starting, findsNothing);
    },
  );

  testWidgets(
    'mobile settings requires local opt-in and keeps screen viewing off by default',
    (tester) async {
      final shots = Platform.environment['NEXUS_CONSENT_SHOTS'];
      if (shots != null) await _loadFonts(tester);
      tester.view.physicalSize = const Size(980, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final displays = ValueNotifier<List<ScreenViewingDisplay>>([]);
      final host = LinkHost(
        workspace: Workspace.mock(),
        platform: FakeLinkPlatform(),
        screenDisplays: displays,
        startScreenCapture: (_, _) async =>
            throw StateError('No request expected'),
        startScreenControl: (_, _, _) async =>
            throw StateError('No request expected'),
      );
      addTearDown(() {
        host.dispose();
        displays.dispose();
      });
      await host.load();
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData.dark(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: MobileSettingsPage(host: host)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final label = find.text('允许请求观看屏幕');
      final toggle = find.byWidgetPredicate(
        (widget) => widget is IdeSwitch && widget.semanticLabel == '允许请求观看屏幕',
      );
      IdeSwitch control() => tester.widget<IdeSwitch>(toggle);
      IdeSwitch remoteInput() => tester.widget<IdeSwitch>(
        find.byWidgetPredicate(
          (widget) => widget is IdeSwitch && widget.semanticLabel == '允许请求远程控制',
        ),
      );
      expect(remoteInput().enabled, isFalse);
      expect(control().value, isFalse);
      expect(control().enabled, isFalse);
      await host.setEnabled(true);
      await tester.pumpAndSettle();
      expect(control().enabled, isTrue);
      expect(control().value, isFalse);
      if (shots != null) {
        await _shot(tester, boundary, '$shots/mobile-opt-in-off.png');
      }
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(host.screenViewingEnabled, isTrue);
      expect(control().value, isTrue);
      expect(remoteInput().enabled, isTrue);
      expect(remoteInput().value, isFalse);
      await tester.tap(find.text('允许请求远程控制'));
      await tester.pumpAndSettle();
      expect(remoteInput().value, isTrue);
      if (shots != null) {
        await _shot(tester, boundary, '$shots/mobile-opt-in-on.png');
      }
      await tester.tap(find.text('允许手机连接'));
      await tester.pumpAndSettle();
      expect(host.screenViewingEnabled, isFalse);
      expect(control().enabled, isFalse);
      expect(remoteInput().enabled, isFalse);
      expect(remoteInput().value, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'the Windows workbench shows Chinese consent and stop above a dialog',
    (tester) async {
      final shots = Platform.environment['NEXUS_CONSENT_SHOTS'];
      if (shots != null) await _loadFonts(tester);
      tester.view.physicalSize = const Size(980, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final workspace = Workspace.mock();
      final host = LinkHost(workspace: workspace, platform: FakeLinkPlatform());
      addTearDown(host.dispose);
      final locale = AppLocale(storage: MemoryLocaleStorage('zh-cn'));
      addTearDown(locale.dispose);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: BaoCodeApp(
            workspace: workspace,
            appLocale: locale,
            settings: AppSettings(locale: locale, link: host),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final waiting = find.text('屏幕观看请求');
      final running = find.text('正在共享屏幕');
      expect(waiting, findsNothing);
      final authorization = host.screenViewingAuthorization;
      final request = _request(
        authorization,
        device: '测试手机',
        display: '副显示器（1920 × 1080）',
      );
      await tester.pumpAndSettle();
      expect(waiting, findsOneWidget);
      expect(find.text('申请设备：测试手机'), findsOneWidget);
      if (shots != null) await _shot(tester, boundary, '$shots/pending-zh.png');
      await tester.tap(find.text('允许本次观看'));
      await tester.pumpAndSettle();
      expect(running, findsNothing);
      expect(authorization.markViewing(request), isTrue);
      final route = Navigator.of(tester.element(find.byType(Scaffold).first));
      route.push<void>(
        DialogRoute<void>(
          context: route.context,
          builder: (_) => const AlertDialog(title: Text('本机对话框')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('本机对话框'), findsOneWidget);
      expect(running, findsOneWidget);
      if (shots != null) await _shot(tester, boundary, '$shots/active-zh.png');
      await tester.tap(find.text('停止观看').hitTestable());
      await tester.pumpAndSettle();
      await request.ended;
      expect(running, findsNothing);
      expect(find.text('本机对话框'), findsOneWidget);
      final input = _request(
        authorization,
        device: '测试手机',
        display: '副显示器（1920 × 1080）',
        control: true,
      );
      await tester.pumpAndSettle();
      expect(find.text('远程控制请求'), findsOneWidget);
      expect(find.text('允许本次观看'), findsNothing);
      if (shots != null) {
        await _shot(tester, boundary, '$shots/control-pending-zh.png');
      }
      await tester.tap(find.text('允许本次远程控制').hitTestable());
      await tester.pumpAndSettle();
      expect(authorization.markViewing(input), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('正在共享屏幕和键鼠控制'), findsOneWidget);
      if (shots != null) {
        await _shot(tester, boundary, '$shots/control-active-zh.png');
      }
      final localInput = ValueNotifier(false);
      addTearDown(localInput.dispose);
      final clipboard = authorization.requestClipboard(
        input,
        write: true,
        localInputActive: localInput,
      )!;
      await tester.pumpAndSettle();
      expect(find.text('允许这台设备替换当前剪贴板文本？'), findsOneWidget);
      final approveClipboard = find.widgetWithText(TextButton, '允许本次观看');
      // The clipboard button has its own label and is initially disabled.
      expect(approveClipboard, findsNothing);
      final clipboardButton = find.widgetWithText(TextButton, '允许本次操作');
      expect(tester.widget<TextButton>(clipboardButton).onPressed, isNull);
      localInput.value = true;
      await tester.pumpAndSettle();
      if (shots != null) {
        await _shot(tester, boundary, '$shots/clipboard-write-zh.png');
      }
      await tester.tap(clipboardButton.hitTestable());
      await tester.pumpAndSettle();
      expect(await clipboard.decision, isTrue);
      final expiring = authorization.requestClipboard(
        input,
        write: false,
        localInputActive: localInput,
      )!;
      await tester.pump(const Duration(seconds: 20));
      expect(await expiring.decision, isFalse);
      expect(find.text('允许这台设备读取当前剪贴板文本？'), findsNothing);
      await tester.tap(find.text('停止远程控制').hitTestable());
      await tester.pumpAndSettle();
      await input.ended;
      route.pop();
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}

Future<void> _loadFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final font = await File(r'C:\Windows\Fonts\msyh.ttc').readAsBytes();
    for (final family in ['Segoe UI', 'Microsoft YaHei UI', 'Roboto']) {
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(font)))).load();
    }
    await (FontLoader(
      'codicon',
    )..addFont(rootBundle.load('assets/codicons/codicon.ttf'))).load();
  });
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final saved = await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data.buffer.asUint8List());
      return true;
    } finally {
      image.dispose();
    }
  });
  expect(saved, isTrue);
}
