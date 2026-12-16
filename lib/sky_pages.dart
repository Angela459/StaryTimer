import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'sky_glyphs.dart';
import 'sky_motion.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';
import 'stary_data.dart';
import 'timer_model.dart';

const _insets = EdgeInsets.fromLTRB(20, 8, 20, 22);

class TasksPage extends StatelessWidget {
  const TasksPage({
    super.key,
    required this.onBack,
    required this.data,
    required this.onAdd,
    required this.onSelect,
    required this.onComplete,
    required this.onDelete,
  });

  final VoidCallback onBack;
  final StaryData data;
  final VoidCallback onAdd;
  final ValueChanged<FocusTask> onSelect, onComplete, onDelete;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SkyHeader(
        '任务列表',
        onBack: onBack,
        trailing: IconButton(
          tooltip: '添加任务',
          onPressed: onAdd,
          icon: const SkyGlyph(SkyIcon.add),
        ),
      ),
      Expanded(
        child: ListView.separated(
          padding: _insets,
          itemCount: data.tasks.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final task = data.tasks[index];
            final selected = task.name == data.taskName;
            final completed = task.completedCount > 0;
            return SkyReveal(
              key: ObjectKey(task),
              order: index + 1,
              child: SkyPanel(
                selected: selected,
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: '完成${task.name}',
                      onPressed: () => onComplete(task),
                      icon: _CompletionMark(task.completedCount),
                    ),
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: selected,
                        hint: '选为计时任务',
                        child: InkWell(
                          onTap: () => onSelect(task),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 17),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: inscription.copyWith(
                                    color: selected ? gold : moonlight,
                                    fontSize: 18,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                DefaultTextStyle(
                                  style: const TextStyle(
                                    color: mist,
                                    fontSize: 12,
                                    height: 1.4,
                                  ),
                                  child: Wrap(
                                    spacing: 12,
                                    runSpacing: 4,
                                    children: [
                                      Text(formatClock(task.duration ~/ 1000)),
                                      if (completed)
                                        SkySwitcher(
                                          child: Text(
                                            '完成 ${task.completedCount} 次',
                                            key: ValueKey(task.completedCount),
                                            style: const TextStyle(color: jade),
                                          ),
                                        ),
                                      if (task.reminder != null)
                                        Text(
                                          '提醒 ${formatDate(task.reminder!)}',
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: '删除${task.name}',
                      onPressed: () => onDelete(task),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: mist,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _CompletionMark extends StatefulWidget {
  const _CompletionMark(this.count);
  final int count;

  @override
  State<_CompletionMark> createState() => _CompletionMarkState();
}

class _CompletionMarkState extends State<_CompletionMark>
    with SingleTickerProviderStateMixin {
  late final _stroke = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    value: 1,
  );

  @override
  void didUpdateWidget(_CompletionMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.count > oldWidget.count &&
        !MediaQuery.disableAnimationsOf(context)) {
      _stroke.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _stroke.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: const Size.square(32),
      painter: _CheckPainter(
        widget.count > 0,
        MediaQuery.disableAnimationsOf(context)
            ? const AlwaysStoppedAnimation(1.0)
            : _stroke,
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.done, this.stroke) : super(repaint: stroke);
  final bool done;
  final Animation<double> stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..color = done ? gold : mist;
    if (!done) {
      canvas.drawCircle(center, 9.5, pen);
      return;
    }
    final progress = const Interval(
      .12,
      .68,
      curve: Curves.easeOutCubic,
    ).transform(stroke.value);
    final spark = const Interval(
      .36,
      1,
      curve: Curves.easeOut,
    ).transform(stroke.value);
    final pulse = math.sin(progress * math.pi);
    canvas.drawCircle(
      center,
      10 + pulse,
      Paint()..color = Color.lerp(panel, const Color(0xFF126566), progress)!,
    );
    canvas.drawCircle(center, 10 + pulse, pen);
    final check = Path()
      ..moveTo(10.8, 16)
      ..lineTo(14.6, 20)
      ..lineTo(22.2, 11.6);
    final ink = check.computeMetrics().first;
    canvas.drawPath(
      ink.extractPath(0, ink.length * progress),
      pen
        ..color = moonlight
        ..strokeWidth = 2.1,
    );
    if (spark > 0 && spark < 1) {
      for (var i = 0; i < 4; i++) {
        final pos =
            center + Offset.fromDirection(i * math.pi / 2 - .7, 11 + spark * 7);
        drawGlint(
          canvas,
          pos,
          4 * math.sin(spark * math.pi),
          i.isEven ? gold : jade,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.done != done || old.stroke != stroke;
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({
    super.key,
    required this.stars,
    required this.onBack,
    required this.onDelete,
  });

  final List<SkyStar> stars;
  final VoidCallback onBack;
  final ValueChanged<SkyStar> onDelete;

  @override
  Widget build(BuildContext context) {
    final history = stars.indexed.toList()
      ..sort((a, b) {
        final byDate = b.$2.date.compareTo(a.$2.date);
        return byDate == 0 ? b.$1.compareTo(a.$1) : byDate;
      });
    return Column(
      children: [
        SkyHeader('历史记录', backLabel: '返回我的', onBack: onBack),
        Expanded(
          child: history.isEmpty
              ? const Center(
                  child: Text('当前场景暂无历史记录', style: TextStyle(color: mist)),
                )
              : ListView.builder(
                  padding: _insets,
                  itemCount: history.length,
                  itemBuilder: (_, index) {
                    final star = history[index].$2;
                    final firstOnDay =
                        index == 0 || history[index - 1].$2.date != star.date;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (firstOnDay)
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              6,
                              index == 0 ? 0 : 14,
                              0,
                              10,
                            ),
                            child: Text(
                              star.date.isEmpty ? '未知日期' : star.date,
                              style: const TextStyle(
                                color: gold,
                                fontSize: 14,
                                shadows: starlight,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: SkyPanel(
                            child: ListTile(
                              contentPadding: const EdgeInsets.only(
                                left: 18,
                                right: 4,
                              ),
                              leading: const SkyGlyph(SkyIcon.stars, size: 23),
                              title: Text(
                                star.taskName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                formatClock(star.duration ~/ 1000),
                              ),
                              trailing: IconButton(
                                tooltip: '删除记录',
                                onPressed: () => onDelete(star),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: mist,
                                  size: 20,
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
    );
  }
}

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({
    super.key,
    required this.onBack,
    required this.durations,
    required this.scene,
  });

  final VoidCallback onBack;
  final Map<String, int> durations;
  final String scene;

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage>
    with TickerProviderStateMixin {
  String? _selected, _previous;
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 920),
  );
  late final _highlight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || widget.durations.isEmpty) {
      _sweep.value = 1;
      _highlight.value = 1;
    } else if (_sweep.isDismissed) {
      _sweep.forward();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    _highlight.dispose();
    super.dispose();
  }

  void _select(String? name) {
    if (_selected == null && name == null) return;
    setState(() {
      _previous = _selected;
      _selected = name == _selected ? null : name;
    });
    if (!MediaQuery.disableAnimationsOf(context)) _highlight.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.durations.entries.toList();
    final total = entries.fold(0, (sum, entry) => sum + entry.value);
    final selected = entries.indexWhere((entry) => entry.key == _selected);
    final previous = entries.indexWhere((entry) => entry.key == _previous);
    final chartSize = math.min(246.0, MediaQuery.sizeOf(context).width * .62);
    return Column(
      children: [
        SkyHeader('时间统计', onBack: widget.onBack),
        Expanded(
          child: ListView(
            padding: _insets,
            children: [
              Text(
                widget.scene,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: mist,
                  fontSize: 14,
                  shadows: starlight,
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: SizedBox.square(
                  dimension: chartSize,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      final point =
                          details.localPosition -
                          Offset(chartSize / 2, chartSize / 2);
                      if (point.distance < chartSize * .33) {
                        _select(null);
                        return;
                      }
                      if (point.distance > chartSize / 2) return;
                      final fraction =
                          (point.direction / (math.pi * 2) + 1.25) % 1;
                      var end = 0.0;
                      for (final entry in entries) {
                        end += entry.value / total;
                        if (fraction <= end) {
                          _select(entry.key);
                          break;
                        }
                      }
                    },
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _TimeChart(
                          entries,
                          total,
                          selected,
                          previous,
                          _sweep,
                          _highlight,
                        ),
                        child: FractionallySizedBox(
                          widthFactor: .64,
                          child: SkySwitcher(
                            child: Column(
                              key: ValueKey(_selected),
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  selected < 0
                                      ? '总专注时长'
                                      : entries[selected].key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: inscription.copyWith(
                                    color: gold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    formatClock(
                                      (selected < 0
                                              ? total
                                              : entries[selected].value) ~/
                                          1000,
                                    ),
                                    style: clockStyle.copyWith(fontSize: 35),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              if (entries.isEmpty)
                const Text(
                  '当前场景暂无计时数据',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: mist),
                )
              else
                SkyPanel(
                  child: Column(
                    children: [
                      for (final (index, entry) in entries.indexed)
                        ListTile(
                          selected: selected == index,
                          selectedTileColor: const Color(0x19FFE0AD),
                          onTap: () => _select(entry.key),
                          leading: AnimatedScale(
                            scale: selected == index ? 1.4 : 1,
                            duration: motionDuration(context, 250),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              Icons.circle,
                              size: 11,
                              color: _TimeChart.color(index),
                            ),
                          ),
                          minLeadingWidth: 12,
                          title: Text(
                            entry.key,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(formatClock(entry.value ~/ 1000)),
                          trailing: Text(
                            '${(entry.value / total * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(
                              color: moonlight,
                              fontSize: 15,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TimeChart extends CustomPainter {
  _TimeChart(
    this.entries,
    this.total,
    this.selected,
    this.previous,
    this.reveal,
    this.highlight,
  ) : super(repaint: Listenable.merge([reveal, highlight]));

  static const _colors = [
    gold,
    jade,
    Color(0xFF72A5EA),
    Color(0xFFE29D81),
    Color(0xFFAE9FD9),
    Color(0xFF4AA7B6),
    Color(0xFFA9CAA1),
  ];
  static Color color(int index) => _colors[index % _colors.length];

  final List<MapEntry<String, int>> entries;
  final int total, selected, previous;
  final Animation<double> reveal, highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * .435;
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final pen = Paint()..color = glass;
    canvas.drawCircle(center, radius, pen);
    pen
      ..style = PaintingStyle.stroke
      ..color = goldLine
      ..strokeWidth = 1;
    canvas.drawCircle(center, radius, pen);
    for (var i = 0; i < 60; i++) {
      final dir = Offset.fromDirection(i * math.pi / 30);
      final pos = center + dir * (size.width * .493);
      if (i % 15 == 0) {
        drawGlint(canvas, pos, 5, gold);
      } else {
        canvas.drawLine(
          pos - dir * (i % 5 == 0 ? 4 : 2),
          pos,
          pen..color = gold.withValues(alpha: .72),
        );
      }
    }
    if (total <= 0) return;
    final seen = Curves.easeInOutCubic.transform(reveal.value);
    final mix = Curves.easeOutCubic.transform(highlight.value);
    final head = math.pi * 2 * seen - math.pi / 2;
    var start = -math.pi / 2;
    for (final (index, entry) in entries.indexed) {
      if (start >= head) break;
      final sweep = 2 * math.pi * entry.value / total;
      final gap = entries.length == 1 ? 0.0 : math.min(.025, sweep * .2);
      final visible = math.min(sweep, head - start) - gap;
      final emphasis =
          (previous == index ? 1 - mix : 0.0) + (selected == index ? mix : 0.0);
      final dim =
          (previous >= 0 && previous != index ? 1 - mix : 0.0) +
          (selected >= 0 && selected != index ? mix : 0.0);
      pen
        ..color = color(index).withValues(alpha: 1 - .55 * dim)
        ..strokeWidth = size.width * (.061 + .033 * emphasis);
      if (visible > 0) {
        canvas.drawArc(bounds, start + gap / 2, visible, false, pen);
      }
      start += sweep;
    }
    if (!reveal.isCompleted) {
      final point = center + Offset.fromDirection(head, radius);
      final fade = math.sin(math.pi * reveal.value);
      canvas.drawCircle(
        point,
        10 * fade,
        Paint()
          ..color = gold.withValues(alpha: .85 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      drawGlint(canvas, point, 14 * fade, moonlight);
    }
  }

  @override
  bool shouldRepaint(_TimeChart old) =>
      old.entries != entries ||
      old.selected != selected ||
      old.previous != previous;
}

class AccountPage extends StatelessWidget {
  const AccountPage({
    super.key,
    required this.onBack,
    required this.data,
    required this.onImage,
    required this.onHistory,
    required this.onScenes,
    required this.onImport,
    required this.onExport,
  });

  final VoidCallback onBack;
  final StaryData data;
  final ValueChanged<SkyImage> onImage;
  final VoidCallback onHistory, onScenes, onImport, onExport;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SkyHeader('我的', onBack: onBack),
      Expanded(
        child: ListView(
          padding: _insets,
          children: [
            Center(
              child: Semantics(
                label: '更换头像',
                button: true,
                child: GestureDetector(
                  onTap: () => onImage(SkyImage.avatar),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: gold),
                          color: midnight,
                        ),
                        child: ClipOval(
                          child: skyImage(
                            data.images[SkyImage.avatar],
                            fit: BoxFit.cover,
                            defaultAlignment: Alignment.bottomCenter,
                            cacheWidth: 480,
                          ),
                        ),
                      ),
                      const CircleAvatar(
                        radius: 13,
                        backgroundColor: gold,
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 16,
                          color: midnight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '当前场景　·　${data.stars.length} 颗星星',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: moonlight,
                shadows: starlight,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            SkyReveal(
              order: 1,
              child: SkyPanel(
                child: Column(
                  children: [
                    _AccountRow(
                      const SkyGlyph(SkyIcon.cloud),
                      '场景分层',
                      onScenes,
                      detail: data.currentScene,
                    ),
                    _AccountRow(
                      const SkyGlyph(SkyIcon.scroll),
                      '历史记录',
                      onHistory,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SkyReveal(
              order: 2,
              child: SkyPanel(
                child: Column(
                  children: [
                    for (final (image, icon) in [
                      (SkyImage.background, const SkyGlyph(SkyIcon.mountains)),
                      (SkyImage.star, const SkyGlyph(SkyIcon.stars)),
                    ])
                      _AccountRow(
                        icon,
                        image.label,
                        () => onImage(image),
                        detail: data.images.containsKey(image)
                            ? '自定义'
                            : image == SkyImage.star
                            ? '四芒星'
                            : '青金星河',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SkyReveal(
              order: 3,
              child: SkyPanel(
                child: Column(
                  children: [
                    _AccountRow(
                      const SkyGlyph(SkyIcon.upload),
                      '导出数据',
                      onExport,
                    ),
                    _AccountRow(
                      const SkyGlyph(SkyIcon.download),
                      '导入数据',
                      onImport,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _AccountRow extends StatelessWidget {
  const _AccountRow(this.icon, this.label, this.onTap, {this.detail});

  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final String? detail;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: icon,
    minLeadingWidth: 22,
    title: Row(
      children: [
        Text(label),
        if (detail != null) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              detail!,
              maxLines: 1,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: mist, fontSize: 13),
            ),
          ),
        ],
      ],
    ),
    trailing: const Icon(Icons.chevron_right, size: 19, color: mist),
  );
}

class GuidePage extends StatelessWidget {
  const GuidePage({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SkyHeader('使用指南', onBack: onBack),
      Expanded(
        child: ListView(
          padding: _insets,
          children: [
            for (final (icon, title, description) in const [
              (
                SkyIcon.sundial,
                '选择计时方式',
                '轻点弯月下方的模式名称，选择番茄钟、正计时或倒计时。开始前，轻点时间数字可选常用时长，也可以直接输入。',
              ),
              (
                SkyIcon.scroll,
                '选择任务',
                '轻点时间下方的任务名称可以修改它。也可以轻点左下角的「任务」，从列表里选择一项开始专注。',
              ),
              (
                SkyIcon.stars,
                '点亮星星',
                '完成一轮番茄专注或倒计时，就会点亮一颗星。番茄钟下方的菱形也会变成星星。休息时间不计入专注时长。正计时满一秒后，轻点「结束计时」收下星星。',
              ),
              (
                SkyIcon.eye,
                '欣赏与整理星空',
                '轻点右上角的眼睛隐藏界面，再轻点屏幕恢复。轻点左上角的「星空」，进入「整理星星」，拖动星星调整位置，轻点查看或删除记录。',
              ),
              (SkyIcon.cloud, '切换场景', '在「场景分层」中创建不同的星空。每个场景各自保存星星、历史记录和时间统计。'),
              (
                SkyIcon.orbit,
                '查看统计与备份',
                '在时间统计里轻点圆环或任务，查看专注时长和占比。在「我的」里可以更换图片、查看历史、导入和导出数据。',
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SkyPanel(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    leading: SkyGlyph(icon),
                    title: Text(title, style: const TextStyle(color: gold)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        description,
                        style: const TextStyle(height: 1.6),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
