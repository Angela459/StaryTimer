import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_theme.dart';

enum SkyIcon {
  cloud,
  eye,
  scroll,
  orbit,
  mountains,
  brush,
  stars,
  arrange,
  hourglass,
  sundial,
  back,
  upload,
  download,
  update,
  add,
}

class SkyGlyph extends StatelessWidget {
  const SkyGlyph(this.icon, {super.key, this.size = 30});

  final SkyIcon icon;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _Enamel(icon)),
  );
}

// Shared unit silhouette for the orbit, gilded controls and earned stars.
final _ray = Path()
  ..moveTo(0, -1)
  ..quadraticBezierTo(.08, -.08, .88, 0)
  ..quadraticBezierTo(.08, .08, 0, 1)
  ..quadraticBezierTo(-.08, .08, -.88, 0)
  ..quadraticBezierTo(-.08, -.08, 0, -1)
  ..close();

void drawGlint(Canvas canvas, Offset center, double radius, Color color) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radius);
  canvas.drawPath(_ray, Paint()..color = color);
  canvas.restore();
}

final _halo = Paint()
  ..shader = const RadialGradient(
    colors: [
      Color(0xE6FFF6CB),
      Color(0x64FFC46D),
      Color(0x20FFB34F),
      Color(0x00FFB34F),
    ],
    stops: [0, .22, .52, 1],
  ).createShader(Rect.fromCircle(center: Offset.zero, radius: 2.45));
final _goldLeaf = Paint()
  ..shader = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFF1B6),
      Color(0xFFFFBA54),
      Color(0xFFFFE7A2),
      Color(0xFFF6A641),
    ],
  ).createShader(const Rect.fromLTRB(-.7, -.7, .7, .7));
final _light = Paint()..color = const Color(0xFFFFFCE9);

/// Draw in the local coordinate space of a star with unit radius.
/// The ivory core leaves a fine edge of gold all the way to the four tips.
void drawFocusStar(Canvas canvas) {
  canvas.drawCircle(Offset.zero, 2.45, _halo);
  canvas.drawPath(_ray, _goldLeaf);
  canvas.save();
  canvas.scale(.81);
  canvas.drawPath(_ray, _light);
  canvas.restore();
}

