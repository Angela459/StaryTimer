import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'duration_sheet.dart';
import 'sky_glyphs.dart';
import 'sky_motion.dart';
import 'sky_pages.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';
import 'stary_data.dart';
import 'timer_model.dart';
import 'timer_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const StaryTimerApp());
}

class StaryTimerApp extends StatelessWidget {
  const StaryTimerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '星空计时器',
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: skyTheme(),
    home: const StaryHome(),
  );
}

enum _Page { tasks, timer, statistics, account, edit, history, help }

enum _SkyAction { edit, scenes, help }

class StaryHome extends StatefulWidget {
  const StaryHome({super.key});

  @override
  State<StaryHome> createState() => _StaryHomeState();
}

class _StaryHomeState extends State<StaryHome> with WidgetsBindingObserver {
  final FocusTimer _timer = FocusTimer();
  final math.Random _random = math.Random();
  late final Timer _ticker;
  Timer? _dismissNotice;
  String? _timerNotice;
  StaryStore? _store;
  StaryData? _data;
  Object? _loadError;
  _Page _page = _Page.timer;
  bool _hidden = false;
  bool _busy = false;
  SkyStar? _dragged;
  int _lastDisplayedSecond = -1;

  StaryData get data => _data!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(milliseconds: 125), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.cancel();
    _dismissNotice?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final pixels = View.of(context).physicalSize;
      final store = await StaryStore.open();
      final loaded = await store.load(
        width: pixels.width,
        height: pixels.height,
      );
      if (!mounted) return;
      setState(() {
        _store = store;
        _applyData(loaded);
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = error);
    }
  }

  void _applyData(StaryData loaded) {
    _data = loaded;
    _timer
      ..mode = loaded.mode
      ..settings = loaded.pomodoro
      ..countdownMs = loaded.countdownMs
      ..reset();
  }

  void _save() {
    unawaited(
      _store!.save(data).catchError((Object error) {
        if (mounted) _message('保存失败：${_errorText(error)}');
      }),
    );
  }

  void _message(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  String _errorText(Object error) => switch (error) {
    PlatformException(:final message) => message ?? '系统无法完成操作。',
    FormatException(:final message) => message.toString(),
    _ => error.toString(),
  };

  // Reserve the moon, clock, jade control and mountain shortcuts. Existing
  // stars retain the user's own positions, including those in older saves.
  Offset _newStarPosition() {
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.paddingOf(context);
    final usableHeight = size.height - insets.vertical;
    var best = Offset.zero;
    var bestDistance = -1.0;
    for (var i = 0; i < 24; i++) {
      final fraction = .13 + _random.nextDouble() * .70;
      final y = (insets.top + fraction * usableHeight) / size.height;
      final edge = switch (fraction) {
        < .21 => .29,
        < .285 => .075,
        < .36 => .18,
        < .41 => .24,
        < .52 => .10,
        < .60 => .19,
        < .71 => .15,
        < .78 => .30,
        _ => .50,
      };
      final side = .05 + _random.nextDouble() * (edge - .05);
      final x = _random.nextBool() ? side : 1 - side;
      var closest = double.infinity;
      for (final star in data.stars) {
        final dx = (star.x - x) * size.width;
        final dy = (star.y - y) * size.height;
        closest = math.min(closest, dx * dx + dy * dy);
        if (closest <= bestDistance) break;
      }
      if (closest > bestDistance) {
        best = Offset(x, y);
        bestDistance = closest;
        if (bestDistance >= 42 * 42) break;
      }
    }
    return best;
  }

  void _reward(int duration, {double? size}) {
    final position = _newStarPosition();
    data.stars.add(
      SkyStar(
        x: position.dx,
        y: position.dy,
        size: size ?? 10 + _random.nextDouble() * 15,
        taskName: data.taskName,
        duration: duration,
        date: formatDate(DateTime.now()),
      ),
    );
    for (final task in data.tasks) {
      if (task.name == data.taskName) {
        task.duration += duration;
        break;
      }
    }
    _save();
  }

  // On the dial, show the result beside the controls instead of covering
  // the navigation. Other screens keep their existing notification.
  void _announceTimer(String message) {
    if (_page != _Page.timer || _hidden) {
      _message(message);
      return;
    }
    _dismissNotice?.cancel();
    _timerNotice = message;
    _dismissNotice = Timer(const Duration(milliseconds: 2200), () {
      if (mounted && _timerNotice != null) setState(() => _timerNotice = null);
    });
  }

  void _tick() {
    if (!mounted ||
        _data == null ||
        _busy ||
        !_timer.started ||
        _timer.paused) {
      return;
    }
    final oldPhase = _timer.phase;
    final duration = _timer.tick();
    if (duration > 0) _reward(duration);
    if (_timer.phase != oldPhase) {
      _announceTimer(
        duration > 0
            ? '点亮一颗星，开始${_timer.phase.label}'
            : '开始${_timer.phase.label}',
      );
    } else if (duration > 0) {
      _announceTimer('倒计时完成，点亮一颗星');
    }
    final seconds = _timer.seconds;
    if (duration > 0 ||
        oldPhase != _timer.phase ||
        seconds != _lastDisplayedSecond) {
      _lastDisplayedSecond = seconds;
      setState(() {});
    }
  }

  void _navigate(_Page page) {
    if (_page == _Page.edit) _endDrag();
    setState(() {
      _page = page;
      _timerNotice = null;
      _hidden = false;
    });
  }

  bool get _canExit => _page == _Page.timer && !_hidden;

  void _back() {
    if (_hidden) {
      setState(() => _hidden = false);
    } else {
      _navigate(_page == _Page.history ? _Page.account : _Page.timer);
    }
  }

  Future<void> _skyMenu() async {
    final action = await skyChoices(context, '我的星空', [
      (_SkyAction.edit, const SkyGlyph(SkyIcon.stars), '整理星星', '拖动星星，查看专注记录'),
      (
        _SkyAction.scenes,
        const SkyGlyph(SkyIcon.mountains),
        '场景分层',
        data.currentScene,
      ),
      (_SkyAction.help, const SkyGlyph(SkyIcon.scroll), '使用指南', null),
    ]);
    if (!mounted) return;
    switch (action) {
      case _SkyAction.edit:
        _navigate(_Page.edit);
      case _SkyAction.scenes:
        await _scenes();
      case _SkyAction.help:
        _navigate(_Page.help);
      case null:
        return;
    }
  }

  Future<void> _selectMode() async {
    final mode = await skyChoices(context, '计时模式', [
      (
        TimerMode.pomodoro,
        const SkyGlyph(SkyIcon.orbit),
        '番茄钟',
        !_timer.started && _timer.mode == TimerMode.pomodoro
            ? '轻点设置专注与休息时长'
            : '专注与休息自动交替',
      ),
      (
        TimerMode.stopwatch,
        const SkyGlyph(SkyIcon.sundial),
        '正计时',
        '结束时记录专注时长',
      ),
      (
        TimerMode.countdown,
        const SkyGlyph(SkyIcon.hourglass),
        '倒计时',
        !_timer.started && _timer.mode == TimerMode.countdown
            ? '轻点设置倒计时时长'
            : '设定时长，到点自动完成',
      ),
    ], selected: _timer.mode);
    if (!mounted || mode == null) return;
    if (mode == _timer.mode) {
      if (!_timer.started && mode != TimerMode.stopwatch) await _editDuration();
      return;
    }
    if (_timer.started) {
      final change = await _confirm(
        '切换计时模式',
        '切换到「${mode.label}」将重置本次计时，未完成的时长不会记录。',
        action: '切换',
      );
      if (!mounted || !change) return;
    }
    setState(() {
      _timer.selectMode(mode);
      _timerNotice = null;
      data.mode = mode;
    });
    _save();
  }

  void _toggleTimer() {
    _tick();
    if (_timer.mode == TimerMode.countdown && _timer.countdownMs == 0) {
      unawaited(_editDuration());
      return;
    }
    setState(() {
      _timerNotice = null;
      _timer.toggle();
    });
  }

  double get _growingSize => (5 + _timer.elapsedMs / 60000).clamp(5, 25);

  void _finishTimer() {
    _tick();
    final size = math.max(10.0, _growingSize);
    final duration = _timer.finish();
    if (duration >= 1000) {
      _reward(duration, size: size);
      _announceTimer('专注已记录，点亮一颗星');
    }
    setState(() {});
  }

  Future<void> _editTaskName() async {
    final name = await _askText('设置任务名称', '任务名称', value: data.taskName);
    if (!mounted || name == null || _timer.started) return;
    setState(() => data.taskName = name);
    _save();
  }

  Future<void> _editDuration() async {
    if (_timer.started || _timer.mode == TimerMode.stopwatch) return;
    final values = await showDurationSheet(context, _timer);
    if (!mounted || values == null || _timer.started) return;
    setState(() {
      if (_timer.mode == TimerMode.countdown) {
        _timer.countdownMs = data.countdownMs =
            (values[0] * 3600 + values[1] * 60 + values[2]) * 1000;
      } else {
        _timer.settings = data.pomodoro = PomodoroSettings(
          work: values[0],
          shortBreak: values[1],
          longBreak: values[2],
          interval: values[3],
        );
      }
    });
    _save();
  }

  Future<void> _tasksAdd() async {
    final task = await showDialog<FocusTask>(
      context: context,
      builder: (_) => const _NewTaskDialog(),
    );
    if (!mounted || task == null) return;
    if (data.tasks.any((existing) => existing.name == task.name)) {
      _message('已有同名任务。');
      return;
    }
    setState(() => data.tasks.add(task));
    _save();
  }

  Future<void> _selectTask(FocusTask task) async {
    if (_timer.started && task.name != data.taskName) {
      final change = await _confirm(
        '切换任务',
        '将本次计时归入「${task.name}」并继续计时？',
        action: '切换',
      );
      if (!mounted || !change) return;
    }
    data.taskName = task.name;
    _navigate(_Page.timer);
    _save();
  }

  Future<void> _completeTask(FocusTask task) async {
    if (!await _confirm('确认完成任务', '将「${task.name}」标记为完成？') || !mounted) return;
    setState(() => task.completedCount++);
    _save();
    _message('任务已完成');
  }

  Future<void> _deleteTask(FocusTask task) async {
    if (!await _confirm('确认删除', '删除任务「${task.name}」？', action: '删除') ||
        !mounted) {
      return;
    }
    setState(() {
      data.tasks.remove(task);
      if (data.tasks.isEmpty) data.tasks.add(FocusTask(defaultTask));
      if (!_timer.started && task.name == data.taskName) {
        data.taskName = data.tasks.first.name;
      }
    });
    _save();
  }

  Future<void> _scenes() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxWidth: 520,
      maxHeight: MediaQuery.sizeOf(context).height * .82,
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, updateSheet) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Row(
                children: [
                  const Expanded(child: Text('场景分层', style: inscription)),
                  TextButton.icon(
                    onPressed: () async {
                      await _nameScene(null);
                      if (context.mounted) updateSheet(() {});
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('新建场景'),
                  ),
                ],
              ),
            ),
            for (final scene in data.scenes.entries)
              ListTile(
                selected: scene.key == data.currentScene,
                selectedTileColor: const Color(0xFF15414F),
                shape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                title: Text(
                  scene.key,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text('${scene.value.length} 颗星星'),
                leading: SkyGlyph(
                  scene.key == data.currentScene
                      ? SkyIcon.stars
                      : SkyIcon.cloud,
                ),
                onTap: () {
                  setState(() => data.currentScene = scene.key);
                  _save();
                  Navigator.pop(context);
                },
                trailing: PopupMenuButton<String>(
                  tooltip: '管理${scene.key}',
                  onSelected: (choice) async {
                    if (choice == 'rename') {
                      await _nameScene(scene.key);
                    } else {
                      await _deleteScene(scene.key);
                    }
                    if (context.mounted) updateSheet(() {});
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'rename', child: Text('重命名')),
                    PopupMenuItem(
                      value: 'delete',
                      enabled: data.scenes.length > 1,
                      child: const Text('删除'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Future<void> _nameScene(String? oldName) async {
    final name = await _askText(
      oldName == null ? '新建场景' : '重命名场景',
      '场景名称',
      value: oldName,
    );
    if (!mounted || name == null || name == oldName) return;
    if (data.scenes.containsKey(name) ||
        !StaryData.isBackupFile('scene_$name.json')) {
      _message('场景名称无效或已存在。');
      return;
    }
    setState(() {
      data.scenes[name] = oldName == null ? [] : data.scenes.remove(oldName)!;
      if (oldName == null || data.currentScene == oldName) {
        data.currentScene = name;
      }
    });
    _save();
  }

  Future<void> _deleteScene(String name) async {
    if (!await _confirm('删除场景', '删除「$name」及其中的星星和记录？', action: '删除') ||
        !mounted) {
      return;
    }
    if (data.scenes.length <= 1) return;
    setState(() {
      data.scenes.remove(name);
      if (data.currentScene == name) data.currentScene = data.scenes.keys.first;
    });
    _save();
  }

  SkyStar? _starAt(Offset point, Size size) {
    SkyStar? nearest;
    var distance = double.infinity;
    for (final star in data.stars.reversed) {
      final center = Offset(star.x * size.width, star.y * size.height);
      final radius = math.max(21, star.size * size.width / legacyWidth);
      final delta = (center - point).distance;
      if (delta <= radius && delta < distance) {
        nearest = star;
        distance = delta;
      }
    }
    return nearest;
  }

  Future<void> _starInfo(SkyStar star) async {
    final remove = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(26, 0, 26, 22),
          child: Column(
            children: [
              const SkyGlyph(SkyIcon.stars, size: 32),
              const SizedBox(height: 10),
              Text(
                star.taskName,
                textAlign: TextAlign.center,
                style: inscription.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 12),
              Text(
                formatClock(star.duration ~/ 1000),
                style: clockStyle.copyWith(fontSize: 42),
              ),
              const SizedBox(height: 8),
              Text(
                star.date.isEmpty ? '未知日期' : star.date,
                style: const TextStyle(color: mist),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      '删除记录',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('完成'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && remove == true) await _deleteStar(star);
  }

  Future<void> _deleteStar(SkyStar star) async {
    if (!await _confirm(
          '删除记录',
          '删除「${star.taskName}」的这次记录及对应星星？',
          action: '删除',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      if (!data.stars.remove(star)) return;
      for (final task in data.tasks) {
        if (task.name == star.taskName) {
          task.duration = math.max(0, task.duration - star.duration);
          break;
        }
      }
    });
    _save();
  }

  Future<void> _changeImage(SkyImage image) async {
    final option = await skyChoices(context, '更换${image.label}', [
      ('pick', const SkyGlyph(SkyIcon.mountains), '选择图片', null),
      ('reset', const SkyGlyph(SkyIcon.back), '恢复默认', null),
    ]);
    if (!mounted || option == null) return;
    await _fileAction(() async {
      final bytes = option == 'pick' ? await _store!.pickImage(image) : null;
      if (!mounted || (option == 'pick' && bytes == null)) return;
      setState(() {
        if (bytes == null) {
          data.images.remove(image);
        } else {
          data.images[image] = bytes;
        }
      });
      await _store!.save(data);
      if (mounted) _message('${image.label}已更新');
    });
  }

  Future<void> _fileAction(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) _message('操作失败：${_errorText(error)}');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _tick();
      }
    }
  }

  Future<void> _import() async {
    if (!await _confirm('导入数据', '导入备份会替换当前场景、任务、历史和自定义图片。', action: '选择备份') ||
        !mounted) {
      return;
    }
    await _fileAction(() async {
      final imported = await _store!.importZip();
      if (!mounted || imported == null) return;
      await _store!.save(imported);
      if (!mounted) return;
      setState(() => _applyData(imported));
      _message('导入数据成功');
    });
  }

  Future<void> _export() async {
    final size = View.of(context).physicalSize;
    await _fileAction(() async {
      final saved = await _store!.exportZip(data, size.width, size.height);
      if (saved && mounted) _message('数据已导出');
    });
  }

  Future<bool> _confirm(
    String title,
    String text, {
    String action = '确定',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<String?> _askText(String title, String label, {String? value}) {
    final form = GlobalKey<FormState>();
    var name = value ?? '';
    return showDialog<String>(
      context: context,
      builder: (context) {
        void submit() {
          if (form.currentState!.validate()) {
            Navigator.pop(context, name.trim());
          }
        }

        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: name,
              autofocus: true,
              decoration: InputDecoration(labelText: label),
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              onChanged: (text) => name = text,
              onFieldSubmitted: (_) => submit(),
              validator: (text) =>
                  text?.trim().isNotEmpty == true ? null : '请输入$label',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(onPressed: submit, child: const Text('确定')),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    body: _data == null
        ? Center(
            child: _loadError == null
                ? const CircularProgressIndicator()
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('无法读取星空存档'),
                        Text(
                          _errorText(_loadError!),
                          textAlign: TextAlign.center,
                        ),
                        TextButton(onPressed: _load, child: const Text('重试')),
                      ],
                    ),
                  ),
          )
        : PopScope(
            canPop: _canExit,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) _back();
            },
            child: LayoutBuilder(
              builder: (context, constraints) => _sky(constraints.biggest),
            ),
          ),
  );

  Widget _sky(Size size) {
    final editing = _page == _Page.edit;
    final timerVisible = !_hidden && _page == _Page.timer;

    return Stack(
      fit: StackFit.expand,
      children: [
        SkyBackdrop(image: data.images[SkyImage.background]),
        StarField(
          stars: data.stars,
          image: data.images[SkyImage.star],
          moonVisible: timerVisible,
          growingSize:
              timerVisible &&
                  _timer.mode == TimerMode.stopwatch &&
                  _timer.started
              ? math.max(10.0, _growingSize)
              : null,
        ),
        if (_hidden)
          Semantics(
            label: '显示界面',
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _back,
            ),
          )
        else if (editing)
          _body(size)
        else ...[
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0x72000E21),
                    timerVisible ? Colors.transparent : const Color(0x80001128),
                    timerVisible ? Colors.transparent : const Color(0x73000F21),
                    const Color(0xB0000E22),
                  ],
                  stops: const [0, .22, .8, 1],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SkyReveal(key: ValueKey(_page), child: _body(size)),
              ),
            ),
          ),
        ],
        if (_busy)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x66041429),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  Widget _body(Size size) => switch (_page) {
    _Page.timer => TimerPage(
      timer: _timer,
      notice: _timerNotice,
      taskName: data.taskName,
      onMode: _selectMode,
      onMenu: _skyMenu,
      onHide: () => setState(() => _hidden = true),
      onTask: _editTaskName,
      onDuration: _editDuration,
      onToggle: _toggleTimer,
      onFinish: _finishTimer,
      onTasks: () => _navigate(_Page.tasks),
      onStatistics: () => _navigate(_Page.statistics),
      onAccount: () => _navigate(_Page.account),
    ),
    _Page.tasks => TasksPage(
      onBack: _back,
      data: data,
      onAdd: _tasksAdd,
      onSelect: _selectTask,
      onComplete: _completeTask,
      onDelete: _deleteTask,
    ),
    _Page.statistics => StatisticsPage(
      onBack: _back,
      durations: data.taskDurations,
      scene: data.currentScene,
    ),
    _Page.account => AccountPage(
      onBack: _back,
      data: data,
      onImage: _changeImage,
      onScenes: _scenes,
      onImport: _import,
      onExport: _export,
      onHistory: () => _navigate(_Page.history),
    ),
    _Page.history => HistoryPage(
      stars: data.stars,
      onBack: _back,
      onDelete: _deleteStar,
    ),
    _Page.edit => _editSky(size),
    _Page.help => GuidePage(onBack: _back),
  };

  Widget _editSky(Size size) => Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (event) {
            final star = _starAt(event.localPosition, size);
            if (star != null) unawaited(_starInfo(star));
          },
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (event) => _dragged = _starAt(event.localPosition, size),
          onPanUpdate: (event) {
            final star = _dragged;
            if (star == null) return;
            final marginX = math.max(star.size / legacyWidth, 14 / size.width);
            final marginY = math.min(.45, marginX * size.width / size.height);
            setState(() {
              star.x = (event.localPosition.dx / size.width).clamp(
                marginX,
                1 - marginX,
              );
              star.y = (event.localPosition.dy / size.height).clamp(
                marginY,
                1 - marginY,
              );
            });
          },
          onPanEnd: (_) => _endDrag(),
          onPanCancel: _endDrag,
        ),
      ),
      SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: IgnorePointer(
                    child: Text(
                      data.currentScene,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: inscription,
                    ),
                  ),
                ),
                Semantics(
                  label: '完成星空编辑',
                  button: true,
                  excludeSemantics: true,
                  child: FilledButton(
                    onPressed: _back,
                    child: const Text('完成'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (_dragged == null)
        IgnorePointer(
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
                child: SkyPanel(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Text(
                      data.stars.isEmpty ? '完成一次专注，点亮第一颗星' : '拖动星星调整位置，轻点查看记录',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: moonlight),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  void _endDrag() {
    if (_dragged == null) return;
    setState(() => _dragged = null);
    _save();
  }
}

class _NewTaskDialog extends StatefulWidget {
  const _NewTaskDialog();

  @override
  State<_NewTaskDialog> createState() => _NewTaskDialogState();
}

class _NewTaskDialogState extends State<_NewTaskDialog> {
  final _form = GlobalKey<FormState>();
  String _name = '';
  DateTime? _reminder;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('添加任务'),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            autofocus: true,
            maxLength: 60,
            decoration: const InputDecoration(labelText: '任务名称'),
            onChanged: (value) => _name = value.trim(),
            validator: (_) => _name.isEmpty ? '请输入任务名称' : null,
          ),
          TextButton.icon(
            onPressed: () async {
              final today = DateTime.now();
              final selected = await showDatePicker(
                context: context,
                initialDate: _reminder ?? today,
                firstDate: DateTime(today.year - 1),
                lastDate: DateTime(today.year + 20),
                helpText: '选择提醒日期',
                cancelText: '取消',
                confirmText: '确定',
              );
              if (mounted && selected != null) {
                setState(() => _reminder = selected);
              }
            },
            icon: const Icon(Icons.calendar_today, size: 17),
            label: Text(
              _reminder == null ? '选择提醒日期（可选）' : formatDate(_reminder!),
            ),
          ),
          if (_reminder != null)
            TextButton(
              onPressed: () => setState(() => _reminder = null),
              child: const Text('清除日期'),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, FocusTask(_name, reminder: _reminder));
          }
        },
        child: const Text('确定'),
      ),
    ],
  );
}
