import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'timer_model.dart';

const defaultScene = '默认场景';
const defaultTask = '学习';
const starReferenceWidth = 1080.0;
const maxStarsPerScene = 60;

String sceneStarCount(int count) => '$count / $maxStarsPerScene 颗';

enum SkyImage {
  avatar('avatar.jpg', '头像'),
  background('background.jpg', '背景图片'),
  star('star.png', '星星图片');

  const SkyImage(this.file, this.label);
  final String file;
  final String label;
}

class SkyStar {
  SkyStar({
    required this.x,
    required this.y,
    required this.size,
    required this.taskName,
    required this.duration,
    required this.date,
  });

  double x;
  double y;
  final double size;
  final String taskName;
  final int duration;
  final String date;

  factory SkyStar.fromJson(
    Map<String, dynamic> json, {
    double width = 1,
    double height = 1,
  }) => SkyStar(
    x: (_number(json['posX'], width / 2) / width).clamp(0, 1),
    y: (_number(json['posY'], height / 2) / height).clamp(0, 1),
    size: _number(json['size'], 15).clamp(1, 150),
    taskName: json['taskName'] as String? ?? '未命名任务',
    duration: _nonnegative(json['duration']),
    date: json['date'] as String? ?? '',
  );

  Map<String, Object> toJson({double width = 1, double height = 1}) => {
    'posX': x * width,
    'posY': y * height,
    'size': size,
    'taskName': taskName,
    'duration': duration,
    'date': date,
  };
}

class FocusTask {
  FocusTask(
    this.name, {
    this.duration = 0,
    this.completedCount = 0,
    this.reminder,
  });

  final String name;
  int duration;
  int completedCount;
  final DateTime? reminder;

  factory FocusTask.fromJson(Map<String, dynamic> json) {
    final reminder = json['reminderDate'] as int? ?? -1;
    return FocusTask(
      json['name'] as String,
      duration: _nonnegative(json['duration']),
      completedCount: _nonnegative(json['completedCount']),
      reminder: reminder < 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(reminder),
    );
  }

  Map<String, Object> toJson() => {
    'name': name,
    'duration': duration,
    'completedCount': completedCount,
    'reminderDate': reminder?.millisecondsSinceEpoch ?? -1,
  };
}

class StaryData {
  StaryData({
    Map<String, List<SkyStar>>? scenes,
    List<FocusTask>? tasks,
    this.currentScene = defaultScene,
    this.taskName = defaultTask,
    this.mode = TimerMode.pomodoro,
    this.countdownMs = 1500000,
    this.pomodoro = const PomodoroSettings(),
    Map<SkyImage, Uint8List>? images,
  }) : scenes = scenes == null ? {defaultScene: []} : Map.of(scenes),
       tasks = tasks ?? [FocusTask(defaultTask)],
       images = images ?? {} {
    // Reserve every existing name before splitting a local save or ZIP.
    // Copy contiguous ranges so dates, positions and task totals survive.
    final originalCount = this.scenes.length;
    for (final scene in this.scenes.entries.toList()) {
      final records = scene.value;
      if (records.length <= maxStarsPerScene) continue;
      var name = scene.key;
      for (var i = 0; i < records.length; i += maxStarsPerScene) {
        if (i > 0) name = _nextSceneName(name);
        final end = (i + maxStarsPerScene).clamp(i, records.length);
        this.scenes[name] = records.sublist(i, end);
      }
      if (currentScene == scene.key) currentScene = name;
    }
    splitOnLoad = this.scenes.length > originalCount;
  }

  late final bool splitOnLoad;

  final Map<String, List<SkyStar>> scenes;
  final List<FocusTask> tasks;
  final Map<SkyImage, Uint8List> images;
  String currentScene;
  String taskName;
  TimerMode mode;
  int countdownMs;
  PomodoroSettings pomodoro;

  List<SkyStar> get stars => scenes[currentScene]!;
  bool get sceneFull => stars.length >= maxStarsPerScene;

