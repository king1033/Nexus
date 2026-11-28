import 'package:flutter/material.dart';

import '../../icons/brand_logos.dart' show NexusLogo;

/// Nexus's shared mark beside its pixel lettering.
class NexusWordmark extends StatelessWidget {
  const NexusWordmark({super.key, required this.color, this.cell = 2});

  final Color color;

  /// One dot of the grid, in logical pixels.
  final double cell;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Nexus',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NexusLogo(size: 8 * cell, color: color),
          SizedBox(width: 4 * cell),
          CustomPaint(
            size: _WordmarkPainter.sizeFor(cell),
            painter: _WordmarkPainter(color: color, cell: cell),
          ),
        ],
      ),
    );
  }
}

class _WordmarkPainter extends CustomPainter {
  _WordmarkPainter({required this.color, required this.cell});

  final Color color;
  final double cell;

  /// 5 × 5 capitals, set wide as a small label rather than a title.
  static const _glyphs = {
    'N': ['#...#', '##..#', '#.#.#', '#..##', '#...#'],
    'E': ['#####', '#....', '####.', '#....', '#####'],
    'X': ['#...#', '.#.#.', '..#..', '.#.#.', '#...#'],
    'U': ['#...#', '#...#', '#...#', '#...#', '.###.'],
    'S': ['.####', '#....', '.###.', '....#', '####.'],
  };
  static const _word = 'NEXUS';
  static const _glyphW = 5, _glyphH = 5, _tracking = 2;

  static Size sizeFor(double cell) => Size(
    (_word.length * (_glyphW + _tracking) - _tracking) * cell,
    _glyphH * cell,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    void dots(List<String> rows, int col, int row) {
      for (var y = 0; y < rows.length; y++) {
        for (var x = 0; x < rows[y].length; x++) {
          if (rows[y][x] != '#') continue;
          canvas.drawRect(
            Rect.fromLTWH((col + x) * cell, (row + y) * cell, cell, cell),
            paint,
          );
        }
      }
    }

    var col = 0;
    for (final letter in _word.split('')) {
      dots(_glyphs[letter]!, col, 0);
      col += _glyphW + _tracking;
    }
  }

  @override
  bool shouldRepaint(_WordmarkPainter old) =>
      old.color != color || old.cell != cell;
}