// Each illustration sits on the same 36-unit grid, with a fine gold rim
// and a second, thinner stroke for the details inside the enamel.
class _Enamel extends CustomPainter {
  const _Enamel(this.icon);
  final SkyIcon icon;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36);
    final pen = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fine = Paint()
      ..color = moonlight
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05;
    final enamel = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF40ACAC), Color(0xFF105567), Color(0xFF092548)],
      ).createShader(const Rect.fromLTWH(4, 6, 26, 24));
    void inlay(Path p) {
      canvas.drawShadow(p, midnight, 3, false);
      canvas.drawPath(p, enamel);
      canvas.drawPath(p, pen);
    }

    void star(double x, double y, double r) =>
        drawGlint(canvas, Offset(x, y), r, gold);

    switch (icon) {
      case SkyIcon.cloud:
        inlay(
          Path()
            ..moveTo(3, 24)
            ..cubicTo(6, 24, 8, 23, 9, 20)
            ..cubicTo(3, 20, 4, 12, 10, 13)
            ..cubicTo(12, 4, 25, 5, 25, 14)
            ..cubicTo(34, 11, 36, 24, 27, 24)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(14, 19)
            ..cubicTo(22, 23, 25, 10, 17, 12)
            ..cubicTo(13, 13, 16, 17, 18, 15)
            ..moveTo(22, 24)
            ..quadraticBezierTo(29, 23, 27, 19),
          fine,
        );
        canvas.drawLine(const Offset(9, 28), const Offset(22, 28), fine);
        star(29, 7, 4.5);
      case SkyIcon.eye:
        inlay(
          Path()
            ..moveTo(2, 19)
            ..quadraticBezierTo(18, -1, 34, 19)
            ..quadraticBezierTo(18, 39, 2, 19)
            ..close(),
        );
        star(18, 19, 8.5);
        canvas.drawPath(
          Path()
            ..moveTo(9, 10)
            ..lineTo(7, 7)
            ..moveTo(18, 7)
            ..lineTo(18, 3)
            ..moveTo(27, 10)
            ..lineTo(29, 7),
          pen,
        );
      case SkyIcon.scroll:
        inlay(
          Path()
            ..moveTo(10, 5)
            ..lineTo(28, 5)
            ..quadraticBezierTo(25, 5, 25, 10)
            ..lineTo(25, 26)
            ..quadraticBezierTo(25, 31, 20, 31)
            ..lineTo(7, 31)
            ..quadraticBezierTo(4, 31, 4, 25)
            ..lineTo(7, 25)
            ..lineTo(7, 9)
            ..quadraticBezierTo(7, 5, 10, 5)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(28, 5)
            ..quadraticBezierTo(32, 5, 32, 11)
            ..lineTo(25, 11),
          pen,
        );
        canvas.drawPath(
          Path()
            ..moveTo(7, 25)
            ..lineTo(17, 25)
            ..quadraticBezierTo(17, 30, 21, 31)
            ..moveTo(12, 12)
            ..lineTo(19, 12)
            ..moveTo(12, 17)
            ..lineTo(16, 17),
          fine,
        );
        star(22, 20, 5);
      case SkyIcon.orbit:
        const c = Offset(18, 18);
        canvas.drawCircle(c, 11.4, enamel);
        canvas.drawCircle(c, 11.4, pen);
        canvas.save();
        canvas.translate(18, 18);
        canvas.rotate(-.53);
        final orbit = Rect.fromCenter(
          center: Offset.zero,
          width: 36,
          height: 11,
        );
        canvas.drawArc(orbit, -.9, math.pi + 1.8, false, pen);
        canvas.drawLine(const Offset(-8, 14), const Offset(1, 14), fine);
        canvas.restore();
        star(15, 14.5, 6);
        star(28, 6, 4);
      case SkyIcon.mountains:
        canvas.drawCircle(const Offset(23, 12), 5.5, Paint()..color = gold);
        canvas.drawArc(
          const Rect.fromLTWH(4, 3, 28, 28),
          3.35,
          2.9,
          false,
          fine,
        );
        inlay(
          Path()
            ..moveTo(2, 25)
            ..quadraticBezierTo(6, 24, 10, 16)
            ..quadraticBezierTo(12, 11, 14, 14)
            ..lineTo(20, 21)
            ..quadraticBezierTo(25, 14, 27, 19)
            ..quadraticBezierTo(31, 25, 34, 25)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(11, 25)
            ..quadraticBezierTo(18, 24, 20, 21)
            ..moveTo(7, 29)
            ..lineTo(25, 29)
            ..moveTo(14, 32)
            ..lineTo(22, 32),
          fine,
        );
        star(11, 8, 3.5);
      case SkyIcon.brush:
        inlay(
          Path()
            ..moveTo(12, 21)
            ..lineTo(27, 3)
            ..quadraticBezierTo(31, 0, 31, 5)
            ..lineTo(17, 24)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(12, 21)
            ..cubicTo(6, 21, 10, 28, 4, 31)
            ..quadraticBezierTo(17, 33, 17, 24)
            ..close(),
          Paint()..color = gold,
        );
        canvas.drawLine(const Offset(17, 16), const Offset(21, 19), fine);
        canvas.drawLine(const Offset(19, 31), const Offset(31, 31), pen);
      case SkyIcon.stars:
        star(14, 19, 15);
        star(27, 8, 7);
        star(27, 28, 4.5);
      case SkyIcon.arrange:
        for (final x in [8.0, 28.0]) {
          star(x, 8, 6);
          star(x, 28, 6);
        }
        canvas.drawCircle(const Offset(18, 18), 8, enamel);
        star(18, 18, 8);
      case SkyIcon.sundial:
        const c = Offset(18, 19);
        canvas.drawCircle(c, 12, enamel);
        canvas.drawCircle(c, 12, pen);
        canvas.drawLine(c, const Offset(23, 12), pen);
        canvas.drawLine(const Offset(15, 3), const Offset(21, 3), pen);
        star(18, 19, 5.5);
      case SkyIcon.hourglass:
        inlay(
          Path()
            ..moveTo(9, 5)
            ..lineTo(27, 5)
            ..cubicTo(27, 16, 21, 15, 20, 18)
            ..cubicTo(21, 21, 27, 20, 27, 31)
            ..lineTo(9, 31)
            ..cubicTo(9, 20, 15, 21, 16, 18)
            ..cubicTo(15, 15, 9, 16, 9, 5),
        );
        canvas.drawLine(const Offset(7, 5), const Offset(29, 5), pen);
        canvas.drawLine(const Offset(7, 31), const Offset(29, 31), pen);
        star(18, 25, 5);
        canvas.drawLine(const Offset(13, 11), const Offset(23, 11), fine);
      case SkyIcon.upload:
      case SkyIcon.download:
        inlay(
          Path()
            ..moveTo(4, 21)
            ..lineTo(10, 25)
            ..lineTo(26, 25)
            ..lineTo(32, 21)
            ..lineTo(29, 30)
            ..lineTo(7, 30)
            ..close(),
        );
        final up = icon == SkyIcon.upload;
        final head = up ? 5.0 : 21.0;
        final wing = head + (up ? 7 : -7);
        canvas.drawPath(
          Path()
            ..moveTo(11, wing)
            ..lineTo(18, head)
            ..lineTo(25, wing)
            ..moveTo(18, 5)
            ..lineTo(18, 21),
          pen..strokeWidth = 2,
        );
        star(29, 7, 4);
      case SkyIcon.update:
        const ring = Rect.fromLTWH(5, 5, 26, 26);
        canvas.drawCircle(const Offset(18, 18), 10, enamel);
        for (var i = 0; i < 2; i++) {
          canvas.drawArc(ring, .21, 2.54, false, pen);
          canvas.drawPath(
            Path()
              ..moveTo(6, 29)
              ..lineTo(6, 23)
              ..lineTo(12, 24),
            pen,
          );
          canvas.translate(36, 36);
          canvas.rotate(math.pi);
        }
        star(18, 18, 8);
      case SkyIcon.add:
        canvas.drawCircle(const Offset(18, 18), 13, enamel);
        canvas.drawArc(const Rect.fromLTWH(5, 5, 26, 26), -.4, 5.5, false, pen);
        canvas.drawPath(
          Path()
            ..moveTo(11, 18)
            ..lineTo(25, 18)
            ..moveTo(18, 11)
            ..lineTo(18, 25),
          pen..strokeWidth = 2,
        );
        star(27, 7, 5.5);
      case SkyIcon.back:
        canvas.drawPath(
          Path()
            ..moveTo(14, 8)
            ..lineTo(4, 18)
            ..lineTo(14, 28)
            ..moveTo(4, 18)
            ..lineTo(24, 18),
          pen..strokeWidth = 2,
        );
        star(29, 18, 4.5);
    }
  }

  @override
  bool shouldRepaint(_Enamel old) => old.icon != icon;
}
