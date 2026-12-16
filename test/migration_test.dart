import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stary_timer/stary_data.dart';
import 'package:stary_timer/timer_model.dart';

void main() {
  test('倒计时暂停期间不走时，结束后只生成一次记录', () {
    var milliseconds = 0;
    final timer = FocusTimer(now: () => milliseconds)
      ..selectMode(TimerMode.countdown)
      ..countdownMs = 2000
      ..toggle();
    milliseconds += 1000;
    timer.toggle();
    milliseconds += 7000;
    expect(timer.seconds, 1);
    expect(timer.tick(), 0);
    timer.toggle();
    milliseconds += 1000;
    expect(timer.tick(), 2000);
    expect(timer.tick(), 0);
    expect(timer.seconds, 2);
  });

  test('番茄钟自动切换阶段，休息不会生成星星', () {
    var milliseconds = 0;
    final timer = FocusTimer(now: () => milliseconds)
      ..settings = const PomodoroSettings(
        work: 1,
        shortBreak: 1,
        longBreak: 2,
        interval: 2,
      )
      ..toggle();
    milliseconds += 60000;
    expect(timer.tick(), 60000);
    expect(timer.phase, PomodoroPhase.shortBreak);
    milliseconds += 60000;
    expect(timer.tick(), 0);
    expect(timer.phase, PomodoroPhase.work);
    milliseconds += 60000;
    expect(timer.tick(), 60000);
    expect(timer.phase, PomodoroPhase.longBreak);
    expect(timer.completedLoops, 1);
    expect(timer.started, isTrue);
  });

  test('Flutter 备份保留场景坐标、任务、提醒和图片', () {
    final saved = StaryData(
      tasks: [
        FocusTask(
          '写作',
          duration: 420000,
          completedCount: 1,
          reminder: DateTime.fromMillisecondsSinceEpoch(1759449600000),
        ),
      ],
      currentScene: '毕业论文',
      taskName: '写作',
      scenes: {
        '毕业论文': [
          SkyStar(
            x: .5,
            y: .25,
            size: 22,
            taskName: '写作',
            duration: 420000,
            date: '2025-10-03',
          ),
        ],
        '阅读': [],
      },
      images: {
        SkyImage.avatar: Uint8List.fromList([12, 24, 36]),
      },
    );
    final restored = StaryData.fromBackup(saved.toBackup(720, 1600));
    expect(restored.toJson(), saved.toJson());
    expect(restored.taskDurations, {'写作': 420000});
  });

  test('拒绝缺少 Flutter 设置、坐标尺寸或当前场景的备份', () {
    final files = StaryData().toBackup(720, 1600);
    for (final name in files.keys) {
      final incomplete = Map.of(files)..remove(name);
      expect(() => StaryData.fromBackup(incomplete), throwsFormatException);
    }
    files['flutter_settings.json'] = Uint8List.fromList(
      utf8.encode(jsonEncode({'currentScene': defaultScene})),
    );
    expect(() => StaryData.fromBackup(files), throwsFormatException);
  });

  test('连续写入按顺序持久化，读取时恢复最后一个存档', () async {
    final directory = await Directory.systemTemp.createTemp('stary-store-');
    addTearDown(() => directory.delete(recursive: true));
    final store = StaryStore(File('${directory.path}/stary.json'));
    final data = StaryData();
    final first = store.save(data);
    data.taskName = '读书';
    final second = store.save(data);
    await Future.wait([first, second]);
    expect((await store.load()).taskName, '读书');
  });
}
