import 'dart:ui' as ui;

import 'package:baocode/icons/brand_logos.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (mode, foreground, background) in [
    ('light', const Color(0xff202124), const Color(0xfffafafa)),
    ('dark', const Color(0xffefefef), const Color(0xff18181b)),
  ]) {
    testWidgets('the 16 px Nexus mark renders in $mode mode', (tester) async {
      const loader = SvgAssetLoader(NexusLogo.asset);
      await tester.runAsync(() => loader.loadBytes(null));
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            child: ColoredBox(
              color: background,
              child: IconTheme(
                data: IconThemeData(color: foreground),
                child: const NexusLogo(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).last,
      );
      final image = boundary.toImageSync();
      addTearDown(image.dispose);
      expect((image.width, image.height), (16, 16));
      final pixels = (await tester.runAsync(
        () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      int pixel(int x, int y) => pixels.getUint32((y * 16 + x) * 4);
      int rgba(Color color) => (color.toARGB32() << 8 & 0xffffffff) | 0xff;
      expect(pixel(0, 0), rgba(background));
      expect(pixel(8, 8), rgba(foreground));
      final inkCount = [
        for (var y = 0; y < 16; y++)
          for (var x = 0; x < 16; x++) pixel(x, y),
      ].where((value) => value == rgba(foreground)).length;
      expect(inkCount, greaterThan(12));
    });
  }
}
