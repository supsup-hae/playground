import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';

import '../support/test_app.dart';

void main() {
  Future<CameraLog> pump(WidgetTester tester, {Size? size}) async {
    final log = CameraLog()
      ..add('C1–C7 읽음')
      ..add('C3 저장 실패: USB 연결이 끊겼습니다')
      ..add('C1–C7 읽음 다시');
    TestApp.useWindow(tester, size ?? TestApp.largeWindow);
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
    return log;
  }

  testWidgets('넓은 창에서도 마지막 한 줄로 접혀 있고, 누르면 펼친다', (tester) async {
    await pump(tester);

    expect(find.text('C1–C7 읽음 다시'), findsOneWidget);
    expect(find.text('C1–C7 읽음'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^작업 기록 펼치기')), findsOneWidget);

    await tester.tap(find.byKey(LogPanel.panelKey));
    await tester.pumpAndSettle();

    expect(find.text('C1–C7 읽음'), findsOneWidget);
    expect(find.text('C3 저장 실패: USB 연결이 끊겼습니다'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^작업 기록 접기')), findsOneWidget);
  });

  testWidgets('실패한 줄은 빨간 점, 나머지는 초록 점', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(LogPanel.panelKey));
    await tester.pumpAndSettle();

    Color dot(String text) => tester
        .widget<LogLine>(find.widgetWithText(LogLine, text).first)
        .dotColor;
    expect(dot('C3 저장 실패: USB 연결이 끊겼습니다'), AppColors.accent);
    expect(dot('C1–C7 읽음'), AppColors.success);
  });

  test('카메라가 거부했거나 저장 확인이 어긋난 줄도 빨간 점', () {
    for (final message in ['C7 D195: 거부 (0x201d)', 'C7 D19D: 저장 확인 불일치']) {
      expect(
        LogLine(time: DateTime(2026), message: message).dotColor,
        AppColors.accent,
        reason: message,
      );
    }
  });

  testWidgets('휴대폰에서 접힌 줄은 손가락으로 누를 수 있는 높이다', (tester) async {
    await pump(tester, size: const Size(360, 780));

    expect(
      tester.getSize(find.byKey(LogPanel.panelKey)).height,
      greaterThanOrEqualTo(AppBreakpoints.phoneTap),
    );
  });
}
