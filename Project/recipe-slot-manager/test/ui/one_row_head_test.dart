import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/ui/app_shell.dart';
import 'package:recipe_slot_manager/ui/loadout_aside.dart';
import 'package:recipe_slot_manager/ui/slots_page.dart';

import '../support/test_app.dart';

/// Decided A1-1 and A1-2 (2026-12-03, `WideRefine`): from 1200 the camera
/// bar and the tab's head share one 56 row, and an unfolded set shows its
/// photos and an aside.
void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Finder barPart(CameraBarPart part) =>
      find.byWidgetPredicate((w) => w is CameraBar && w.part == part);

  /// The shown tab's title: in [AppType.screenTitle]'s size and weight
  /// (the sets tab adds its count in the same line).
  Finder title() => find
      .byWidgetPredicate(
        (w) =>
            w is Text &&
            w.style?.fontSize == AppType.screenTitle.fontSize &&
            w.style?.fontWeight == AppType.screenTitle.fontWeight,
      )
      .first;

  Rect head(WidgetTester tester) => tester.getRect(title());

  for (final index in [0, 1, 2, 3]) {
    testWidgets('A1① 1440 폭에서 탭 $index 의 머리는 카메라 막대와 한 줄에 있다', (tester) async {
      await tester.runAsync(app.session.connect);
      await app.pumpShell(tester, index: index, size: const Size(1440, 900));
      await tester.pumpAndSettle();

      expect(barPart(CameraBarPart.left), findsOneWidget);
      expect(barPart(CameraBarPart.right), findsOneWidget);
      expect(barPart(CameraBarPart.all), findsNothing);
      final rect = head(tester);
      expect(rect.center.dy, lessThan(BarInset.rowHeight));
      expect(
        rect.left,
        greaterThanOrEqualTo(tester.getRect(barPart(CameraBarPart.left)).right),
        reason: '머리는 막대 왼쪽 끝 뒤에서 시작',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('A1① 1200 아래와 휴대폰은 막대 줄과 머리 줄이 따로다', (tester) async {
    for (final size in [const Size(1100, 900), const Size(412, 915)]) {
      await app.pumpShell(tester, index: 1, size: size);
      await tester.pumpAndSettle();

      expect(barPart(CameraBarPart.all), findsOneWidget, reason: '$size');
      expect(barPart(CameraBarPart.left), findsNothing, reason: '$size');
      expect(
        head(tester).top,
        greaterThan(BarInset.rowHeight),
        reason: '$size',
      );
    }
  });

  testWidgets('A1① 창이 1200 을 넘나들어도 탭 상태가 남는다', (tester) async {
    await tester.runAsync(app.session.connect);
    await app.pumpShell(tester, index: 2, size: const Size(1300, 900));
    await tester.pumpAndSettle();
    // The cards scroll above the "C1–C7 전체" block; C6 may start below.
    await tester.ensureVisible(find.byKey(SlotsPage.slotKey(6)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SlotsPage.slotKey(6)));
    await tester.pumpAndSettle();

    TestApp.useWindow(tester, const Size(1100, 900));
    await tester.pumpAndSettle();
    expect(tester.widget<SlotColumn>(find.byType(SlotColumn)).selected, 6);

    TestApp.useWindow(tester, const Size(1300, 900));
    await tester.pumpAndSettle();
    expect(tester.widget<SlotColumn>(find.byType(SlotColumn)).selected, 6);
  });

  testWidgets('A1② 1200 이상에서 펼친 세트에 사진 줄과 곁 칸을 둔다', (tester) async {
    await tester.runAsync(() async {
      await app.library.saveLoadout(
        Loadout(
          id: 'l1',
          name: '야간',
          slots: List.filled(7, null),
          updatedAt: DateTime.utc(2026),
        ),
      );
    });
    await app.pumpShell(tester, index: 1, size: const Size(1440, 900));
    await tester.pumpAndSettle();

    expect(find.byType(LoadoutAside), findsOneWidget);
    expect(find.byType(LoadoutPhotos), findsOneWidget);
    expect(find.text('카메라와 비교'), findsOneWidget);
    expect(find.text('사용자 설정을 아직 불러오지 않음'), findsOneWidget);
    expect(find.text('저장 기록 없음'), findsOneWidget);
    expect(
      find.byKey(LoadoutAside.showMapKey),
      findsNothing,
      reason: '저장한 곳이 없다',
    );
    expect(tester.getSize(find.byType(LoadoutAside)).width, LoadoutAside.width);

    TestApp.useWindow(tester, const Size(1100, 900));
    await tester.pumpAndSettle();
    expect(find.byType(LoadoutAside), findsNothing);
    expect(find.byType(LoadoutPhotos), findsNothing);
  });
}
