import 'dart:math' as math;
import 'dart:ui';

import 'stary_data.dart';

/// Screen positions in the editor only. A star's saved coordinates are
/// independent of other stars, screen insets and the available touch area.
class StarLayout {
  StarLayout._(this.points, this.hitSize);

  final Map<SkyStar, Offset> points;
  final double hitSize;

  factory StarLayout.project(List<SkyStar> stars, Size size, Rect area) {
    if (stars.isEmpty || area.isEmpty) return StarLayout._({}, 44);
    // Leave some spare cells so clusters spread locally in a crowded sky.
    var spacing = math.min(
      46.0,
      math.sqrt(area.width * area.height / stars.length) * .86,
    );
    int columns, rows;
    do {
      columns = math.max(1, (area.width / spacing).floor());
      rows = math.max(1, (area.height / spacing).floor());
      if (columns * rows >= stars.length) break;
      spacing *= .96;
    } while (true);

    final cellW = area.width / columns, cellH = area.height / rows;
    final diameter = math.min(spacing, math.min(cellW, cellH));
    final slots = <int, SkyStar>{};
    final overflow = <(SkyStar, int, int)>[];
    Offset original(SkyStar star) =>
        Offset(star.x * size.width, star.y * size.height);
    Offset center(int i) => Offset(
      area.left + (i % columns + .5) * cellW,
      area.top + (i ~/ columns + .5) * cellH,
    );

    // Reserve the stars' own cells first. An overlapping group may then
    // borrow nearby free cells without pushing the rest of the sky aside.
    for (final star in stars) {
      final p = original(star);
      final x = ((p.dx - area.left) / cellW).floor().clamp(0, columns - 1);
      final y = ((p.dy - area.top) / cellH).floor().clamp(0, rows - 1);
      final key = x + y * columns;
      if (slots.containsKey(key)) {
        overflow.add((star, x, y));
      } else {
        slots[key] = star;
      }
    }
    for (final (star, x, y) in overflow) {
      int? free;
      final anchor = original(star);
      var distance = double.infinity;
      for (var r = 1; free == null; r++) {
        void consider(int col, int row) {
          if (col < 0 || col >= columns || row < 0 || row >= rows) return;
          final key = col + row * columns;
          if (slots.containsKey(key)) return;
          final d = (center(key) - anchor).distanceSquared;
          if (d < distance) {
            distance = d;
            free = key;
          }
        }

        for (var i = -r; i <= r; i++) {
          consider(x + i, y - r);
          consider(x + i, y + r);
          if (i.abs() < r) {
            consider(x - r, y + i);
            consider(x + r, y + i);
          }
        }
      }
      slots[free!] = star;
    }

    // Relax each marker back toward its exact position where neighbors allow.
    final positions = <SkyStar, Offset>{};
    for (final entry in slots.entries) {
      final col = entry.key % columns, row = entry.key ~/ columns;
      bool taken(int x, int y) =>
          x >= 0 && x < columns && slots.containsKey(y * columns + x);
      bool side(int x) =>
          taken(x, row - 1) || taken(x, row) || taken(x, row + 1);
      final c = center(entry.key);
      final p = original(entry.value);
      final half = diameter / 2;
      final dx = (cellW - diameter) / 2, dy = (cellH - diameter) / 2;
      positions[entry.value] = Offset(
        p.dx.clamp(
          side(col - 1)
              ? c.dx - dx
              : math.max(area.left + half, c.dx - cellW / 2),
          side(col + 1)
              ? c.dx + dx
              : math.min(area.right - half, c.dx + cellW / 2),
        ),
        p.dy.clamp(
          taken(col, row - 1)
              ? c.dy - dy
              : math.max(area.top + half, c.dy - cellH / 2),
          taken(col, row + 1)
              ? c.dy + dy
              : math.min(area.bottom - half, c.dy + cellH / 2),
        ),
      );
    }
    return StarLayout._(positions, diameter);
  }
}
