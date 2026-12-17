import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'sky_glyphs.dart';
import 'sky_motion.dart';
import 'sky_theme.dart';
import 'stary_data.dart';

Widget skyImage(
  Uint8List? bytes, {
  BoxFit fit = BoxFit.fill,
  Alignment defaultAlignment = Alignment.center,
  int? cacheWidth,
}) {
  Widget defaultImage() => Image.asset(
    'assets/qingjin.png',
    fit: fit,
    alignment: defaultAlignment,
    excludeFromSemantics: true,
  );
  if (bytes == null) return defaultImage();
  return Image.memory(
    bytes,
    fit: fit,
    cacheWidth: cacheWidth,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => defaultImage(),
  );
}

class SkyBackdrop extends StatelessWidget {
  const SkyBackdrop({super.key, required this.image, this.showLights = true});
  final bool showLights;

  final Uint8List? image;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      foregroundPainter: image == null && showLights
          ? const _DistantLights()
          : null,
      child: skyImage(image, cacheWidth: 1500),
    ),
  );
}

/// Diffuse pinpoints in the pigment. Only earned stars get four bright rays.
class _DistantLights extends CustomPainter {
  const _DistantLights();

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(13);
    final paint = Paint();
    final scale = size.width / 390;
    for (var i = 0; i < 185; i++) {
      final x = random.nextDouble();
      final y = random.nextDouble() * .89;
      if (x > .24 && x < .76 && y > .24 && y < .6) continue;
      final center = Offset(x * size.width, y * size.height);
      final radius = (.24 + random.nextDouble() * .46) * scale;
      paint.color = (i.isEven ? gold : moonlight).withValues(
        alpha: .25 + random.nextDouble() * .5,
      );
      canvas.drawCircle(center, radius, paint);
    }
    final glow = Paint()
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * scale)
      ..color = const Color(0x88FFD28F);
    for (final (x, y) in const [
      (.13, .14),
      (.25, .16),
      (.76, .19),
      (.9, .27),
      (.09, .34),
      (.83, .44),
      (.16, .54),
      (.92, .62),
      (.28, .71),
      (.38, .76),
      (.84, .73),
      (.68, .81),
      (.22, .84),
    ]) {
      final center = Offset(x * size.width, y * size.height);
      canvas.drawCircle(center, 2.5 * scale, glow);
      canvas.drawCircle(center, 1.0 * scale, paint..color = moonlight);
    }
  }

  @override
  bool shouldRepaint(_DistantLights oldDelegate) => false;
}

class JadeButton extends StatefulWidget {
  const JadeButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<JadeButton> createState() => _JadeButtonState();
}

class _JadeButtonState extends State<JadeButton>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final _gleam = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
    value: 1,
  );

  void _tap() {
    if (!MediaQuery.disableAnimationsOf(context)) _gleam.forward(from: 0);
    widget.onTap();
  }

  @override
  void dispose() {
    _gleam.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: _tap,
      onHighlightChanged: (active) => setState(() => _pressed = active),
      borderRadius: BorderRadius.circular(30),
      child: AnimatedScale(
        scale: _pressed && !MediaQuery.disableAnimationsOf(context) ? .954 : 1,
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        duration: motionDuration(context, _pressed ? 90 : 260),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Only the central band of the cloud artwork contains pigment.
            Positioned(
              left: 0,
              right: 0,
              height: 114,
              top: -25,
              child: IgnorePointer(
                child: Image.asset(
                  'assets/jade_cloud.png',
                  cacheWidth: 1024,
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            if (!MediaQuery.disableAnimationsOf(context))
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _JadeGleam(_gleam)),
                  ),
                ),
              ),
            FractionallySizedBox(
              widthFactor: .56,
              heightFactor: .56,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SkySwitcher(
                  child: Text(
                    widget.label,
                    key: ValueKey(widget.label),
                    style: inscription.copyWith(fontSize: 21, letterSpacing: 5),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// Two small reflections trace opposite sides of the jade plaque once per tap.
class _JadeGleam extends CustomPainter {
  _JadeGleam(this.time) : super(repaint: time);
  final Animation<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    if (time.isCompleted || time.value == 0) return;
    final w = size.width, h = size.height;
    final t = Curves.easeInOutSine.transform(time.value);
    final opacity = math.sin(time.value * math.pi);
    final path = Path()
      ..moveTo(w * .06, h * .5)
      ..cubicTo(w * .15, h * .51, w * .09, h * .08, w * .222, h * .07)
      ..lineTo(w * .778, h * .07)
      ..cubicTo(w * .91, h * .08, w * .85, h * .51, w * .94, h * .5);
    final edge = path.computeMetrics().first;
    final distance = edge.length * t;
    final tip = edge.getTangentForOffset(distance)!.position;
    final light = moonlight.withValues(alpha: opacity);
    final trail = edge.extractPath(math.max(0, distance - w * .22), distance);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = LinearGradient(colors: [Colors.transparent, light])
          .createShader(Rect.fromLTWH(tip.dx - w * .22, 0, w * .22, h));
    final halo = Paint()
      ..color = gold.withValues(alpha: opacity * .8)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.save();
    for (var side = 0; side < 2; side++) {
      canvas.drawPath(trail, pen);
      canvas.drawCircle(tip, 5, halo);
      drawGlint(canvas, tip, 7.5 * opacity, light);
      canvas.translate(w, h);
      canvas.rotate(math.pi);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JadeGleam old) => old.time != time;
}

class SkyPanel extends StatelessWidget {
  const SkyPanel({super.key, required this.child, this.selected = false});

  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: selected ? 1.0 : 0.0),
    duration: motionDuration(context, 240),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (context, t, content) => Material(
      color: glass,
      animationDuration: Duration.zero,
      shape: BeveledRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(
          color: Color.lerp(const Color(0x75ECC88E), gold, t)!,
          width: .85 + .35 * t,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(const Color(0xBA123950), const Color(0xF319535A), t)!,
              const Color(0xC3071B35),
            ],
          ),
        ),
        child: content,
      ),
    ),
  );
}

