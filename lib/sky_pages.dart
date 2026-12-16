import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_widgets.dart';
import 'stary_data.dart';
import 'timer_model.dart';

class TimerPage extends StatelessWidget {
  const TimerPage({
    super.key,
    required this.layout,
    required this.timer,
    required this.taskName,
    required this.onMode,
    required this.onMenu,
    required this.onHide,
    required this.onTask,
    required this.onSettings,
    required this.onCountdown,
    required this.onToggle,
    required this.onFinish,
  });

  final SkyLayout layout;
  final FocusTimer timer;
  final String taskName;
  final VoidCallback onMode,
      onMenu,
      onHide,
      onTask,
      onSettings,
      onCountdown,
      onToggle,
      onFinish;

  @override
  Widget build(BuildContext context) {
    final g = layout;
    final ringY = g.height * .4 + g.u(17);
    final buttonsY = g.height * .6;
    final color = switch ((timer.mode, timer.phase)) {
      (TimerMode.pomodoro, PomodoroPhase.work) => const Color(0xFFFF6347),
      (TimerMode.pomodoro, PomodoroPhase.longBreak) => const Color(0xFF7777FF),
      (TimerMode.countdown, _) => const Color(0xFF8585FF),
      _ => const Color(0xFF69EC90),
    };
    final toggle = !timer.started
        ? '开始计时'
        : timer.paused
        ? '继续计时'
        : '暂停计时';
    final canEditCountdown =
        timer.mode == TimerMode.countdown && !timer.started;
    return Stack(
      children: [
        g.at(
          .146,
          g.height / 14,
          72,
          72,
          ArtButton(label: '菜单', onTap: onMenu, asset: 'option.png'),
        ),
        g.at(
          .8,
          g.height / 14,
          72,
          72,
          ArtButton(label: '隐藏界面', onTap: onHide, asset: 'hide.png'),
        ),
        g.at(
          .5,
          g.height / 14 + g.u(12),
          108,
          48,
          Semantics(
            label: '切换计时模式，${timer.mode.label}',
            button: true,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onMode,
              behavior: HitTestBehavior.opaque,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    timer.mode.label,
                    style: TextStyle(
                      fontSize: g.u(20),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, size: g.u(18)),
                ],
              ),
            ),
          ),
        ),
        g.at(
          .5,
          g.height / 4,
          162,
          57,
          Semantics(
            label: '任务：$taskName',
            button: !timer.started,
            child: GestureDetector(
              onTap: timer.started ? null : onTask,
              behavior: HitTestBehavior.opaque,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  artwork('taskName.png'),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: g.u(30)),
                      child: Text(
                        taskName,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(fontSize: g.u(20)),
                      ),
                    ),
                  ),
                  if (!timer.started)
                    Positioned(
                      right: g.u(16),
                      top: g.u(18),
                      width: g.u(20),
                      height: g.u(20),
                      child: artwork('taskNameEdit.png'),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (timer.mode == TimerMode.pomodoro)
          g.at(
            timer.started ? .747 : .815,
            g.height / 4,
            48,
            48,
            ArtButton(
              label: '番茄钟设置',
              onTap: timer.started ? null : onSettings,
              asset: 'setting.png',
            ),
          ),
        g.at(
          .5,
          ringY,
          176,
          176,
          IgnorePointer(
            child: CustomPaint(painter: _Ring(color, timer.progress, g.u(1))),
          ),
        ),
        g.at(
          .5,
          ringY,
          170,
          48,
          Semantics(
            button: canEditCountdown,
            label: canEditCountdown ? '设置倒计时' : null,
            child: GestureDetector(
              onTap: canEditCountdown ? onCountdown : null,
              behavior: HitTestBehavior.opaque,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatClock(timer.seconds),
                    style: TextStyle(
                      fontSize: g.u(33),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (timer.mode == TimerMode.pomodoro) ...[
          g.at(
            .5,
            ringY - g.u(57),
            144,
            25,
            Center(
              child: Text(
                '${timer.phase.label}中',
                style: TextStyle(color: color, fontSize: g.u(13)),
              ),
            ),
          ),
          g.at(
            .5,
            ringY + g.u(50),
            144,
            25,
            Center(
              child: Text(
                '已完成循环: ${timer.completedLoops} 次',
                style: TextStyle(fontSize: g.u(10)),
              ),
            ),
          ),
        ],
        g.at(
          .25,
          buttonsY,
          105,
          52,
          ArtButton(
            label: toggle,
            onTap: onToggle,
            asset: 'startTimer.png',
            showLabel: true,
            fontSize: g.u(14),
          ),
        ),
        g.at(
          .75,
          buttonsY,
          105,
          52,
          ArtButton(
            label: '结束计时',
            onTap: onFinish,
            asset: 'pauseTimer.png',
            showLabel: true,
            fontSize: g.u(14),
          ),
        ),
      ],
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring(this.color, this.progress, this.scale);

  final Color color;
  final double progress, scale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = 83.3 * scale;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x64FFFFFF)
      ..strokeWidth = (5 / 3) * scale;
    canvas.drawCircle(center, radius, paint);
    if (progress > 0) {
      paint
        ..color = color
        ..strokeWidth = (10 / 3) * scale
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring previous) =>
      previous.progress != progress ||
      previous.color != color ||
      previous.scale != scale;
}

class TasksPage extends StatelessWidget {
  const TasksPage({
    super.key,
    required this.layout,
    required this.data,
    required this.onAdd,
    required this.onSelect,
    required this.onComplete,
    required this.onDelete,
  });

  final SkyLayout layout;
  final StaryData data;
  final VoidCallback onAdd;
  final ValueChanged<FocusTask> onSelect, onComplete, onDelete;

  @override
  Widget build(BuildContext context) {
    final g = layout;
    return Stack(
      children: [
        g.title('任务列表'),
        g.at(
          .835,
          g.height * .19,
          48,
          48,
          ArtButton(label: '添加任务', onTap: onAdd, asset: 'add.png'),
        ),
        Positioned(
          top: g.height * .225,
          bottom: g.u(81),
          left: g.u(15),
          right: g.u(15),
          child: PagedSkyList(
            count: data.tasks.length,
            perPage: 5,
            empty: '暂无任务',
            row: (_, index) {
              final task = data.tasks[index];
              return SizedBox(
                height: g.u(83),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    artwork('taskBackground.png'),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: g.u(12)),
                      child: Row(
                        children: [
                          SizedBox(
                            width: g.u(44),
                            height: g.u(44),
                            child: ArtButton(
                              label: '完成${task.name}',
                              onTap: () => onComplete(task),
                              asset: task.completedCount > 0
                                  ? 'toggleDone.png'
                                  : 'toggleToDo.png',
                              imageSize: g.u(19),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onSelect(task),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: g.u(16),
                                      color: task.name == data.taskName
                                          ? accent
                                          : Colors.white,
                                    ),
                                  ),
                                  Text(
                                    task.reminder == null
                                        ? formatClock(task.duration ~/ 1000)
                                        : '提醒: ${formatDate(task.reminder!)}',
                                    style: TextStyle(
                                      fontSize: g.u(11),
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            width: g.u(44),
                            height: g.u(44),
                            child: ArtButton(
                              label: '删除${task.name}',
                              onTap: () => onDelete(task),
                              asset: 'ashbin.png',
                              imageSize: g.u(22),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({
    super.key,
    required this.layout,
    required this.stars,
    required this.onBack,
    required this.onDelete,
  });

  final SkyLayout layout;
  final List<SkyStar> stars;
  final VoidCallback onBack;
  final ValueChanged<SkyStar> onDelete;

  @override
  Widget build(BuildContext context) {
    final g = layout;
    final history = stars.indexed.toList()
      ..sort((a, b) {
        final byDate = b.$2.date.compareTo(a.$2.date);
        return byDate == 0 ? b.$1.compareTo(a.$1) : byDate;
      });
    return Stack(
      children: [
        g.title('历史记录'),
        g.at(
          .146,
          g.height / 14,
          72,
          72,
          ArtButton(label: '返回我的', onTap: onBack, asset: 'back.png'),
        ),
        Positioned(
          top: g.height * .17,
          bottom: g.u(22),
          left: g.u(16),
          right: g.u(16),
          child: PagedSkyList(
            count: history.length,
            perPage: 6,
            empty: '当前场景暂无历史记录',
            row: (_, index) {
              final star = history[index].$2;
              return SizedBox(
                height: g.u(69),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    artwork('taskBackground.png'),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: g.u(24)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  star.taskName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${star.date.isEmpty ? '未知日期' : star.date}　${formatClock(star.duration ~/ 1000)}',
                                  style: TextStyle(
                                    fontSize: g.u(12),
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: g.u(44),
                            height: g.u(44),
                            child: ArtButton(
                              label: '删除记录',
                              onTap: () => onDelete(star),
                              asset: 'ashbin.png',
                              imageSize: g.u(20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({
    super.key,
    required this.layout,
    required this.durations,
  });

  final SkyLayout layout;
  final Map<String, int> durations;

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final g = widget.layout;
    final entries = widget.durations.entries.toList();
    final total = entries.fold(0, (sum, entry) => sum + entry.value);
    final selected = entries.indexWhere((entry) => entry.key == _selected);
    final size = g.u(278);
    return Stack(
      children: [
        g.title('时间统计'),
        if (entries.isEmpty)
          g.at(
            .5,
            g.height / 2,
            280,
            48,
            const Center(child: Text('当前场景暂无计时数据')),
          )
        else ...[
          g.at(
            .5,
            g.height / 2,
            278,
            278,
            GestureDetector(
              onTapUp: (details) {
                final point =
                    details.localPosition - Offset(size / 2, size / 2);
                if (point.distance > size * .455) return;
                final fraction = (point.direction / (math.pi * 2) + 1) % 1;
                var end = 0.0;
                for (final entry in entries) {
                  end += entry.value / total;
                  if (fraction <= end) {
                    setState(
                      () =>
                          _selected = _selected == entry.key ? null : entry.key,
                    );
                    break;
                  }
                }
              },
              child: CustomPaint(
                painter: _PiePainter(entries, total, selected),
              ),
            ),
          ),
          Positioned(
            top: g.height / 2 + size / 2 + g.u(8),
            left: g.u(30),
            right: g.u(30),
            bottom: g.u(80),
            child: SingleChildScrollView(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: g.u(12),
                runSpacing: g.u(8),
                children: [
                  for (final (index, entry) in entries.indexed)
                    GestureDetector(
                      onTap: () => setState(
                        () => _selected = _selected == entry.key
                            ? null
                            : entry.key,
                      ),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '■ ',
                              style: TextStyle(
                                color: _PiePainter
                                    .colors[index % _PiePainter.colors.length],
                              ),
                            ),
                            TextSpan(
                              text:
                                  '${entry.key}: ${(entry.value / total * 100).toStringAsFixed(1)}%',
                            ),
                          ],
                          style: TextStyle(fontSize: g.u(12)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter(this.entries, this.total, this.selected);

  static const colors = [
    Color(0xFFFF6384),
    Color(0xFF36A2EB),
    Color(0xFFFFCE56),
    Color(0xFF4BC0C0),
    Color(0xFF9966FF),
    Color(0xFFFF9F40),
    Color(0xFFC7C7C7),
    Color(0xFF5366FF),
    Color(0xFFFF63FF),
    Color(0xFF63FF84),
  ];
  final List<MapEntry<String, int>> entries;
  final int total, selected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * .455;
    var start = 0.0;
    Offset? labelPosition;
    for (final (index, entry) in entries.indexed) {
      final angle = 2 * math.pi * entry.value / total;
      final currentRadius = radius * (index == selected ? 1.1 : 1);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: currentRadius),
        start,
        angle,
        true,
        Paint()..color = colors[index % colors.length],
      );
      if (index == selected) {
        labelPosition =
            center + Offset.fromDirection(start + angle / 2, radius * .63);
      }
      start += angle;
    }
    if (labelPosition != null) {
      final label = TextPainter(
        text: TextSpan(
          text: formatClock(entries[selected].value ~/ 1000),
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final origin = labelPosition - Offset(label.width / 2, label.height / 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (origin & label.size).inflate(4),
          const Radius.circular(5),
        ),
        Paint()..color = Colors.black87,
      );
      label.paint(canvas, origin);
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_PiePainter oldDelegate) => true;
}

class AccountPage extends StatelessWidget {
  const AccountPage({
    super.key,
    required this.layout,
    required this.data,
    required this.onImage,
    required this.onHistory,
    required this.onImport,
    required this.onExport,
  });

  final SkyLayout layout;
  final StaryData data;
  final ValueChanged<SkyImage> onImage;
  final VoidCallback onHistory, onImport, onExport;

  @override
  Widget build(BuildContext context) {
    final g = layout;
    final lower = g.height * 2 / 3;
    final upper = lower - g.u(79);
    final avatarY = math.max(
      g.height * .23,
      g.height - g.width * 1.5 + g.height * .02,
    );
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: g.width * 1.5,
          child: artwork('homeBG.png'),
        ),
        g.title('我的'),
        g.at(
          .5,
          avatarY,
          90,
          90,
          Semantics(
            button: true,
            label: '更换头像',
            child: GestureDetector(
              onTap: () => onImage(SkyImage.avatar),
              child: ClipOval(
                child: skyImage(
                  SkyImage.avatar,
                  data.images[SkyImage.avatar],
                  fit: BoxFit.cover,
                  cacheWidth: 480,
                ),
              ),
            ),
          ),
        ),
        for (final (x, y, asset, text, action)
            in <(double, double, String, String, VoidCallback)>[
              (.2, upper, 'import.png', '导入数据', onImport),
              (.5, upper, 'history.png', '历史记录', onHistory),
              (.8, upper, 'export.png', '导出数据', onExport),
              (
                .35,
                lower,
                'picture.png',
                '背景图片',
                () => onImage(SkyImage.background),
              ),
              (
                .65,
                lower,
                'xingxing.png',
                '星星图片',
                () => onImage(SkyImage.star),
              ),
            ])
          g.at(
            x,
            y,
            90,
            69,
            Semantics(
              label: text,
              button: true,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: action,
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox.square(dimension: g.u(43), child: artwork(asset)),
                    Text(text, style: TextStyle(fontSize: g.u(12))),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
