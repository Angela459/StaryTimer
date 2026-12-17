import 'dart:math' as math;
import 'dart:ui';

import 'sky_motion.dart';

/// Positions for an explicit sort only, normalized against the whole sky.
/// Keeping the seed stable makes a second sort predictable on the same screen.
List<Offset> arrangedPositions(int count, Size size, Rect safe) {
  if (count == 0 || size.isEmpty || safe.isEmpty) return [];
  final side = math.min(26.0, safe.width * .1);
  final sky = Rect.fromLTRB(
    safe.left + side,
    safe.top + math.min(98.0, safe.height * .24),
    safe.right - side,
    safe.bottom - math.min(86.0, safe.height * .22),
  );
  final w = math.min(510.0, safe.width);
  final h = math.max(540.0, safe.height);
  Rect band(double y, double width, double height) => Rect.fromCenter(
    center: Offset(safe.center.dx, safe.top + y * h),
    width: width,
    height: height,
  );
  final moon = moonBounds(safe.size).shift(safe.topLeft);
  final clock = band(.462, w * .755, math.min(w * .185, h * .09)).inflate(7);
  final button = band(.658, math.min(280.0, w * .64), 56).inflate(6);
  final captions = [
    band(.386, w * .54, 45),
    band(.54, w * .52, 46),
    band(.58, w * .50, 30),
    band(.658 + 60 / h, w * .32, 38),
  ];

  // Fill the largest remaining gap. Limit the score near the edges and
  // on the timer so a sparse sky doesn't just fill the four corners.
  final random = math.Random(459);
  final spacing = math.sqrt(sky.width * sky.height / count);
  final candidates = List.generate(
    2048,
    (_) => Offset(
      sky.left + random.nextDouble() * sky.width,
      sky.top + random.nextDouble() * sky.height,
    ),
  );
  final scores = candidates.map((p) {
    final edge = math.min(
      math.min(p.dx - sky.left, sky.right - p.dx),
      math.min(p.dy - sky.top, sky.bottom - p.dy),
    );
    var limit = math.min(spacing, math.max(36.0, spacing * .62) + edge);
    if (clock.contains(p) ||
        button.contains(p) ||
        (p - moon.center).distance < moon.width / 2 + 6) {
      limit = math.min(limit, 16.0);
    } else if (captions.any((rect) => rect.contains(p))) {
      limit = math.min(limit, 36.0);
    }
    return limit * limit;
  }).toList();

  final positions = <Offset>[];
  for (var n = 0; n < count; n++) {
    var best = 0;
    for (var i = 1; i < scores.length; i++) {
      if (scores[i] > scores[best]) best = i;
    }
    final p = candidates[best];
    positions.add(Offset(p.dx / size.width, p.dy / size.height));
    for (var i = 0; i < scores.length; i++) {
      scores[i] = math.min(scores[i], (p - candidates[i]).distanceSquared);
    }
  }
  return positions;
}
