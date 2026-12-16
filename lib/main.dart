import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'sky_pages.dart';
import 'sky_widgets.dart';
import 'stary_data.dart';
import 'timer_model.dart';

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
    theme: ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF080D19),
      dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF141F33)),
    ),
    home: const StaryHome(),
  );
}

enum _Page { tasks, timer, statistics, account, edit, history, help }

enum _Menu { main, timers }

class StaryHome extends StatefulWidget {
  const StaryHome({super.key});

  @override
  State<StaryHome> createState() => _StaryHomeState();
}

class _StaryHomeState extends State<StaryHome> with WidgetsBindingObserver {
  final FocusTimer _timer = FocusTimer();
  final math.Random _random = math.Random();
  late final Timer _ticker;
  StaryStore? _store;
  StaryData? _data;
  Object? _loadError;
  _Page _page = _Page.timer;
  _Menu? _menu;
  bool _hidden = false;
  bool _busy = false;
  SkyStar? _dragged;
  int _lastDisplayedSecond = -1;
  final PageController _helpController = PageController();
  int _helpPage = 0;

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
    _helpController.dispose();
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

  void _reward(int duration, {double? size}) {
    data.stars.add(
      SkyStar(
        x: .1 + _random.nextDouble() * .8,
        y: .1 + _random.nextDouble() * .8,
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
      _message('开始${_timer.phase.label}');
    } else if (duration > 0) {
      _message('恭喜完成！');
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
    setState(() {
      _page = page;
      _menu = null;
      _hidden = false;
      if (page == _Page.help) _helpPage = 0;
    });
  }

  bool get _canExit => _page == _Page.timer && !_hidden && _menu == null;

  void _back() {
    if (_hidden || _menu != null) {
      setState(() {
        _hidden = false;
        _menu = null;
      });
    } else {
      _navigate(_page == _Page.history ? _Page.account : _Page.timer);
    }
  }

  void _chooseMode(TimerMode mode) {
    setState(() {
      _timer.selectMode(mode);
      data.mode = mode;
      _menu = null;
    });
    _save();
  }

  void _toggleTimer() {
    _tick();
    if (_timer.mode == TimerMode.countdown && _timer.countdownMs == 0) {
      unawaited(_editCountdown());
      return;
    }
    setState(_timer.toggle);
  }

  double get _growingSize => (5 + _timer.elapsedMs / 60000).clamp(5, 25);

  void _finishTimer() {
    _tick();
    final size = math.max(10.0, _growingSize);
    final duration = _timer.finish();
    if (duration >= 1000) {
      _reward(duration, size: size);
      _message('恭喜完成！');
    }
    setState(() {});
  }

  Future<void> _editTaskName() async {
    final name = await _askText('设置任务名称', '任务名称', value: data.taskName);
    if (!mounted || name == null || _timer.started) return;
    setState(() => data.taskName = name);
    _save();
  }

  Future<void> _editCountdown() async {
    final seconds = _timer.countdownMs ~/ 1000;
    final values = await _numbers('设置倒计时', [
      ('小时', seconds ~/ 3600, 0, 99),
      ('分钟', seconds ~/ 60 % 60, 0, 59),
      ('秒钟', seconds % 60, 0, 59),
    ]);
    if (!mounted || values == null || _timer.started) return;
    final duration = (values[0] * 3600 + values[1] * 60 + values[2]) * 1000;
    if (duration == 0) {
      _message('请设置大于零的倒计时时长。');
      return;
    }
    setState(() => _timer.countdownMs = data.countdownMs = duration);
    _save();
  }

  Future<void> _editPomodoro() async {
    final current = _timer.settings;
    final values = await _numbers('番茄钟设置', [
      ('工作时长（分钟）', current.work, 1, 999),
      ('短休息（分钟）', current.shortBreak, 1, 999),
      ('长休息（分钟）', current.longBreak, 1, 999),
      ('长休息间隔（次数）', current.interval, 1, 999),
    ]);
    if (!mounted || values == null || _timer.started) return;
    setState(
      () => _timer.settings = data.pomodoro = PomodoroSettings(
        work: values[0],
        shortBreak: values[1],
        longBreak: values[2],
        interval: values[3],
      ),
    );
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

  void _selectTask(FocusTask task) {
    setState(() => data.taskName = task.name);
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

  Future<void> _scenes() async {
    setState(() => _menu = null);
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => AlertDialog(
          title: const Text('场景分层'),
          content: SizedBox(
            width: 300,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final name in data.scenes.keys)
                  ListTile(
                    selected: name == data.currentScene,
                    title: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    leading: Icon(
                      name == data.currentScene
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    onTap: () {
                      setState(() => data.currentScene = name);
                      _save();
                      Navigator.pop(context);
                    },
                    trailing: PopupMenuButton<String>(
                      tooltip: '管理$name',
                      onSelected: (choice) async {
                        if (choice == 'rename') {
                          await _nameScene(name);
                        } else {
                          await _deleteScene(name);
                        }
                        if (context.mounted) updateDialog(() {});
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'rename',
                          child: Text('重命名'),
                        ),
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
          actions: [
            TextButton(
              onPressed: () async {
                await _nameScene(null);
                if (context.mounted) updateDialog(() {});
              },
              child: const Text('新建场景'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        ),
      ),
    );
  }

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
    for (final star in data.stars.reversed) {
      final center = Offset(star.x * size.width, star.y * size.height);
      if ((center - point).distance <=
          math.max(13, star.size * size.width / legacyWidth)) {
        return star;
      }
    }
    return null;
  }

  Future<void> _starInfo(SkyStar star) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('星星信息'),
        content: Text(
          '任务名称：${star.taskName}\n\n计时时长：${formatClock(star.duration ~/ 1000)}'
          '\n\n完成日期：${star.date.isEmpty ? '未知日期' : star.date}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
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
    final option = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('更换${image.label}'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'pick'),
            child: const Text('选择图片'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'reset'),
            child: const Text('恢复默认'),
          ),
        ],
      ),
    );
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

  Future<String?> _askText(String title, String label, {String? value}) =>
      showDialog<String>(
        context: context,
        builder: (_) => _InputDialog<String>(
          title: title,
          fields: [(label, value ?? '', null, null)],
          value: (values) => values.single.trim(),
        ),
      );

  Future<List<int>?> _numbers(
    String title,
    List<(String, int, int, int)> fields,
  ) => showDialog<List<int>>(
    context: context,
    builder: (_) => _InputDialog<List<int>>(
      title: title,
      fields: [
        for (final (label, value, min, max) in fields)
          (label, '$value', min, max),
      ],
      value: (values) => values.map(int.parse).toList(),
    ),
  );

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
              builder: (context, constraints) =>
                  _sky(SkyLayout(constraints.biggest)),
            ),
          ),
  );

  Widget _sky(SkyLayout g) {
    final visible = !_hidden && _page != _Page.edit && _page != _Page.help;
    final showNavigation = visible && _page != _Page.history;
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: skyImage(
            SkyImage.background,
            data.images[SkyImage.background],
            cacheWidth: 1500,
          ),
        ),
        StarField(
          stars: data.stars,
          image: data.images[SkyImage.star],
          growingSize:
              visible &&
                  _page == _Page.timer &&
                  _timer.mode == TimerMode.stopwatch &&
                  _timer.started
              ? math.max(10.0, _growingSize)
              : null,
        ),
        if (visible)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: g.width * .3,
            child: artwork('topBar.png'),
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
        else
          _body(g),
        if (showNavigation)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: g.u(90) + inset,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(child: artwork('bottomBar.png')),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: g.u(12) + inset,
                  height: g.u(56),
                  child: Row(
                    children: [
                      for (final (page, name, asset) in [
                        (_Page.tasks, '任务列表', 'task.png'),
                        (_Page.timer, '计时器', 'beginTimer.png'),
                        (_Page.statistics, '时间统计', 'numerical.png'),
                        (_Page.account, '我的', 'account.png'),
                      ])
                        Expanded(
                          child: ArtButton(
                            label: name,
                            onTap: () => _navigate(page),
                            asset: asset,
                            imageSize: g.u(36),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (_menu != null) ...[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _back,
            ),
          ),
          _dropdown(g),
        ],
        if (_busy)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x33000000),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  Widget _body(SkyLayout g) => switch (_page) {
    _Page.timer => TimerPage(
      layout: g,
      timer: _timer,
      taskName: data.taskName,
      onMode: () => setState(() => _menu = _Menu.timers),
      onMenu: () => setState(() => _menu = _Menu.main),
      onHide: () => setState(() => _hidden = true),
      onTask: _editTaskName,
      onSettings: _editPomodoro,
      onCountdown: _editCountdown,
      onToggle: _toggleTimer,
      onFinish: _finishTimer,
    ),
    _Page.tasks => TasksPage(
      layout: g,
      data: data,
      onAdd: _tasksAdd,
      onSelect: _selectTask,
      onComplete: _completeTask,
      onDelete: _deleteTask,
    ),
    _Page.statistics => StatisticsPage(
      layout: g,
      durations: data.taskDurations,
    ),
    _Page.account => AccountPage(
      layout: g,
      data: data,
      onImage: _changeImage,
      onImport: _import,
      onExport: _export,
      onHistory: () => _navigate(_Page.history),
    ),
    _Page.history => HistoryPage(
      layout: g,
      stars: data.stars,
      onBack: _back,
      onDelete: _deleteStar,
    ),
    _Page.edit => _editSky(g),
    _Page.help => PageView.builder(
      controller: _helpController,
      itemCount: 6,
      onPageChanged: (index) => _helpPage = index,
      itemBuilder: (_, index) => Semantics(
        label: '帮助第 ${index + 1} 步，共 6 步。点击继续。',
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_helpPage == 5) {
              _back();
            } else {
              _helpController.nextPage(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
              );
            }
          },
          child: ColoredBox(
            color: Colors.black,
            child: artwork('step${index + 1}.jpg', fit: BoxFit.contain),
          ),
        ),
      ),
    ),
  };

  Widget _editSky(SkyLayout g) => Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTapDown: (event) {
            final star = _starAt(event.localPosition, g.size);
            if (star != null) {
              _dragged = star;
            }
          },
          onDoubleTap: () {
            final star = _dragged;
            _dragged = null;
            if (star != null) unawaited(_starInfo(star));
          },
          onDoubleTapCancel: () => _dragged = null,
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: (event) =>
              _dragged = _starAt(event.localPosition, g.size),
          onPanUpdate: (event) {
            final star = _dragged;
            if (star == null) return;
            final marginX = star.size / legacyWidth;
            final marginY = marginX * g.width / g.height;
            setState(() {
              star.x = (event.localPosition.dx / g.width).clamp(
                marginX,
                1 - marginX,
              );
              star.y = (event.localPosition.dy / g.height).clamp(
                marginY,
                1 - marginY,
              );
            });
          },
          onPanEnd: (_) => _endDrag(),
          onPanCancel: _endDrag,
        ),
      ),
      g.at(
        .146,
        g.height / 14,
        72,
        72,
        ArtButton(label: '完成星空编辑', onTap: _back, asset: 'back.png'),
      ),
    ],
  );

  void _endDrag() {
    if (_dragged == null) return;
    _dragged = null;
    _save();
  }

  Widget _dropdown(SkyLayout g) {
    final timerModes = _menu == _Menu.timers;
    return Positioned(
      top: g.height / 14 + g.u(32),
      left: g.u(timerModes ? 124 : 12),
      width: g.u(112),
      height: g.u(114),
      child: Stack(
        fit: StackFit.expand,
        children: [
          artwork(timerModes ? 'timerMode.png' : 'menu.png'),
          Column(
            children: [
              for (final (label, selected, action)
                  in <(String, bool, VoidCallback)>[
                    if (timerModes)
                      for (final mode in TimerMode.values)
                        (
                          mode.label,
                          mode == _timer.mode,
                          () => _chooseMode(mode),
                        )
                    else ...[
                      ('编辑', false, () => _navigate(_Page.edit)),
                      ('分层', false, _scenes),
                      ('帮助', false, () => _navigate(_Page.help)),
                    ],
                  ])
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: action,
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(
                          color: selected ? accent : Colors.white,
                          fontSize: g.u(13),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InputDialog<T> extends StatefulWidget {
  const _InputDialog({
    required this.title,
    required this.fields,
    required this.value,
  });

  final String title;
  final List<(String, String, int?, int?)> fields;
  final T Function(List<String>) value;

  @override
  State<_InputDialog<T>> createState() => _InputDialogState<T>();
}

class _InputDialogState<T> extends State<_InputDialog<T>> {
  final _form = GlobalKey<FormState>();
  late final List<String> _values = widget.fields
      .map((field) => field.$2)
      .toList();

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, widget.value(_values));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, (label, initial, min, max))
                in widget.fields.indexed)
              TextFormField(
                initialValue: initial,
                decoration: InputDecoration(labelText: label),
                keyboardType: min != null
                    ? TextInputType.number
                    : TextInputType.text,
                inputFormatters: min != null
                    ? [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ]
                    : [LengthLimitingTextInputFormatter(60)],
                autofocus: index == 0,
                onChanged: (value) => _values[index] = value,
                onFieldSubmitted: (_) {
                  if (widget.fields.length == 1) _submit();
                },
                validator: (value) {
                  if (min == null) {
                    return value?.trim().isNotEmpty == true
                        ? null
                        : '请输入$label';
                  }
                  final number = int.tryParse(value ?? '');
                  return number != null && number >= min && number <= max!
                      ? null
                      : '请输入 $min 至 $max';
                },
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      TextButton(onPressed: _submit, child: const Text('确定')),
    ],
  );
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
      TextButton(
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
