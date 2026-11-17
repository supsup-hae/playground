import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';

void main() {
  testWidgets('펼친 기록 줄은 줄을 바꾸고, 접힌 마지막 줄은 한 줄이다', (tester) async {
    final log = CameraLog()
      ..add('C3 저장 실패: USB 연결이 끊겼습니다')
      ..add('C1–C7 읽음');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox()),
              LogPanel(log: log),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(LogPanel.panelKey));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.text('C3 저장 실패: USB 연결이 끊겼습니다')).maxLines,
      isNull,
    );
    expect(tester.widget<Text>(find.text('C1–C7 읽음')).maxLines, 1);
  });
}
