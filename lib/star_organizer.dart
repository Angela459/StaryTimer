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
    }
    if (_selected != null && !widget.data.stars.contains(_selected)) {
      _selected = null;
    }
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
        SkyBackdrop(image: data.images[SkyImage.background], showLights: false),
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
                        DefaultTextStyle(
                          style: const TextStyle(fontSize: 13, color: mist),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  data.currentScene,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(' · ${sceneStarCount(stars.length)}'),
                            ],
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
  static const _side = 46.0;
  SkyStar? _moving;
  Offset? _dragPoint;
  Map<SkyStar, Offset>? _beforeSort;

  void _sortOrUndo(Size size, Rect safe) {
    final stars = widget.stars;
    if (_moving != null || stars.isEmpty || safe.isEmpty) return;
    final previous = _beforeSort;
    // A timer can add a star while this page is open. Undo only moves
    // records that were present when the user arranged this scene.
    final positions = previous == null
        ? arrangedPositions(stars.length, size, safe)
        : [for (final star in stars) previous[star] ?? Offset(star.x, star.y)];
    setState(() {
      _beforeSort = previous == null
          ? {for (final star in stars) star: Offset(star.x, star.y)}
          : null;
      for (final (i, star) in stars.indexed) {
        star.x = positions[i].dx;
        star.y = positions[i].dy;
      }
    });
    widget.onSave();
  }

  Widget _toolbar(Size size, Rect safe) {
    final undo = _beforeSort != null;
    final selected = widget.selected;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 15),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected != null) ...[
                Flexible(
                  child: TextButton(
                    onPressed: () => widget.onInspect(selected),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selected.taskName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: inscription.copyWith(fontSize: 16),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${formatClock(selected.duration ~/ 1000)} · ${selected.date}',
                                  style: const TextStyle(
                                    color: mist,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: 16),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.icon(
                onPressed: _moving == null
                    ? () => _sortOrUndo(size, safe)
                    : null,
                icon: SkyGlyph(undo ? SkyIcon.back : SkyIcon.arrange, size: 23),
                label: Text(undo ? '撤销排序' : '一键排序'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Offset _center(SkyStar star, Size size) =>
      Offset(star.x * size.width, star.y * size.height);

  SkyStar? _starAt(Offset point, Size size) {
    // Overlapping touch targets should not hide a closer star.
    SkyStar? nearest;
    var distance = _side * _side / 4;
    for (final star in widget.stars.reversed) {
      final d = (_center(star, size) - point).distanceSquared;
      if (d < distance || (d == distance && star == widget.selected)) {
        nearest = star;
        distance = d;
      }
    }
    return nearest;
  }

  void _inspect(SkyStar? star) {
    widget.onSelect(star);
    if (star != null) widget.onInspect(star);
  }

  void _endDrag(Size size, {bool save = false}) {
    final star = _moving;
    if (star == null) return;
    if (save) {
      _beforeSort = null;
      star.x = _dragPoint!.dx / size.width;
      star.y = _dragPoint!.dy / size.height;
      widget.onSave();
    }
    setState(() {
      _moving = null;
      _dragPoint = null;
    });
  }

  Widget _marker(SkyStar star, Size size, double scale) {
    final point = star == _moving ? _dragPoint! : _center(star, size);
    final selected = star == widget.selected;
    return AnimatedPositioned(
      key: ObjectKey(star),
      duration: star == _moving ? Duration.zero : motionDuration(context, 420),
      curve: Curves.easeInOutCubic,
      left: point.dx - _side / 2,
      top: point.dy - _side / 2,
      width: _side,
      height: _side,
      child: Semantics(
        label: _description(star),
        button: true,
        selected: selected,
        onTap: () => _inspect(star),
        child: AnimatedScale(
          scale: star == _moving ? 1.18 : scale,
          duration: motionDuration(context, 150),
          child: CustomPaint(painter: _Marker.onMap(star, selected)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final size = constraints.biggest;
        final safe = padding.deflateRect(Offset.zero & size);
        final selected = widget.selected;
        // Shrink only the artwork on crowded, small screens. The gesture
        // radius stays the same even when two stars are close together.
        final scale =
            (math.sqrt(safe.width * safe.height / widget.stars.length) / 70)
                .clamp(.7, 1.0);
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (e) => _inspect(_starAt(e.localPosition, size)),
              dragStartBehavior: DragStartBehavior.down,
              onPanStart: (e) {
                final star = _starAt(e.localPosition, size);
                if (star == null) return;
                setState(() {
                  _moving = star;
                  _dragPoint = _center(star, size);
                });
                widget.onSelect(star);
              },
              onPanUpdate: (e) {
                final from = _dragPoint;
                if (from == null) return;
                final p = from + e.delta;
                // Limit only the user's drag. A saved star near an edge must
                // stay there when the map opens or the screen size changes.
                setState(
                  () => _dragPoint = Offset(
                    p.dx.clamp(
                      math.min(from.dx, safe.left + 16),
                      math.max(from.dx, safe.right - 16),
                    ),
                    p.dy.clamp(
                      math.min(from.dy, safe.top + 92),
                      math.max(from.dy, safe.bottom - 80),
                    ),
                  ),
                );
              },
              onPanEnd: (_) => _endDrag(size, save: true),
              onPanCancel: () => _endDrag(size),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final star in widget.stars)
                    if (star != selected) _marker(star, size, scale),
                  if (selected != null) _marker(selected, size, scale),
                ],
              ),
            ),
            _toolbar(size, safe),
          ],
        );
      },
    );
  }
}

String _description(SkyStar star) =>
    '${star.taskName}，${star.date}，${formatClock(star.duration ~/ 1000)}';

class _Marker extends CustomPainter {
  const _Marker(this.star) : selected = false, onMap = false;
  const _Marker.onMap(this.star, this.selected) : onMap = true;
  final bool onMap;
  final SkyStar star;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 46;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    if (!onMap) {
      canvas.drawCircle(
        Offset.zero,
        16,
        Paint()..color = const Color(0xF0062238),
      );
    }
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
      old.star != star || old.selected != selected || old.onMap != onMap;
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
      padding: const EdgeInsets.only(top: 76, bottom: 12),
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
