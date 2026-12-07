import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/ui/boot_screen.dart';

void main() {
  testWidgets('여는 화면은 카메라 이름이나 읽는 중 문구 없이 다이얼만 돌린다', (tester) async {
    await tester.pumpWidget(const BootScreen());
    await tester.pump(DialSpinLoader.introLength);

    expect(find.byType(DialSpinLoader), findsOneWidget);
    expect(find.text('USB'), findsNothing);
    expect(find.text('사용자 설정 불러오는 중'), findsNothing);
    expect(tester.getSemantics(find.byType(DialSpinLoader)).label, '여는 중');
    // The turn-in plays once and stops, so nothing is left running.
    await tester.pumpAndSettle();
  });

  testWidgets('시작에 실패하면 다이얼 대신 오류를 보이고 복사할 수 있다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      const BootFailedScreen(error: 'NoSuchMethodError: getAll'),
    );

    expect(find.byType(DialSpinLoader), findsNothing);
    expect(find.text('앱을 시작하지 못했습니다'), findsOneWidget);
    expect(find.text('NoSuchMethodError: getAll'), findsOneWidget);
    await tester.tap(find.byKey(BootFailedScreen.copyKey));
    await tester.pump();
    expect(copied, 'NoSuchMethodError: getAll');
    expect(find.text('오류를 복사했습니다'), findsOneWidget);
  });
}
