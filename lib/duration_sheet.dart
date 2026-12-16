import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'sky_motion.dart';
import 'sky_theme.dart';
import 'sky_widgets.dart';
import 'timer_model.dart';

typedef _Field = (String label, int initial, int min, int max);

Future<List<int>?> showDurationSheet(BuildContext context, FocusTimer timer) {
  final pomodoro = timer.mode == TimerMode.pomodoro;
  final settings = timer.settings;
  final seconds = timer.countdownMs ~/ 1000;
  final fields = <_Field>[
    if (pomodoro) ...[
      ('专注时长（分钟）', settings.work, 1, 999),
      ('短休息（分）', settings.shortBreak, 1, 999),
      ('长休息（分）', settings.longBreak, 1, 999),
      ('长休息间隔（次）', settings.interval, 1, 999),
    ] else ...[
      ('小时', seconds ~/ 3600, 0, 99),
      ('分钟', seconds ~/ 60 % 60, 0, 59),
      ('秒钟', seconds % 60, 0, 59),
    ],
  ];
  return showModalBottomSheet<List<int>>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (context) => _DurationSheet(pomodoro: pomodoro, fields: fields),
  );
}

class _DurationSheet extends StatefulWidget {
  const _DurationSheet({required this.pomodoro, required this.fields});
  final bool pomodoro;
  final List<_Field> fields;

  @override
  State<_DurationSheet> createState() => _DurationSheetState();
}

class _DurationSheetState extends State<_DurationSheet> {
  final _form = GlobalKey<FormState>();
  late final _controls = [
    for (final field in widget.fields)
      TextEditingController(text: field.$2.toString()),
  ];

  @override
  void dispose() {
    for (final field in _controls) {
      field.dispose();
    }
    super.dispose();
  }

  int get _minutes {
    int number(int i) => int.tryParse(_controls[i].text) ?? -1;
    if (widget.pomodoro) return number(0);
    if (number(0) < 0 || number(1) < 0 || number(1) > 59 || number(2) != 0) {
      return -1;
    }
    return 60 * number(0) + number(1);
  }

  void _preset(int minutes) {
    FocusScope.of(context).unfocus();
    setState(() {
      if (widget.pomodoro) {
        _controls[0].text = '$minutes';
      } else {
        _controls[0].text = '${minutes ~/ 60}';
        _controls[1].text = '${minutes % 60}';
        _controls[2].text = '0';
      }
    });
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, [for (final c in _controls) int.parse(c.text)]);
  }

  Widget _field(int index, {bool primary = false}) {
    final (label, _, min, max) = widget.fields[index];
    final last = index == _controls.length - 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: TextStyle(fontSize: primary ? 14 : 13, color: mist),
          ),
        ),
        const SizedBox(height: 4),
        Semantics(
          label: label,
          child: TextFormField(
            controller: _controls[index],
            selectAllOnFocus: true,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            style: clockStyle.copyWith(fontSize: primary ? 45 : 32),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              isDense: true,
              filled: false,
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: goldLine),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: gold),
              ),
              errorStyle: TextStyle(fontSize: 12),
            ),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(max.toString().length),
            ],
            textInputAction: last ? TextInputAction.done : TextInputAction.next,
            onFieldSubmitted: (_) {
              if (last) _submit();
            },
            onChanged: (_) => setState(() {}),
            validator: (value) {
              final n = int.tryParse(value ?? '');
              if (n == null || n < min || n > max) return '$min 至 $max';
              if (!widget.pomodoro && last && _minutes == 0) return '时长不能为零';
              return null;
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pomodoro = widget.pomodoro;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Form(
            key: _form,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SkyTitle(
                  child: Text(
                    pomodoro ? '番茄钟设置' : '设置倒计时',
                    style: inscription.copyWith(fontSize: 21),
                  ),
                ),
                const SizedBox(height: 22),
                if (pomodoro)
                  SizedBox(width: 148, child: _field(0, primary: true))
                else
                  _columns(0),
                const SizedBox(height: 20),
                Row(
                  children: [
                    for (final minutes in const [15, 25, 45, 60])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: SkyPanel(
                            selected: _minutes == minutes,
                            child: InkWell(
                              onTap: () => _preset(minutes),
                              child: SizedBox(
                                height: 45,
                                child: Center(
                                  child: AnimatedScale(
                                    scale: _minutes == minutes ? 1.07 : 1,
                                    duration: motionDuration(context, 240),
                                    curve: Curves.easeOutBack,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: AnimatedDefaultTextStyle(
                                        duration: motionDuration(context, 180),
                                        style: inscription.copyWith(
                                          fontSize: 15,
                                          letterSpacing: .5,
                                          color: _minutes == minutes
                                              ? gold
                                              : moonlight,
                                        ),
                                        child: Text('$minutes 分钟'),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (pomodoro) ...[const SizedBox(height: 26), _columns(1)],
                const SizedBox(height: 25),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('取消'),
                    ),
                    Flexible(
                      child: SizedBox(
                        width: 172,
                        height: 60,
                        child: JadeButton(onTap: _submit, label: '确定'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _columns(int first) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = first; i < widget.fields.length; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: _field(i, primary: !widget.pomodoro),
          ),
        ),
    ],
  );
}
