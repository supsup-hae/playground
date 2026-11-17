import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/ui/delete_with_undo.dart';

void main() {
  Future<void> deleteOnce(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => deleteWithUndo(
                context,
                name: 'A',
                delete: () async {},
                restore: () async {},
                close: false,
              ),
              child: const Text('지우기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('지우기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    expect(find.text('되돌리기'), findsOneWidget);
    await tester.pump(undoTime + const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets('되돌리기 알림은 잠시 뒤 닫힌다', (tester) async {
    await deleteOnce(tester);
    expect(find.text('되돌리기'), findsNothing);
  });

  testWidgets('화면 읽기가 켜져 있으면 되돌리기 알림을 남겨 둔다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await deleteOnce(tester);
    expect(find.text('되돌리기'), findsOneWidget);
  });
}
