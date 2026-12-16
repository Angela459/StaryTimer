import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_glyphs.dart';
import 'sky_motion.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';
import 'timer_model.dart';

class TimerPage extends StatelessWidget {
  const TimerPage({
    super.key,
    required this.timer,
    this.notice,
    required this.taskName,
    required this.onMode,
    required this.onMenu,
    required this.onHide,
    required this.onTask,
    required this.onDuration,
    required this.onToggle,
    required this.onFinish,
    required this.onTasks,
    required this.onStatistics,
    required this.onAccount,
  });

  final FocusTimer timer;
  final String? notice;
  final String taskName;
  final VoidCallback onMode, onMenu, onHide, onTask;
  final VoidCallback onDuration, onToggle, onFinish;
  final VoidCallback onTasks, onStatistics, onAccount;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final h = math.max(540.0, constraints.maxHeight);
      final w = math.min(510.0, constraints.maxWidth);
      final switchTime = motionDuration(context, 230);
      final feedback = notice == null
          ? null
          : Semantics(
              liveRegion: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  notice!,
                  style: inscription.copyWith(
                    color: gold,
                    fontSize: 15,
                    letterSpacing: 1,
                  ),
                ),
              ),
            );
      final clockHeight = math.min(w * .205, h * .102);
      final middle = h * .462;
      final gap = math.max(50.0, h * .076);
      final pomodoro = timer.mode == TimerMode.pomodoro;
      final resting = pomodoro && timer.phase != PomodoroPhase.work;
      final edit = timer.started || timer.mode == TimerMode.stopwatch
          ? null
          : onDuration;
      final toggle = switch (timer) {
        _ when timer.paused => '继续计时',
        _ when timer.started => '暂停计时',
        _ when pomodoro => '开始专注',
        _ => '开始计时',
      };
      final phase = switch (timer) {
        _ when !timer.started => timer.mode.label,
        _ when timer.paused && resting => '${timer.phase.label} · 暂停',
        _ when timer.paused => '已暂停',
        _ when resting => timer.phase.label,
        _ when pomodoro => '第 ${timer.completedPomodoros + 1} 轮专注',
        _ => timer.mode.label,
      };

      return SingleChildScrollView(
        child: Center(
          child: SizedBox(
            height: h,
            width: w,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: 0,
                  width: w,
                  height: h * .36,
                  child: _LunarDial(
                    timer: timer,
                    moon: moonBounds(Size(w, h)),
                    orbit: Rect.fromLTWH(w * .11, h * .238, w * .78, h * .096),
                    color: resting ? jade : gold,
                  ),
                ),
                Positioned(
                  left: w * .046,
                  right: w * .046,
                  top: math.max(6.0, h * .067 - 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: onMenu,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(48, 48),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SkyGlyph(SkyIcon.cloud, size: 33),
                            const SizedBox(width: 5),
                            Text(
                              '星空',
                              style: inscription.copyWith(fontSize: 17),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '隐藏界面',
                        onPressed: onHide,
                        icon: Semantics(
                          label: '隐藏界面',
                          child: const SkyGlyph(SkyIcon.eye, size: 29),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: middle - gap - 24,
                  width: w * .8,
                  height: 48,
                  child: Center(
                    child: TextButton(
                      onPressed: onMode,
                      child: SkyTitle(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SkySwitcher(
                                  child: Text(
                                    phase,
                                    key: ValueKey(phase),
                                    style: inscription.copyWith(
                                      fontSize: 19,
                                      color: resting ? jade : gold,
                                      letterSpacing: 3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 17,
                              color: gold,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: middle - clockHeight / 2,
                  width: w * .755,
                  height: clockHeight,
                  child: Semantics(
                    button: edit != null,
                    hint: edit == null ? null : (pomodoro ? '番茄钟设置' : '设置倒计时'),
                    child: GestureDetector(
                      onTap: edit,
                      behavior: HitTestBehavior.opaque,
                      child: FittedBox(
                        child: Text(
                          formatClock(timer.seconds),
                          style: clockStyle.copyWith(
                            fontSize: 72,
                            letterSpacing: 1,
                            shadows: const [
                              ...starlight,
                              Shadow(blurRadius: 24, color: Color(0x48FFE6AE)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                AnimatedPositioned(
                  duration: switchTime,
                  curve: Curves.easeOutCubic,
                  top: middle + gap - (timer.started ? 30 : 24),
                  width: w * .65,
                  height: 48,
                  child: Center(
                    child: TextButton(
                      onPressed: timer.started ? null : onTask,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              taskName,
                              style: inscription.copyWith(
                                fontSize: 19,
                                letterSpacing: 3,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!timer.started) ...[
                            const SizedBox(width: 4),
                            const SkyGlyph(SkyIcon.brush, size: 18),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: h * .58 - 7,
                  width: w * .75,
                  height: 19,
                  child: SkySwitcher(
                    child: timer.started
                        ? feedback ??
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _ProgressNote(timer),
                              )
                        : null,
                  ),
                ),
                Positioned(
                  top: h * .658 - 30,
                  width: math.min(280.0, w * .64),
                  height: 60,
                  child: JadeButton(onTap: onToggle, label: toggle),
                ),
                Positioned(
                  top: h * .658 + 35,
                  width: w * .8,
                  height: 48,
                  child: Center(
                    child: IgnorePointer(
                      ignoring: !timer.started,
                      child: SkySwitcher(
                        child: timer.started
                            ? TextButton(
                                onPressed: onFinish,
                                child: Text(
                                  '结束计时',
                                  style: inscription.copyWith(fontSize: 16),
                                ),
                              )
                            : feedback,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: math.max(6.0, h * .078 - 36),
                  width: w * .84,
                  height: 72,
                  child: Row(
                    children: [
                      for (final (icon, label, action) in [
                        (SkyIcon.scroll, '任务', onTasks),
                        (SkyIcon.orbit, '统计', onStatistics),
                        (SkyIcon.mountains, '我的', onAccount),
                      ])
                        Expanded(
                          child: TextButton(
                            onPressed: action,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SkyGlyph(icon, size: 34),
                                  const SizedBox(height: 5),
                                  Text(
                                    label,
                                    style: inscription.copyWith(fontSize: 15),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ProgressNote extends StatelessWidget {
  const _ProgressNote(this.timer);
  final FocusTimer timer;

  @override
  Widget build(BuildContext context) {
    final interval = timer.settings.interval;
    final completed = timer.phase == PomodoroPhase.longBreak
        ? interval
        : timer.completedPomodoros % interval;
    const style = TextStyle(
      color: mist,
      letterSpacing: 1,
      fontSize: 13,
      shadows: starlight,
    );
    if (timer.mode != TimerMode.pomodoro) {
      return Text(
        timer.mode == TimerMode.countdown
            ? '目标   ${formatClock(timer.countdownMs ~/ 1000)}'
            : '结束时点亮星星',
        style: style,
      );
    }
    final label = '本组已完成 $completed / $interval 轮';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (interval > 10)
          Text(label, style: style)
        else
          Semantics(
            label: label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < interval; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: i < completed
                        ? const SkyGlyph(SkyIcon.stars, size: 18)
                        : Transform.rotate(
                            angle: math.pi / 4,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                border: Border.all(color: gold),
                                color:
                                    i == completed &&
                                        timer.phase == PomodoroPhase.work
                                    ? gold
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ),
        if (timer.completedLoops > 0)
          Text('   ·   已完成 ${timer.completedLoops} 次循环', style: style),
      ],
    );
  }
}

/// The time model remains the clock. The controller only supplies frames
/// and the slow cycle of light, so pausing or resuming cannot shift the arc.
class _LunarDial extends StatefulWidget {
  const _LunarDial({
    required this.timer,
    required this.moon,
    required this.orbit,
    required this.color,
  });

  final FocusTimer timer;
  final Rect moon, orbit;
  final Color color;

  @override
  State<_LunarDial> createState() => _LunarDialState();
}

class _LunarDialState extends State<_LunarDial>
    with SingleTickerProviderStateMixin {
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_LunarDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final running =
        widget.timer.started &&
        !widget.timer.paused &&
        !MediaQuery.disableAnimationsOf(context);
    if (running && !_light.isAnimating) _light.repeat();
    if (!running && _light.isAnimating) _light.stop();
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      children: [
        Positioned.fromRect(rect: widget.moon, child: const _Moon()),
        Positioned.fromRect(
          rect: widget.orbit,
          child: RepaintBoundary(
            child: CustomPaint(painter: _Orbit(color: widget.color)),
          ),
        ),
        if (widget.timer.started)
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _DialLight(
                  widget,
                  _light,
                  animate: !MediaQuery.disableAnimationsOf(context),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _DialLight extends CustomPainter {
  _DialLight(this.dial, this.cycle, {required this.animate})
    : super(repaint: cycle);
  final _LunarDial dial;
  final Animation<double> cycle;
  final bool animate;
  final _haze = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

  @override
  void paint(Canvas canvas, Size size) {
    final clock = dial.timer;
    if (!clock.started) return;
    final t = cycle.value;
    final breath = animate ? .5 - .5 * math.cos(t * math.pi * 2) : 0.0;
    if (animate) _paintMoon(canvas, t, breath);
    final fraction = clock.mode == TimerMode.stopwatch
        ? clock.progress
        : 1 - clock.progress;
    final w = dial.orbit.width;
    final h = dial.orbit.height;
    canvas.save();
    canvas.translate(dial.orbit.left, dial.orbit.top);
    final current = Offset(w * fraction, h * 4 * fraction * (1 - fraction));
    final trail = Path()
      ..quadraticBezierTo(
        w * fraction / 2,
        h * 2 * fraction,
        current.dx,
        current.dy,
      );
    canvas.drawPath(
      trail,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = dial.color,
    );
    canvas.drawCircle(current, 7 + breath * 2, _haze..color = dial.color);
    drawGlint(canvas, current, 10 + breath * 2, moonlight);
    canvas.restore();
  }

  void _paintMoon(Canvas canvas, double t, double breath) {
    final moon = dial.moon;
    final pearl = moonHeart(moon);
    final color = dial.color;
    canvas.drawCircle(
      pearl,
      moon.width * (.08 + breath * .09),
      _haze..color = color.withValues(alpha: .15 + breath * .31),
    );
    drawGlint(
      canvas,
      pearl,
      moon.width * (.19 + breath * .10),
      moonlight.withValues(alpha: .28 + breath * .5),
    );
    // A few floating flecks of gold near the crescent. Fade both ends of
    // each path so that consecutive cycles meet without a visible jump.
    final dust = Paint();
    for (var i = 0; i < 9; i++) {
      final p = (t + i * .382) % 1;
      final angle = (i.isEven ? -1 : 1) * (.56 + i * .106 + p * .42);
      final center =
          moon.center +
          Offset(math.sin(angle), math.cos(angle)) *
              (moon.width * (.45 + (i % 3) * .055 + p * .06));
      final fade = math.sin(p * math.pi);
      final tint = color.withValues(alpha: .8 * fade);
      if (i % 3 == 0) {
        drawGlint(canvas, center, 3.3 * fade, tint);
      } else {
        canvas.drawCircle(center, 1.05 * fade, dust..color = tint);
      }
    }
  }

  // A new delegate also captures the final state of a paused clock.
  @override
  bool shouldRepaint(_DialLight old) => true;
}

class _Moon extends StatelessWidget {
  const _Moon();

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: .77,
          colors: [Color(0x44FFDD8F), Color(0x29031634), Colors.transparent],
          stops: [0, .58, 1],
        ),
      ),
      child: Image.asset(
        moonAsset,
        cacheWidth: 512,
        excludeFromSemantics: true,
      ),
    ),
  );
}

class _Orbit extends CustomPainter {
  const _Orbit({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Parameterize the arc so the ticks and the moving point always agree.
    Offset point(double t) => Offset(w * t, h * 4 * t * (1 - t));
    final pen = Paint()
      ..color = color.withValues(alpha: .66)
      ..strokeWidth = .85
      ..style = PaintingStyle.stroke;
    final arc = Path()..quadraticBezierTo(w / 2, h * 2, w, 0);
    canvas.drawPath(arc, pen);
    final dust = Paint()..color = color.withValues(alpha: .68);
    for (var i = 1; i < 60; i++) {
      final t = i / 60;
      final position = point(t);
      final normal = Offset.fromDirection(
        math.atan2(h * 4 * (1 - 2 * t), w) + math.pi / 2,
      );
      final major = i % 5 == 0;
      if (i == 30) {
        drawGlint(canvas, position, 7, color);
      } else if (major) {
        canvas.drawLine(position + normal * 3, position + normal * 8, pen);
      } else {
        canvas.drawCircle(position + normal * 5.5, .7, dust);
      }
    }
    for (final t in [0.0, 1.0]) {
      final end = point(t);
      canvas.drawCircle(end, 4, pen);
      drawGlint(canvas, end, 7, color);
    }
  }

  @override
  bool shouldRepaint(_Orbit old) => color != old.color;
}
