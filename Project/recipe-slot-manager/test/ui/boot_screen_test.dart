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
}
