import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_glyphs.dart';
import 'sky_theme.dart';

Offset growingStarPosition(Size size) =>
    Offset(size.width * .72, size.height * .185);

Rect moonBounds(Size viewport) {
  final width = math.min(510.0, viewport.width);
  final height = math.max(540.0, viewport.height);
  final diameter = math.min(width * .32, height * .165);
  return Rect.fromCenter(
    center: Offset(viewport.width / 2, height * .235),
    width: diameter,
    height: diameter,
  );
}

// Center of the pearl in the transparent moon artwork.
Offset moonHeart(Rect moon) =>
    moon.topLeft + Offset(moon.width * .61, moon.height * .355);

Duration motionDuration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

/// Let the old lettering clear before the next label appears.
class SkySwitcher extends StatelessWidget {
  const SkySwitcher({super.key, required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child ?? const SizedBox.shrink();
    }
    const total = 240;
    const fadeOut = 90;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: total),
      reverseDuration: const Duration(milliseconds: fadeOut),
      switchInCurve: const Interval(
        fadeOut / total,
        1,
        curve: Curves.easeOutCubic,
      ),
      switchOutCurve: Curves.easeInQuad,
      child: child,
    );
  }
}

/// Leave the sky in place while the controls come into view.
class SkyReveal extends StatelessWidget {
  const SkyReveal({super.key, required this.child, this.order = 0});

  final Widget child;
  final int order;

  @override
  Widget build(BuildContext context) {
    if (order > 4 || MediaQuery.disableAnimationsOf(context)) return child;
    final delay = 48 * order;
    final total = 300 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      duration: Duration(milliseconds: total),
      builder: (context, value, content) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - value)),
          transformHitTests: false,
          child: content,
        ),
      ),
      child: child,
    );
  }
}

/// A single earned star. Only its displayed position changes during flight.
/// The saved position and the task record are final before the first frame.
class StarFlight {
  StarFlight(this.start, this.end, Size sky) {
    final distance = (end - start).distance;
    final lift = math.min(64.0, 18 + distance * .16);
    final side = end.dx < sky.width / 2 ? -1 : 1;
    final edge = side == -1 ? 0.0 : sky.width;
    final bend = math.min(distance * .85, (edge - start.dx).abs());
    first = Offset(
      start.dx + side * bend,
      math.max(18, math.min(start.dy, end.dy) - lift),
    );
    last = Offset(
      end.dx + (edge - end.dx) * math.min(1.0, distance / sky.width),
      end.dy - lift * .65,
    );
  }

  final Offset start, end;
  late final Offset first, last;

  Offset _point(double t) {
    final u = 1 - t;
    return start * (u * u * u) +
        first * (3 * u * u * t) +
        last * (3 * u * t * t) +
        end * (t * t * t);
  }

  // The trailing sparks follow the same curve, with a gradually widening spread.
  (Offset, double) paint(Canvas canvas, double time) {
    const landing = .64;
    final travel = Curves.easeInOutSine.transform((time / landing).clamp(0, 1));
    final point = _point(travel);
    final paint = Paint()..strokeCap = StrokeCap.round;
    var previous = point;
    for (var i = 1; i <= 22; i++) {
      final past = time - i * .007;
      if (past <= 0) break;
      if (past >= landing) continue;
      final next = _point(Curves.easeInOutSine.transform(past / landing));
      final weight = 1 - i / 23;
      canvas.drawLine(
        previous,
        next,
        paint
          ..strokeWidth = .4 + 2 * weight
          ..color = gold.withValues(alpha: .78 * weight),
      );
      if (i.isEven) {
        final scatter = Offset.fromDirection(i * 2.4, i * .43);
        canvas.drawCircle(
          next + scatter,
          .5 + weight,
          paint..color = moonlight.withValues(alpha: weight),
        );
      }
      previous = next;
    }
    if (time < landing) {
      drawGlint(canvas, point, 10, moonlight);
      return (point, 1.25);
    }

    final t = (time - landing) / (1 - landing);
    final wave = Curves.easeOutCubic.transform(t);
    final fade = 1 - t;
    for (var i = 0; i < 10; i++) {
      final sparkle =
          end +
          Offset.fromDirection(
            i * math.pi / 5 + .2,
            6 + (19 + i % 3 * 5) * wave,
          );
      final color = (i.isEven ? gold : moonlight).withValues(alpha: fade);
      if (i.isEven) {
        drawGlint(canvas, sparkle, 3.6 * fade, color);
      } else {
        canvas.drawCircle(sparkle, 1.1 * fade, paint..color = color);
      }
    }
    return (end, 1 + .25 * fade + .8 * math.sin(math.pi * wave));
  }
}
