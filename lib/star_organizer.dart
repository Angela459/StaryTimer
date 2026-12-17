import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import 'sky_glyphs.dart';
import 'sky_motion.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';
import 'star_layout.dart';
import 'stary_data.dart';
import 'timer_model.dart';

class StarOrganizer extends StatefulWidget {
  const StarOrganizer({
    super.key,
    required this.data,
    required this.grouped,
    required this.located,
    required this.onBack,
    required this.onLocate,
    required this.onInspect,
    required this.onSave,
  });

  final StaryData data;
  final bool grouped;
  final SkyStar? located;
  final VoidCallback onBack, onSave;
  final ValueChanged<SkyStar> onLocate, onInspect;

  @override
  State<StarOrganizer> createState() => _StarOrganizerState();
}

class _StarOrganizerState extends State<StarOrganizer> {
  bool _peek = false;
  Timer? _briefPreview;
  DateTime? _pressedAt;

  @override
  void dispose() {
    _briefPreview?.cancel();
    super.dispose();
  }

  void _shortPreview() {
    final start = _pressedAt;
    _pressedAt = null;
    if (start != null &&
        DateTime.now().difference(start).inMilliseconds > 200) {
      return;
    }
    _preview(true);
    _briefPreview = Timer(
      const Duration(milliseconds: 1100),
      () => _preview(false),
    );
  }

  SkyStar? _selected;
  final _bucket = PageStorageBucket();

  @override
  void initState() {
    super.initState();
    _selected = widget.located;
  }

