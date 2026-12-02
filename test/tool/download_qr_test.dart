import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/make_download_qr.dart';

void main() {
  group('download_qr', () {
    test('the codes in site/ are what the tool makes', () {
      final made = downloadQrSvgs();
      expect(
        made.keys,
        containsAll(['site/qr/android.svg', 'site/qr/ios.svg']),
      );
      for (final MapEntry(key: path, value: svg) in made.entries) {
        expect(
          File(path).readAsStringSync(),
          svg,
          reason: '$path: run dart run tool/make_download_qr.dart',
        );
      }
    });

    test(
      'Nexus download pages link to its releases and the BaoCode website',

      () {
        for (final page in ['site/download.html', 'site/zh/download.html']) {
          final html = File(page).readAsStringSync();
          expect(html, contains('Windows x64'), reason: page);
          expect(
            html,
            contains('https://github.com/king1033/Nexus/releases'),
            reason: page,
          );
          expect(
            html,
            contains(
              page.startsWith('site/zh/')
                  ? 'Nexus 暂不支持'
                  : 'Nexus does not support',
            ),
            reason: page,
          );
          expect(html, contains('href="https://baocode.dev/"'), reason: page);
          for (final MapEntry(key: os, value: target)
              in downloadQrTargets.entries) {
            expect(html, isNot(contains(target)), reason: page);
            expect(html, isNot(contains('qr/$os.svg')), reason: page);
          }
        }
      },
    );

    test('a code is a whole number of modules, quiet margin and all', () {
      // The viewBox is what the page scales; a stray fraction would blur it.
      final viewBox = RegExp(r'viewBox="0 0 (\d+) (\d+)"');
      for (final svg in downloadQrSvgs().values) {
        final match = viewBox.firstMatch(svg)!;
        final side = int.parse(match[1]!);
        expect(int.parse(match[2]!), side);
        expect((side - 8) % 4, 1, reason: 'a QR code is 4n+17 modules');
      }
    });
  });
}