  String _nextSceneName(String name) {
    final numbered = RegExp(r'^(.+) \(([0-9]{1,8})\)$').firstMatch(name);
    final base = numbered?[1] ?? name;
    var number = numbered == null ? 2 : int.parse(numbered[2]!) + 1;
    while (scenes.containsKey('$base ($number)')) {
      number++;
    }
    return '$base ($number)';
  }

  /// The first star after a full scene starts a new one, never replacing
  /// another scene or interrupting a running timer.
  String? recordStar(SkyStar star) {
    String? created;
    if (sceneFull) {
      created = _nextSceneName(currentScene);
      scenes[created] = [];
      currentScene = created;
    }
    stars.add(star);
    for (final task in tasks) {
      if (task.name == star.taskName) {
        task.duration += star.duration;
        break;
      }
    }
    return created;
  }

  Map<String, int> get taskDurations {
    final result = <String, int>{};
    for (final star in stars.where((star) => star.duration > 0)) {
      result.update(
        star.taskName,
        (total) => total + star.duration,
        ifAbsent: () => star.duration,
      );
    }
    return result;
  }

  Map<String, Object> get _preferences => {
    'currentScene': currentScene,
    'taskName': taskName,
    'mode': mode.name,
    'countdownMs': countdownMs,
    'pomodoro': pomodoro.toJson(),
  };

  factory StaryData._restore({
    required Map<String, List<SkyStar>> scenes,
    required List<FocusTask> tasks,
    required Map<SkyImage, Uint8List> images,
    required Map<String, dynamic> preferences,
  }) {
    if (scenes.isEmpty) scenes[defaultScene] = [];
    if (tasks.isEmpty) tasks.add(FocusTask(defaultTask));
    final savedScene = preferences['currentScene'];
    final modeName = preferences['mode'];
    return StaryData(
      scenes: scenes,
      tasks: tasks,
      images: images,
      currentScene: scenes.containsKey(savedScene)
          ? savedScene as String
          : scenes.keys.first,
      taskName: preferences['taskName'] as String? ?? tasks.first.name,
      countdownMs: (preferences['countdownMs'] as int? ?? 1500000).clamp(
        0,
        359999000,
      ),
      mode: TimerMode.values.firstWhere(
        (mode) => mode.name == modeName,
        orElse: () => TimerMode.pomodoro,
      ),
      pomodoro: PomodoroSettings.fromJson(_map(preferences['pomodoro'])),
    );
  }

