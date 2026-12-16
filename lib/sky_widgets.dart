import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'stary_data.dart';

const accent = Color(0xFF75E7DC);

Widget artwork(String name, {BoxFit fit = BoxFit.fill}) =>
    Image.asset('assets/$name', fit: fit, excludeFromSemantics: true);

Widget skyImage(
  SkyImage type,
  Uint8List? bytes, {
  BoxFit fit = BoxFit.fill,
  int? cacheWidth,
}) {
  if (bytes == null) return artwork(type.asset, fit: fit);
  return Image.memory(
    bytes,
    fit: fit,
    cacheWidth: cacheWidth,
    excludeFromSemantics: true,
    errorBuilder: (_, _, _) => artwork(type.asset, fit: fit),
  );
}

class SkyLayout {
  const SkyLayout(this.size);

  final Size size;
  double get width => size.width;
  double get height => size.height;
  double u(double value) => width * value / 360;

  Widget at(double x, double y, double w, double h, Widget child) => Positioned(
    left: width * x - u(w) / 2,
    top: y - u(h) / 2,
    width: u(w),
    height: u(h),
    child: child,
  );

  Widget title(String text, {double fontSize = 23}) => Positioned(
    top: height / 14,
    left: 0,
    right: 0,
    child: IgnorePointer(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: u(fontSize), fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class ArtButton extends StatelessWidget {
  const ArtButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.asset,
    this.imageSize,
    this.showLabel = false,
    this.fontSize = 14,
  });

  final String label;
  final VoidCallback? onTap;
  final String asset;
  final double? imageSize;
  final bool showLabel;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: imageSize != null
            ? Center(
                child: SizedBox.square(
                  dimension: imageSize,
                  child: artwork(asset),
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  artwork(asset),
                  if (showLabel)
                    Center(
                      child: Text(
                        label,
                        style: TextStyle(fontSize: fontSize),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class StarField extends StatefulWidget {
  const StarField({
    super.key,
    required this.stars,
    required this.image,
    this.growingSize,
  });

  final List<SkyStar> stars;
  final Uint8List? image;
  final double? growingSize;

  @override
  State<StarField> createState() => _StarFieldState();
}

class _StarFieldState extends State<StarField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _twinkle;
  ImageStream? _stream;
  ImageInfo? _sprite;
  late final ImageStreamListener _listener;

  @override
  void initState() {
    super.initState();
    _twinkle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _listener = ImageStreamListener(
      (info, _) {
        setState(() {
          _sprite?.dispose();
          _sprite = info;
        });
      },
      onError: (_, _) {
        if (widget.image != null) {
          _resolve(const AssetImage('assets/defaultStar.png'));
        }
      },
    );
    _updateAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadSprite();
  }

  @override
  void didUpdateWidget(StarField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _loadSprite();
    _updateAnimation();
  }

  void _updateAnimation() {
    final hasStars = widget.stars.isNotEmpty || widget.growingSize != null;
    if (hasStars && !_twinkle.isAnimating) _twinkle.repeat();
    if (!hasStars && _twinkle.isAnimating) _twinkle.stop();
  }

  void _loadSprite() => _resolve(
    widget.image == null
        ? const AssetImage('assets/defaultStar.png')
        : ResizeImage(MemoryImage(widget.image!), width: 192),
  );

  void _resolve(ImageProvider provider) {
    final next = provider.resolve(createLocalImageConfiguration(context));
    if (next.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = next;
    next.addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _sprite?.dispose();
    _twinkle.dispose();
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
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.stars, this.image, this.clock, this.growingSize)
    : super(repaint: clock);

  final List<SkyStar> stars;
  final ui.Image? image;
  final Animation<double> clock;
  final double? growingSize;
  final Paint brush = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size size) {
    final sprite = image;
    if (sprite == null) return;
    final source =
        Offset.zero & Size(sprite.width.toDouble(), sprite.height.toDouble());
    void paintStar(double x, double y, double radius, int index) {
      final factor =
          1 +
          .3 *
              math.sin(
                2 * math.pi * (clock.value * (4 + index % 5)) + index * 1.67,
              );
      final destination = Rect.fromCircle(
        center: Offset(x * size.width, y * size.height),
        radius: radius * size.width / legacyWidth * factor,
      );
      canvas.drawImageRect(sprite, source, destination, brush);
    }

    for (var index = 0; index < stars.length; index++) {
      final star = stars[index];
      paintStar(star.x, star.y, star.size, index);
    }
    if (growingSize case final radius?) paintStar(.5, .20, radius, 0);
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => true;
}

class PagedSkyList extends StatefulWidget {
  const PagedSkyList({
    super.key,
    required this.count,
    required this.perPage,
    required this.row,
    required this.empty,
  });

  final int count;
  final int perPage;
  final IndexedWidgetBuilder row;
  final String empty;

  @override
  State<PagedSkyList> createState() => _PagedSkyListState();
}

class _PagedSkyListState extends State<PagedSkyList> {
  int _page = 0;
  int get _pages => math.max(1, (widget.count / widget.perPage).ceil());

  @override
  void didUpdateWidget(PagedSkyList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _page = math.min(_page, _pages - 1);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.count == 0) return Center(child: Text(widget.empty));
    final start = _page * widget.perPage;
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            key: ValueKey(_page),
            padding: EdgeInsets.zero,
            itemCount: math.min(widget.perPage, widget.count - start),
            itemBuilder: (context, index) => widget.row(context, start + index),
          ),
        ),
        if (_pages > 1)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (text, target) in [
                  ('上一页', _page - 1),
                  ('下一页', _page + 1),
                ]) ...[
                  if (target > _page)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text('${_page + 1} / $_pages'),
                    ),
                  SizedBox(
                    width: 78,
                    height: 44,
                    child: Opacity(
                      opacity: target >= 0 && target < _pages ? 1 : .4,
                      child: ArtButton(
                        label: text,
                        asset: 'pageupdn.png',
                        showLabel: true,
                        onTap: target >= 0 && target < _pages
                            ? () => setState(() => _page = target)
                            : null,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
