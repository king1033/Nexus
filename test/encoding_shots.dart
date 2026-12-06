import 'dart:io';
import 'dart:ui' as ui;

import 'package:baocode/theme/codicons.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _directory = Platform.environment['ENCODING_SHOTS'];

Future<void> loadEncodingShotFonts(
  WidgetTester tester, {
  Map<String, String> windowsFonts = const {},
}) async {
  if (_directory == null || !Platform.isWindows) return;
  await tester.runAsync(() async {
    final base = Platform.environment['SystemRoot'] ?? 'C:/Windows';
    final bytes = ByteData.sublistView(
      await File('$base/Fonts/segoeui.ttf').readAsBytes(),
    );
    for (final family in ['Ahem', 'Roboto', 'Segoe UI']) {
      await (FontLoader(family)..addFont(Future.value(bytes))).load();
    }
    for (final MapEntry(key: family, value: filename) in windowsFonts.entries) {
      final font = File('$base/Fonts/$filename');
      if (!await font.exists()) continue;
      final data = ByteData.sublistView(await font.readAsBytes());
      await (FontLoader(family)..addFont(Future.value(data))).load();
    }
    final icons = await File('assets/codicons/codicon.ttf').readAsBytes();
    await (FontLoader(
      Codicons.fontFamily,
    )..addFont(Future.value(ByteData.sublistView(icons)))).load();
  });
}

Future<void> encodingShot(
  WidgetTester tester,
  String name, {
  ui.Rect? region,
}) async {
  final dir = _directory;
  if (dir == null) return;
  final view = tester.binding.renderViews.single;
  await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      region ?? view.paintBounds,
    );
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    await (File(
      '$dir/$name.png',
    )..parent.createSync(recursive: true)).writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    image.dispose();
  });
}
