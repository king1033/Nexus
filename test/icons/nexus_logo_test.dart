import 'dart:ui' as ui;

import 'package:baocode/chat/widgets/bao_wordmark.dart';
import 'package:baocode/icons/brand_logos.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

const _markColors = [Color(0xfff5faf7), Color(0xff5ef0b2), Color(0xff102720)];

void main() {
  for (final (mode, brightness, background, lettering) in [
    ('light', Brightness.light, Color(0xfffafafa), Color(0xff122923)),
    ('dark', Brightness.dark, Color(0xff18181b), Color(0xfff5faf7)),
  ]) {
    testWidgets('the 16 px Nexus mark keeps its brand colors in $mode mode', (
      tester,
    ) async {
      const loader = SvgAssetLoader(NexusLogo.asset);
      await tester.runAsync(() => loader.loadBytes(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: Center(
            child: RepaintBoundary(
              child: ColoredBox(color: background, child: const NexusLogo()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(NexusLogo)), const Size(16, 16));
      final colors = await _pixels(tester);
      expect(colors, contains(_rgba(background)));
      for (final brandColor in _markColors) {
        expect(colors, contains(_rgba(brandColor)));
      }
    });

    for (final (variant, widget) in [
      ('wordmark', const NexusWordmark()),
      ('logo', const NexusWordmark.withIcon()),
    ]) {
      testWidgets('the Nexus $variant uses the $mode theme asset', (
        tester,
      ) async {
        final loader = SvgAssetLoader('docs/branding/nexus-$variant-$mode.svg');
        await tester.runAsync(() => loader.loadBytes(null));
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Center(child: RepaintBoundary(child: widget)),
          ),
        );
        await tester.pumpAndSettle();
        final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
        expect(svg.bytesLoader, loader);
        expect(svg.semanticsLabel, 'Nexus');
        final pixels = await _pixels(tester);
        expect(pixels, containsAll([0, _rgba(lettering)]));
        if (variant == 'logo') {
          expect(pixels, contains(_rgba(_markColors[1])));
        }
      });
    }
  }
}

int _rgba(Color color) => (color.toARGB32() << 8 & 0xffffffff) | 0xff;

Future<Set<int>> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).last,
  );
  final image = boundary.toImageSync();
  addTearDown(image.dispose);
  final pixels = (await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  ))!;
  return {
    for (var i = 0; i < pixels.lengthInBytes; i += 4) pixels.getUint32(i),
  };
}