  factory StaryData.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) throw const FormatException('无法读取此版本的存档。');
    final media = _map(json['images']);
    return StaryData._restore(
      scenes: _map(json['scenes'])
          .map((name, value) => MapEntry(name, _stars(value, 1, 1))),
      tasks: _tasks(json['tasks']),
      images: {
        for (final image in SkyImage.values)
          if (media[image.file] case final String encoded)
            image: base64Decode(encoded),
      },
      preferences: _map(json['preferences']),
    );
  }

  Map<String, Object> toJson() => {
    'version': 1,
    'scenes': scenes.map(
      (name, stars) =>
          MapEntry(name, stars.map((star) => star.toJson()).toList()),
    ),
    'tasks': tasks.map((task) => task.toJson()).toList(),
    'images': images.map(
      (image, bytes) => MapEntry(image.file, base64Encode(bytes)),
    ),
    'preferences': _preferences,
  };

  static bool isBackupFile(String name) =>
      name == 'tasks.json' ||
      name == 'flutter_settings.json' ||
      SkyImage.values.any((image) => image.file == name) ||
      RegExp(r'^scene_[^/\\]+\.json$').hasMatch(name);

  factory StaryData.fromBackup(Map<String, Uint8List> files) {
    // Flutter exports include settings and the screen size used for coordinates.
    const invalid = FormatException('请选择星空计时器 Flutter 版导出的完整备份。');
    final settings = files['flutter_settings.json'];
    final tasks = files['tasks.json'];
    if (settings == null || tasks == null) throw invalid;

    final prefs = jsonDecode(utf8.decode(settings));
    final taskList = jsonDecode(utf8.decode(tasks));
    if (prefs is! Map<String, dynamic> || taskList is! List) throw invalid;
    final width = _number(prefs['referenceWidth'], 0);
    final height = _number(prefs['referenceHeight'], 0);
    if (width <= 0 || height <= 0) throw invalid;

    final scenes = <String, List<SkyStar>>{};
    for (final entry in files.entries) {
      if (!entry.key.startsWith('scene_') || !isBackupFile(entry.key)) continue;
      final name = entry.key.substring(6, entry.key.length - 5);
      final stars = jsonDecode(utf8.decode(entry.value));
      if (stars is! List) throw invalid;
      scenes[name] = _stars(stars, width, height);
    }
    if (!scenes.containsKey(prefs['currentScene'])) throw invalid;
    return StaryData._restore(
      scenes: scenes,
      tasks: _tasks(taskList),
      images: {
        for (final image in SkyImage.values)
          if (files[image.file] case final Uint8List bytes) image: bytes,
      },
      preferences: prefs,
    );
  }

  Map<String, Uint8List> toBackup(double width, double height) {
    Uint8List encode(Object value) =>
        Uint8List.fromList(utf8.encode(jsonEncode(value)));
    return {
      for (final scene in scenes.entries)
        'scene_${scene.key}.json': encode([
          for (final star in scene.value)
            star.toJson(width: width, height: height),
        ]),
      'tasks.json': encode(tasks.map((task) => task.toJson()).toList()),
      'flutter_settings.json': encode({
        ..._preferences,
        'referenceWidth': width,
        'referenceHeight': height,
      }),
      for (final image in images.entries) image.key.file: image.value,
    };
  }
}

Map<String, dynamic> _map(Object? value) =>
    value == null ? {} : Map<String, dynamic>.from(value as Map);

double _number(Object? value, double fallback) =>
    value is num && value.isFinite ? value.toDouble() : fallback;

int _nonnegative(Object? value) => value is int && value > 0 ? value : 0;

List<SkyStar> _stars(Object? json, double width, double height) => [
  for (final star in (json as List? ?? []))
    SkyStar.fromJson(_map(star), width: width, height: height),
];

List<FocusTask> _tasks(Object? json) => [
  for (final task in (json as List? ?? [])) FocusTask.fromJson(_map(task)),
];

class StaryStore {
  StaryStore(this._file);

  final File _file;
  File get updatePreferences => File('${_file.path}.updates');
  Future<void> _pending = Future.value();

  static const _platform = MethodChannel('com.starytimer.app/storage');

  static Future<StaryStore> open() async {
    final path = await _platform.invokeMethod<String>('storePath');
    return StaryStore(File(path!));
  }

  Future<StaryData> load() async {
    if (!await _file.exists()) return StaryData();
    return StaryData.fromJson(_map(jsonDecode(await _file.readAsString())));
  }

  Future<void> save(StaryData data) {
    final contents = jsonEncode(data.toJson());
    final operation = _pending.then((_) async {
      final temporary = File('${_file.path}.tmp');
      await temporary.writeAsString(contents, flush: true);
      await temporary.rename(_file.path);
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }

  Future<Uint8List?> pickImage(SkyImage image) =>
      _platform.invokeMethod<Uint8List>('pickImage', image.name);

  Future<StaryData?> importZip() async {
    final files = await _platform.invokeMapMethod<String, Uint8List>(
      'importZip',
    );
    return files == null ? null : StaryData.fromBackup(files);
  }

  Future<bool> exportZip(StaryData data, double width, double height) async =>
      await _platform.invokeMethod<bool>(
        'exportZip',
        data.toBackup(width, height),
      ) ??
      false;
}
