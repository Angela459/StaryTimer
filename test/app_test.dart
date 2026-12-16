import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stary_timer/main.dart';
import 'package:stary_timer/stary_data.dart';

void main() {
  testWidgets('从主界面切换和设置倒计时，并可隐藏和恢复界面', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final directory = Directory.systemTemp.createTempSync('stary-app-');
    final file = File('${directory.path}/stary.json');
    file.writeAsStringSync(jsonEncode(StaryData().toJson()));
    addTearDown(() => directory.deleteSync(recursive: true));
    const channel = MethodChannel('com.starytimer.app/storage');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => file.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.runAsync(() async {
      await tester.pumpWidget(const StaryTimerApp());
      for (
        var attempt = 0;
        attempt < 20 && find.text('番茄钟').evaluate().isEmpty;
        attempt++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    expect(find.text('番茄钟'), findsOneWidget);
    expect(find.text('00:25:00'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('番茄钟'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('倒计时'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('00:25:00'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(1), '0');
      await tester.enterText(find.byType(TextFormField).at(2), '7');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
    });
    expect(find.text('00:00:07'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel('隐藏界面'));
    await tester.pump();
    expect(find.text('00:00:07'), findsNothing);
    await tester.tap(find.bySemanticsLabel('显示界面'));
    await tester.pump();
    expect(find.text('00:00:07'), findsOneWidget);
    final saved = await tester.runAsync(() async {
      for (var attempt = 0; attempt < 40; attempt++) {
        final contents = jsonDecode(await file.readAsString()) as Map;
        if ((contents['preferences'] as Map)['countdownMs'] == 7000) {
          return true;
        }
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      return false;
    });
    expect(saved, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