  @override
  void didUpdateWidget(StarOrganizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.grouped != oldWidget.grouped ||
        widget.located != oldWidget.located) {
      _selected = widget.located;
      _peek = false;
    }
    if (_selected != null && !widget.data.stars.contains(_selected)) {
      _selected = null;
    }
  }

  void _preview(bool value) {
    if (value != _peek) setState(() => _peek = value);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final stars = data.stars;
    final backToGroups = !widget.grouped && widget.located != null;
    final showStar = _selected;
    return Stack(
      fit: StackFit.expand,
      children: [
        SkyBackdrop(image: data.images[SkyImage.background], showLights: _peek),
        if (_peek)
          StarField(
            stars: stars,
            image: data.images[SkyImage.star],
            moonVisible: false,
          ),
        IgnorePointer(
          ignoring: _peek,
          child: AnimatedOpacity(
            opacity: _peek ? 0 : 1,
            duration: motionDuration(context, 180),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xF0031226),
                        Color(0x99011127),
                        Color(0x9C021328),
                        Color(0xD5011227),
                      ],
                      stops: [0, .19, .78, 1],
                    ),
                  ),
                ),
                if (stars.isEmpty)
                  const Center(child: Text('完成一次专注，点亮第一颗星', style: inscription))
                else if (widget.grouped)
                  SafeArea(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: PageStorage(
                          bucket: _bucket,
                          child: _GroupedStars(
                            stars: stars,
                            onLocate: widget.onLocate,
                            onInspect: widget.onInspect,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  _StarMap(
                    stars: stars,
                    selected: showStar,
                    onSelect: (s) => setState(() => _selected = s),
                    onInspect: widget.onInspect,
                    onSave: widget.onSave,
                  ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(17, 12, 17, 0),
                      child: Row(
                        children: [
                          const SkyGlyph(SkyIcon.stars, size: 32),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.grouped ? '星星总览' : '整理星星',
                                  maxLines: 1,
                                  style: inscription.copyWith(
                                    fontSize: 21,
                                    letterSpacing: 3,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${data.currentScene} · ${stars.length} 颗',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: mist,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: widget.onBack,
                            child: Text(backToGroups ? '查看分组' : '完成'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!widget.grouped && showStar != null)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 70),
                        child: TextButton(
                          onPressed: () => widget.onInspect(showStar),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  showStar.taskName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: inscription,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(formatClock(showStar.duration ~/ 1000)),
                              const SizedBox(width: 10),
                              Text(
                                showStar.date,
                                style: const TextStyle(
                                  color: mist,
                                  fontSize: 12,
                                ),
                              ),
                              const Icon(Icons.chevron_right, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 15),
              child: AnimatedOpacity(
                opacity: _peek ? .58 : 1,
                duration: motionDuration(context, 160),
                child: Listener(
                  onPointerDown: (_) {
                    _pressedAt = DateTime.now();
                    _briefPreview?.cancel();
                    _preview(true);
                  },
                  onPointerUp: (_) {
                    if (_briefPreview?.isActive != true) _preview(false);
                  },
                  onPointerCancel: (_) => _preview(false),
                  child: FilledButton.icon(
                    onPressed: _shortPreview,
                    icon: const SkyGlyph(SkyIcon.eye, size: 22),
                    label: Text(_peek ? '松开继续' : '按住看原景'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StarMap extends StatefulWidget {
  const _StarMap({
    required this.stars,
    required this.selected,
    required this.onInspect,
    required this.onSelect,
    required this.onSave,
  });
  final List<SkyStar> stars;
  final SkyStar? selected;
  final ValueChanged<SkyStar?> onSelect;
  final ValueChanged<SkyStar> onInspect;
  final VoidCallback onSave;
  @override
  State<_StarMap> createState() => _StarMapState();
}

class _StarMapState extends State<_StarMap> {
  StarLayout? _layout;
  (Size, Rect, int)? _geometry;
  SkyStar? _moving;
  Offset? _dragPoint;

  void _endDrag(Size size, {bool save = false}) {
    if (_moving == null) return;
    if (save) {
      _moving!
        ..x = _dragPoint!.dx / size.width
        ..y = _dragPoint!.dy / size.height;
      _layout = null;
      widget.onSave();
    }
    setState(() {
      _moving = null;
      _dragPoint = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final size = constraints.biggest;
        final safe = padding.deflateRect(Offset.zero & size);
        final area = Rect.fromLTRB(
          safe.left + 3,
          safe.top + math.min(78, safe.height * .27),
          safe.right - 3,
          safe.bottom - math.min(124, safe.height * .36),
        );
        final geometry = (size, area, widget.stars.length);
        if (geometry != _geometry) {
          _layout = null;
          _geometry = geometry;
        }
        final layout = _layout ??= StarLayout.project(widget.stars, size, area);
        final side = layout.hitSize;
        final target = area.deflate(side / 2);
        final markers = Map.of(layout.points);
        final dragStar = _moving;
        if (dragStar != null && markers.containsKey(dragStar)) {
          markers.remove(dragStar);
          markers[dragStar] = _dragPoint!;
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () => widget.onSelect(null),
              child: CustomPaint(
                painter: _Leaders(layout, dragStar, widget.selected, area),
              ),
            ),
            for (final entry in markers.entries)
              Positioned(
                key: ObjectKey(entry.key),
                left: entry.value.dx - side / 2,
                top: entry.value.dy - side / 2,
                width: side,
                height: side,
                child: Semantics(
                  label: _description(entry.key),
                  button: true,
                  selected: entry.key == widget.selected,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      widget.onSelect(entry.key);
                      widget.onInspect(entry.key);
                    },
                    dragStartBehavior: DragStartBehavior.down,
                    onPanStart: (e) {
                      if (_moving != null) return;
                      setState(() {
                        _moving = entry.key;
                        _dragPoint = entry.value;
                      });
                      widget.onSelect(entry.key);
                    },
                    onPanUpdate: (e) {
                      if (_moving != entry.key) return;
                      final p = _dragPoint! + e.delta;
                      setState(
                        () => _dragPoint = Offset(
                          p.dx.clamp(target.left, target.right),
                          p.dy.clamp(target.top, target.bottom),
                        ),
                      );
                    },
                    onPanEnd: (_) {
                      if (_moving == entry.key) _endDrag(size, save: true);
                    },
                    onPanCancel: () {
                      if (_moving == entry.key) _endDrag(size);
                    },
                    child: AnimatedScale(
                      scale: entry.key == dragStar ? 1.18 : 1,
                      duration: motionDuration(context, 150),
                      child: CustomPaint(
                        painter: _Marker(
                          entry.key,
                          entry.key == widget.selected,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

String _description(SkyStar star) =>
    '${star.taskName}，${star.date}，${formatClock(star.duration ~/ 1000)}';

class _Leaders extends CustomPainter {
  const _Leaders(this.layout, this.dragging, this.selected, this.area);
  final StarLayout layout;
  final SkyStar? dragging, selected;
  final Rect area;

  @override
  void paint(Canvas canvas, Size size) {
    final dense = layout.points.length > 60;
    if (dense && selected == null) return;
    canvas.save();
    canvas.clipRect(area);
    final paint = Paint()
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (final e in layout.points.entries) {
      if (e.key == dragging || (dense && e.key != selected)) continue;
      paint.color = e.key == selected ? gold : jade.withValues(alpha: .66);
      final origin = Offset(e.key.x * size.width, e.key.y * size.height);
      final d = e.value - origin;
      final length = d.distance;
      if (length < layout.hitSize * .31) continue;
      canvas.drawCircle(origin, 2.1, paint);
      final step = d / length;
      for (double t = 0; t < length; t += 5) {
        canvas.drawLine(origin + step * t, origin + step * (t + 2), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Leaders old) =>
      layout != old.layout ||
      old.dragging != dragging ||
      old.selected != selected ||
      old.area != area;
}

class _Marker extends CustomPainter {
  const _Marker(this.star, [this.selected = false]);
  final SkyStar star;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 46;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.drawCircle(
      Offset.zero,
      16,
      Paint()..color = const Color(0xF0062238),
    );
    final pen = Paint()
      ..color = jade
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.05;
    final ring = Rect.fromCircle(center: Offset.zero, radius: 15);
    for (int i = 0; i < 4; i++) {
      canvas.drawArc(
        ring,
        i * math.pi / 2 + .14,
        math.pi / 2 - .28,
        false,
        pen,
      );
    }
    pen
      ..color = gold
      ..style = PaintingStyle.fill;
    for (final sign in [-1, 1]) {
      canvas.drawCircle(Offset(15.0 * sign, 0), 1.25, pen);
      if (selected) drawGlint(canvas, Offset(0, 20.0 * sign), 3.2, gold);
    }
    if (selected) {
      canvas.drawCircle(
        Offset.zero,
        20,
        pen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.55,
      );
    }
    canvas.scale((8 + star.size * .23).clamp(10, 14));
    drawFocusStar(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Marker old) =>
      old.star != star || old.selected != selected;
}

class _GroupedStars extends StatelessWidget {
  const _GroupedStars({
    required this.stars,
    required this.onLocate,
    required this.onInspect,
  });
  final List<SkyStar> stars;
  final ValueChanged<SkyStar> onLocate, onInspect;

  String _duration(SkyStar star) {
    final seconds = star.duration ~/ 1000;
    if (seconds < 60) return '$seconds秒';
    if (seconds >= 3600) return '${seconds ~/ 3600}时${seconds ~/ 60 % 60}分';
    return '${seconds ~/ 60}分';
  }

  @override
  Widget build(BuildContext context) {
    final byTask = <String, List<SkyStar>>{};
    final newest = stars.indexed.toList()
      ..sort((a, b) {
        final date = b.$2.date.compareTo(a.$2.date);
        return date == 0 ? b.$1.compareTo(a.$1) : date;
      });
    for (final (_, star) in newest) {
      (byTask[star.taskName] ??= []).add(star);
    }
    final groups = byTask.entries.toList();
    return Padding(
      padding: const EdgeInsets.only(top: 76, bottom: 76),
      child: ListView.separated(
        key: const PageStorageKey('stars-by-task'),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        itemCount: groups.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final group = groups[index];
          final total =
              group.value.fold<int>(0, (sum, star) => sum + star.duration) ~/
              1000;
          return SkyReveal(
            order: index,
            child: SkyPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 13),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            group.key,
                            style: inscription.copyWith(color: gold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${group.value.length} 颗 · ${formatClock(total)}',
                          style: const TextStyle(fontSize: 13, color: mist),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 10, 6, 14),
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final columns = (constraints.maxWidth / 48)
                            .floor()
                            .clamp(1, 8);
                        final width = constraints.maxWidth / columns;
                        return Wrap(
                          runSpacing: 6,
                          children: [
                            for (final star in group.value)
                              SizedBox(
                                width: width,
                                child: Semantics(
                                  label: _description(star),
                                  button: true,
                                  onTapHint: '在星空定位',
                                  onLongPressHint: '查看记录',
                                  child: InkWell(
                                    onTap: () => onLocate(star),
                                    onLongPress: () => onInspect(star),
                                    borderRadius: BorderRadius.circular(10),
                                    child: ExcludeSemantics(
                                      child: Column(
                                        children: [
                                          CustomPaint(
                                            size: const Size.square(43),
                                            painter: _Marker(star),
                                          ),
                                          const SizedBox(height: 3),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 3,
                                            ),
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                _duration(star),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: mist,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
