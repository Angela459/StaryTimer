import 'dart:math' as math;

enum TimerMode {
  pomodoro('番茄钟'),
  stopwatch('正计时'),
  countdown('倒计时');

  const TimerMode(this.label);
  final String label;
}

enum PomodoroPhase {
  work('专注工作'),
  shortBreak('短休息'),
  longBreak('长休息');

  const PomodoroPhase(this.label);
  final String label;
}

class PomodoroSettings {
  const PomodoroSettings({
    this.work = 25,
    this.shortBreak = 5,
    this.longBreak = 15,
    this.interval = 4,
  });

  final int work;
  final int shortBreak;
  final int longBreak;
  final int interval;

  factory PomodoroSettings.fromJson(Map<String, dynamic> json) {
    int positive(String key, int fallback) {
      final value = json[key];
      return value is int && value > 0 && value <= 999 ? value : fallback;
    }

    return PomodoroSettings(
      work: positive('work', 25),
      shortBreak: positive('shortBreak', 5),
      longBreak: positive('longBreak', 15),
      interval: positive('interval', 4),
    );
  }

  Map<String, int> toJson() => {
    'work': work,
    'shortBreak': shortBreak,
    'longBreak': longBreak,
    'interval': interval,
  };
}

class FocusTimer {
  FocusTimer({int Function()? now})
    : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final int Function() _now;
  int? _runningSince;
  int _accumulatedMs = 0;
  TimerMode mode = TimerMode.pomodoro;
  PomodoroPhase phase = PomodoroPhase.work;
  PomodoroSettings settings = const PomodoroSettings();
  int countdownMs = 25 * 60 * 1000;
  int completedPomodoros = 0;
  int completedLoops = 0;
  bool started = false;

  bool get paused => started && _runningSince == null;
  int get elapsedMs {
    final since = _runningSince;
    return _accumulatedMs + (since == null ? 0 : math.max(0, _now() - since));
  }

  int get limitMs => switch (mode) {
    TimerMode.stopwatch => 0,
    TimerMode.countdown => countdownMs,
    TimerMode.pomodoro =>
      60000 *
          switch (phase) {
            PomodoroPhase.work => settings.work,
            PomodoroPhase.shortBreak => settings.shortBreak,
            PomodoroPhase.longBreak => settings.longBreak,
          },
  };
  int get seconds => mode == TimerMode.stopwatch
      ? elapsedMs ~/ 1000
      : (math.max(0, limitMs - elapsedMs) + 999) ~/ 1000;
  double get progress => switch (mode) {
    _ when !started => 0,
    TimerMode.stopwatch => (elapsedMs % 60000) / 60000,
    _ when limitMs == 0 => 0,
    _ => (1 - elapsedMs / limitMs).clamp(0, 1),
  };

  void toggle() {
    if (_runningSince != null) {
      _accumulatedMs = elapsedMs;
      _runningSince = null;
    } else if (mode == TimerMode.stopwatch || limitMs > 0) {
      started = true;
      _runningSince = _now();
    }
  }

  void selectMode(TimerMode selected) {
    if (mode == selected) return;
    mode = selected;
    reset();
  }

  void reset() {
    _resetClock();
    phase = PomodoroPhase.work;
    completedPomodoros = 0;
    completedLoops = 0;
  }

  void _resetClock() {
    _runningSince = null;
    _accumulatedMs = 0;
    started = false;
  }

  /// Returns the focus time earned by this transition, in milliseconds.
  int tick() {
    if (!started ||
        paused ||
        mode == TimerMode.stopwatch ||
        elapsedMs < limitMs) {
      return 0;
    }
    final finishedDuration = limitMs;
    _resetClock();
    if (mode == TimerMode.countdown) return finishedDuration;

    final finishedWork = phase == PomodoroPhase.work;
    if (finishedWork) {
      completedPomodoros++;
      if (completedPomodoros % settings.interval == 0) {
        completedLoops++;
        phase = PomodoroPhase.longBreak;
      } else {
        phase = PomodoroPhase.shortBreak;
      }
    } else {
      phase = PomodoroPhase.work;
    }
    toggle();
    return finishedWork ? finishedDuration : 0;
  }

  int finish() {
    final earned = mode == TimerMode.stopwatch && started ? elapsedMs : 0;
    reset();
    return earned;
  }
}

String formatClock(int seconds) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(seconds ~/ 3600)}:${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}';
}

String formatDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
