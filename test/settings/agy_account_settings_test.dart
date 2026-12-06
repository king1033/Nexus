import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:baocode/kernel/antigravity/agy_runtime.dart';
import 'package:baocode/l10n/l10n.dart';
import 'package:baocode/settings/pages/agy_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bao_remote/acp.dart' show AgyQuotaGroup, AgyQuotaBucket;

import '../kernel/agy_transport_test.dart' show FakeAgent, FakeRuntime;

class _Catalog extends FakeRuntime {
  _Catalog() : super(() => FakeAgent((_, _, _) async => {}));

  final calls = <bool>[];
  String? account = 'fixture@example.test';
  AgyQuota? _quota;

  @override
  AgyQuota? get cachedQuota => _quota;

  @override
  Future<AgyQuota> quota({bool refresh = false}) async =>
      _quota = const AgyQuota([
        AgyQuotaGroup('Fixture quota', [
          AgyQuotaBucket(
            id: 'weekly',
            window: 'weekly',
            remainingFraction: 0.75,
          ),
        ]),
      ]);

  @override
  String? get signedInAccount => account;

  @override
  Future<List<AgyModel>> models({bool refresh = false}) async {
    calls.add(refresh);
    if (refresh) account = null;
    return const [AgyModel('fixture', 'Fixture')];
  }
}

void main() {
  testWidgets(
    'ACP settings shows the account and can refresh the model catalog',
    (tester) async {
      final runtime = _Catalog();
      final snapshot =
          Platform.environment['NEXUS_TEST_ACP_ACCOUNT_SCREENSHOT'];
      const preview = ValueKey('account-settings');
      if (snapshot != null) {
        await tester.runAsync(() async {
          final font = FontLoader('SettingsPreview')
            ..addFont(
              File(r'C:\Windows\Fonts\segoeui.ttf')
                  .readAsBytes()
                  .then(ByteData.sublistView),
            );
          await font.load();
        });
      }
      final theme = ThemeData.dark();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          theme: snapshot == null
              ? theme
              : theme.copyWith(
                  textTheme: theme.textTheme.apply(
                    fontFamily: 'SettingsPreview',
                  ),
                ),
          home: Scaffold(
            body: RepaintBoundary(
              key: preview,
              child: SingleChildScrollView(
                child: AgySettingsGroup(runtime: runtime, onModels: (_) {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(runtime.calls, [false]);
      expect(find.text('fixture@example.test'), findsOneWidget);
      await tester.tap(find.text('ACP Quota'));
      await tester.pumpAndSettle();
      expect(find.text('Weekly · 75% remaining'), findsOneWidget);
      if (snapshot != null) {
        final layer = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(preview),
        );
        await tester.runAsync(() async {
          final image = await layer.toImage();
          final data = await image.toByteData(format: ImageByteFormat.png);
          File(snapshot).writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.text('Refresh'));
      await tester.pumpAndSettle();
      expect(runtime.calls, [false, true]);
      expect(find.text('fixture@example.test'), findsNothing);
    },
  );
}