class SkyTitle extends StatelessWidget {
  const SkyTitle({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const CustomPaint(size: Size(36, 12), painter: _Flourish()),
      const SizedBox(width: 10),
      Flexible(child: child),
      const SizedBox(width: 10),
      const RotatedBox(
        quarterTurns: 2,
        child: CustomPaint(size: Size(36, 12), painter: _Flourish()),
      ),
    ],
  );
}

class _Flourish extends CustomPainter {
  const _Flourish();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeWidth = 1
      ..shader = const LinearGradient(colors: [Colors.transparent, gold])
          .createShader(Offset.zero & size);
    canvas.drawLine(const Offset(0, 6), const Offset(26, 6), pen);
    drawGlint(canvas, const Offset(31, 6), 5, gold);
  }

  @override
  bool shouldRepaint(_Flourish old) => false;
}

class SkyHeader extends StatelessWidget {
  const SkyHeader(
    this.title, {
    super.key,
    required this.onBack,
    this.backLabel = '返回计时器',
    this.trailing,
  });
  final String title, backLabel;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
    child: Row(
      children: [
        IconButton(
          tooltip: backLabel,
          onPressed: onBack,
          icon: const SkyGlyph(SkyIcon.back, size: 28),
        ),
        Expanded(
          child: SkyTitle(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                style: inscription.copyWith(fontSize: 23, letterSpacing: 3),
              ),
            ),
          ),
        ),
        SizedBox.square(dimension: 48, child: trailing),
      ],
    ),
  );
}

typedef SkyChoice<T> = (T, Widget, String, String?);

Future<T?> skyChoices<T>(
  BuildContext context,
  String title,
  List<SkyChoice<T>> items, {
  T? selected,
}) => showModalBottomSheet<T>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  constraints: BoxConstraints(
    maxWidth: 520,
    maxHeight: MediaQuery.sizeOf(context).height * .82,
  ),
  builder: (context) => SafeArea(
    top: false,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SkyTitle(
            child: Text(title, style: inscription.copyWith(fontSize: 21)),
          ),
        ),
        for (final (order, (value, icon, label, hint)) in items.indexed)
          SkyReveal(
            order: order + 1,
            child: ListTile(
              shape: BeveledRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              selected: value == selected,
              selectedTileColor: const Color(0xFF15414F),
              leading: icon,
              title: Text(label),
              subtitle: hint == null
                  ? null
                  : Text(hint, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: value == selected
                  ? const SkyGlyph(SkyIcon.stars, size: 23)
                  : const Icon(Icons.chevron_right, color: mist, size: 20),
              onTap: () => Navigator.pop(context, value),
            ),
          ),
      ],
    ),
  ),
);

class StarField extends StatefulWidget {
  const StarField({
    super.key,
    required this.stars,
    required this.image,
    required this.moonVisible,
    this.growingSize,
  });

  final List<SkyStar> stars;
  final bool moonVisible;
  final Uint8List? image;
  final double? growingSize;

  @override
  State<StarField> createState() => _StarFieldState();
}

class _StarFieldState extends State<StarField> with TickerProviderStateMixin {
  late final AnimationController _twinkle;
  late final AnimationController _arrival;
  late int _starCount;
  bool _fromStopwatch = false;
  ImageStream? _stream;
  ImageInfo? _sprite;
  late final ImageStreamListener _listener;

