import 'dart:io';
import 'dart:ui' as ui;

import 'package:baocode/l10n/app_localizations.dart';
import 'package:baocode/usage/usage_capture.dart';
import 'package:baocode/usage/ui/usage_context.dart';
import 'package:baocode/usage/ui/usage_sections.dart';
import 'package:baocode/usage/usage_query.dart';
import 'package:baocode/usage/usage_record.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

UsageCall _call(
  DateTime at, {
  String provider = 'trae',
  String model = 'deepseek-v4.1-flash-max',
  int input = 20000,
  int cacheRead = 0,
  int cacheWrite = 0,
  bool? cacheReported,
}) => UsageCall(
  at: at,
  duration: const Duration(seconds: 1),
  status: 200,
  provider: provider,
  model: model,
  session: 's1',
  input: input,
  output: 100,
  cacheRead: cacheRead,
  cacheWrite: cacheWrite,
  cacheReported: cacheReported,
  context: const UsageContext(system: 5000, user: 15000),
);

Widget _app(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  theme: ThemeData(fontFamily: 'UsageTestFont'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Material(
    child: SizedBox(
      width: 900,
      height: 700,
      child: SingleChildScrollView(child: child),
    ),
  ),
);

void main() {
  test('persists explicit zeros and keeps missing fields out of the rate', () {
    final now = DateTime(2026, 11, 20, 10);
    final hit = _call(now, input: 50, cacheRead: 50);
    final miss = _call(now, input: 100, cacheReported: true);
    final absent = _call(now, input: 500, cacheReported: false);
    final old = _call(now, input: 100);
    final calls = [
      for (final call in [hit, miss, absent, old])
        UsageCall.fromJson(call.toJson())!.brief.withQuota(const {}, const {}),
    ];
    expect(calls.map((c) => c.cacheReported), [null, true, false, null]);
    final summary = UsageSummary.of(calls, const UsageFilter(), now: now);
    expect(summary.totals.cacheHitRate, closeTo(50 / 300, 1e-9));
    expect(summary.cacheHitRateOf(calls[1]), 0);
    expect(summary.cacheHitRateOf(calls[2]), isNull);
    expect(summary.cacheHitRateOf(calls[3]), 0);
  });

  test('proxy recognizes numeric cache reports only inside response usage', () {
    final packets = <String, (String, bool)>{
      'openaiChat': (
        'data: {"usage":{"prompt_tokens_details":{"cached_tokens":0}}}',
        true,
      ),
      'openaiResponses': (
        'data: {"response":{"usage":{"input_tokens_details":{"cached_tokens":0}}}}',
        true,
      ),
      'antigravity': (
        'data: {"response":{"usageMetadata":{"cachedContentTokenCount":0}}}',
        true,
      ),
      'absent': (
        '{"usage":{"prompt_tokens_details":{"cached_tokens":null}}}',
        false,
      ),
      'quoted': (
        '{"content":{"cached_tokens":0},"usage":{"prompt_tokens":20}}',
        false,
      ),
    };
    for (final entry in packets.entries) {
      final (packet, expected) = entry.value;
      final meter = UsageMeter(
        provider: 'model-host',
        model: 'model',
        protocol: entry.key,
        stream: false,
        info: const UsageRequestInfo(requestClass: UsageClass.main),
      );
      meter.upstreamLine(packet);
      meter.message({
        'usage': {'input_tokens': 20},
      });
      expect(meter.finish(200)!.cacheReported, expected, reason: entry.key);
    }
  });

  final shots = Platform.environment['PHASE2_USAGE_SHOTS'];
  testWidgets('Chinese cache report shows unreported and explicit zero', (
    tester,
  ) async {
    if (shots != null) {
      await tester.runAsync(() async {
        final file = File('${Platform.environment['WINDIR']}/Fonts/msyh.ttc');
        final bytes = await file.readAsBytes();
        await (FontLoader(
          'UsageTestFont',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      });
    }
    final now = DateTime(2026, 11, 20, 10);
    final key = GlobalKey();
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: key,
          child: Column(
            children: [
              for (final reported in [false, true])
                UsageOverview(
                  summary: UsageSummary.of(
                    [_call(now, cacheReported: reported)],
                    const UsageFilter(),
                    now: now,
                  ),
                ),
            ],
          ),
        ),
        locale: const Locale('zh'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('总 token'), findsNWidgets(2));
    expect(find.text('未报告'), findsOneWidget);
    expect(find.text('0.0%'), findsOneWidget);
    if (shots != null) {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await (boundary.debugLayer! as OffsetLayer).toImage(
          Offset.zero & boundary.size,
        );
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$shots/usage-cache-zh.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  testWidgets(
    'overview and context header show dash when cache is not reported',
    (tester) async {
      final now = DateTime(2026, 11, 20, 10);
      final calls = [_call(now), _call(now.add(const Duration(minutes: 1)))];
      final summary = UsageSummary.of(calls, const UsageFilter(), now: now);

      await tester.pumpWidget(
        _app(
          Column(
            children: [
              UsageOverview(summary: summary),
              UsageContextSection(summary: summary),
            ],
          ),
        ),
      );

      expect(find.text('Cache hit rate'), findsOneWidget);
      expect(find.text('Not reported'), findsOneWidget);
      expect(find.text('0.0%'), findsNothing);
      expect(find.textContaining('— cached'), findsOneWidget);
      expect(find.textContaining('0% cached'), findsNothing);
    },
  );

  testWidgets(
    'overview and context header show 0% when cache write is reported',
    (tester) async {
      final now = DateTime(2026, 11, 20, 10);
      final calls = [
        _call(
          now,
          provider: 'anthropic',
          model: 'claude-sonnet',
          input: 100,
          cacheWrite: 19900,
        ),
      ];
      final summary = UsageSummary.of(calls, const UsageFilter(), now: now);

      await tester.pumpWidget(
        _app(
          Column(
            children: [
              UsageOverview(summary: summary),
              UsageContextSection(summary: summary),
            ],
          ),
        ),
      );

      expect(find.text('Cache hit rate'), findsOneWidget);
      expect(find.text('0.0%'), findsOneWidget);
      expect(find.text('Not reported'), findsNothing);
      expect(find.textContaining('0% cached'), findsOneWidget);
    },
  );
}
