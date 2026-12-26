import 'dart:io';
import 'dart:ui' as ui;

import 'package:baocode/chat/chat_models.dart';
import 'package:baocode/chat/widgets/notice_row.dart';
import 'package:baocode/l10n/app_localizations.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _manual = NoticeItem(
  NoticeKind.compaction,
  'Conversation compacted',
  compaction: CompactionNote(auto: false),
);
const _automatic = NoticeItem(
  NoticeKind.compaction,
  'Conversation compacted',
  compaction: CompactionNote(
    auto: true,
    before: 50000,
    after: 19000,
    window: 100000,
  ),
);
const _early = NoticeItem(
  NoticeKind.compaction,
  'Conversation compacted early',
  compaction: CompactionNote(
    auto: true,
    tooLong: true,
    before: 220900,
    after: 18400,
    window: 400000,
  ),
);

Widget _wrap(Widget child, {String? fontFamily, Locale? locale}) {
  final theme = buildAppTheme();
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme.copyWith(
      textTheme: theme.textTheme.apply(fontFamily: fontFamily),
    ),
    home: Scaffold(backgroundColor: AppColors.conversationSurface, body: child),
  );
}

void _expectCentered(
  WidgetTester tester,
  double width, {
  IconData icon = Icons.compress_rounded,
}) {
  final row = tester.getRect(find.byType(NoticeRow));
  final dividers = find.byType(Divider);
  expect(dividers, findsNWidgets(2));
  final left = tester.getRect(dividers.first);
  final right = tester.getRect(dividers.last);
  final iconRect = tester.getRect(find.byIcon(icon));
  final text = tester.getRect(find.byType(Text));
  expect(row.width, width);
  expect(left.left, closeTo(row.left, 0.5));
  expect(right.right, closeTo(row.right, 0.5));
  expect(left.width, closeTo(right.width, 0.5));
  expect(left.width, greaterThan(0));
  expect((iconRect.left + text.right) / 2, closeTo(row.center.dx, 0.5));
}

void main() {
  testWidgets('short compaction label is centered between equal rules', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(width: 600, child: NoticeRow(item: _manual)),
        ),
      ),
    );
    _expectCentered(tester, 600);
  });

  testWidgets('long compaction label wraps without shifting the rules', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(width: 250, child: NoticeRow(item: _early)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final label = find.byType(Text);
    expect(tester.getSize(label).height, greaterThan(24));
    expect(tester.widget<Text>(label).textAlign, TextAlign.center);
    _expectCentered(tester, 250);
  });

  testWidgets('account-switch divider shows the localized masked account', (
    tester,
  ) async {
    const item = NoticeItem(
      NoticeKind.accountSwitch,
      'Antigravity ACP account switched to al***th@gmail.com',
      accountSwitch: AccountSwitchNote(
        target: 'Antigravity ACP',
        account: 'al***th@gmail.com',
      ),
    );
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(width: 600, child: NoticeRow(item: item)),
        ),
        locale: const Locale('en'),
      ),
    );
    _expectCentered(tester, 600, icon: Icons.swap_horiz_rounded);
    expect(
      find.text('Antigravity ACP account switched to al***th@gmail.com'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.swap_horiz_rounded), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(width: 600, child: NoticeRow(item: item)),
        ),
        locale: const Locale('zh'),
      ),
    );
    expect(
      find.text('Antigravity ACP 账号已切换为 al***th@gmail.com'),
      findsOneWidget,
    );

    const unknown = NoticeItem(
      NoticeKind.accountSwitch,
      'Antigravity ACP account switched',
      accountSwitch: AccountSwitchNote(target: 'Antigravity ACP'),
    );
    await tester.pumpWidget(
      _wrap(
        const Center(
          child: SizedBox(width: 600, child: NoticeRow(item: unknown)),
        ),
        locale: const Locale('en'),
      ),
    );
    expect(find.text('Antigravity ACP account switched'), findsOneWidget);
  });

  final out = Platform.environment['SHOTS'];
  testWidgets('render compaction divider screenshot', (tester) async {
    final font = await tester.runAsync(() async {
      const family = 'CompactionShot';
      final font = File(
        Platform.isWindows
            ? '${Platform.environment['SystemRoot'] ?? 'C:/Windows'}/Fonts/segoeui.ttf'
            : '/System/Library/Fonts/Supplemental/Arial.ttf',
      );
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
      if (!font.existsSync()) return null;
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(await font.readAsBytes())));
      await loader.load();
      return family;
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      _wrap(
        Center(
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: AppColors.conversationSurface,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 600, child: NoticeRow(item: _manual)),
                    SizedBox(height: 28),
                    SizedBox(width: 600, child: NoticeRow(item: _automatic)),
                    SizedBox(height: 28),
                    SizedBox(width: 250, child: NoticeRow(item: _early)),
                  ],
                ),
              ),
            ),
          ),
        ),
        fontFamily: font,
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final layer = boundary.debugLayer! as OffsetLayer;
      final image = await layer.toImage(
        Offset.zero & boundary.size,
        pixelRatio: 2,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File('$out/compaction-divider.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }, skip: out == null);
}