  @override
  void initState() {
    super.initState();
    _starCount = widget.stars.length;
    _arrival = AnimationController(
      vsync: this,
      value: 1,
      duration: const Duration(milliseconds: 1450),
    );
    _twinkle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _listener = ImageStreamListener(
      (info, _) => _setSprite(info),
      onError: (_, _) => _setSprite(null),
    );
  }

  void _setSprite(ImageInfo? next) {
    if (_sprite == next) return;
    setState(() {
      _sprite?.dispose();
      _sprite = next;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadSprite();
    if (MediaQuery.disableAnimationsOf(context)) _finishFlight();
    _updateAnimation();
  }

  @override
  void didUpdateWidget(StarField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _loadSprite();
    // A reward appends to the current list. Loading a save or changing
    // scenes replaces the list and must never replay previous rewards.
    final count = widget.stars.length;
    if (!widget.moonVisible ||
        !identical(widget.stars, oldWidget.stars) ||
        count < _starCount ||
        MediaQuery.disableAnimationsOf(context)) {
      _finishFlight();
    } else if (count > _starCount) {
      _fromStopwatch = oldWidget.growingSize != null;
      _arrival.forward(from: 0);
    }
    _starCount = count;
    _updateAnimation();
  }

  void _finishFlight() {
    if (_arrival.isAnimating) _arrival.value = 1;
  }

  void _updateAnimation() {
    final animate =
        (widget.stars.isNotEmpty || widget.growingSize != null) &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_twinkle.isAnimating) _twinkle.repeat();
    if (!animate && _twinkle.isAnimating) _twinkle.stop();
  }

  void _loadSprite() {
    // Only user-supplied art needs decoding. While it loads, on failure or
    // after a reset, the painter uses the same native four-point star.
    final bytes = widget.image;
    final next = bytes == null
        ? null
        : ResizeImage(
            MemoryImage(bytes),
            width: 192,
          ).resolve(createLocalImageConfiguration(context));
    if (next?.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _sprite?.dispose();
    _sprite = null;
    _stream = next;
    next?.addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _sprite?.dispose();
    _twinkle.dispose();
    _arrival.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _StarPainter(
          widget.stars,
          _sprite?.image,
          _twinkle,
          widget.growingSize,
          _arrival,
          _fromStopwatch,
          MediaQuery.paddingOf(context),
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _StarPainter extends CustomPainter {
  _StarPainter(
    this.stars,
    this.image,
    this.clock,
    this.growingSize,
    this.arrival,
    this.fromStopwatch,
    this.insets,
  ) : super(repaint: Listenable.merge([clock, arrival]));

  final List<SkyStar> stars;
  final ui.Image? image;
  final Animation<double> clock;
  final Animation<double> arrival;
  final bool fromStopwatch;
  final EdgeInsets insets;
  final double? growingSize;
  final Paint brush = Paint()..filterQuality = FilterQuality.medium;

  @override
  void paint(Canvas canvas, Size size) {
    final sprite = image;
    final source = sprite == null
        ? Rect.zero
        : Offset.zero & Size(sprite.width.toDouble(), sprite.height.toDouble());
    const destination = Rect.fromLTRB(-1, -1, 1, 1);

    void paintStar(Offset point, double radius, int index) {
      final factor =
          1 +
          .15 *
              math.sin(
                2 * math.pi * (clock.value * (4 + index % 5)) + index * 1.67,
              );
      final scale = radius * size.width / starReferenceWidth * factor;
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.scale(scale);
      if (sprite == null) {
        drawFocusStar(canvas);
      } else {
        canvas.drawImageRect(sprite, source, destination, brush);
      }
      canvas.restore();
    }

    for (var index = 0; index < stars.length; index++) {
      final star = stars[index];
      final destination = Offset(star.x * size.width, star.y * size.height);
      if (index == stars.length - 1 && !arrival.isCompleted) {
        // Use the same local canvas for both flight and final position,
        // including after a change in window dimensions or safe areas.
        final safe = insets.deflateRect(Offset.zero & size);
        final origin = fromStopwatch
            ? growingStarPosition(size)
            : moonHeart(moonBounds(safe.size).shift(safe.topLeft));
        final flight = StarFlight(origin, destination, size);
        final (point, scale) = flight.paint(canvas, arrival.value);
        paintStar(point, star.size * scale, index);
      } else {
        paintStar(destination, star.size, index);
      }
    }
    if (growingSize case final radius?) {
      paintStar(growingStarPosition(size), radius, 0);
    }
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => true;
}
