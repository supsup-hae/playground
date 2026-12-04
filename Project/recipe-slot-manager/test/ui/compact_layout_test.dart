import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/notch_nav_bar.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/app_shell.dart';
import 'package:recipe_slot_manager/ui/loadout_list_page.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/ui/apply_loadout_page.dart';
import 'package:recipe_slot_manager/ui/slots_page.dart';
import 'package:recipe_slot_manager/ui/sync_bar.dart';

import '../support/test_app.dart';

/// 갤럭시 S26 울트라 세로(기본 화면 크기), 화면 크기를 키운 경우, 가로.
const phoneSizes = {
  'S26 울트라 세로': Size(412, 915),
  '화면 크기 확대': Size(360, 800),
  'S26 울트라 가로': Size(915, 412),
};

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  for (final MapEntry(key: name, value: size) in phoneSizes.entries) {
    group(name, () {
      testWidgets('하단 막대로 네 화면을 넘침 없이 오간다', (tester) async {
        await tester.runAsync(app.session.connect);
        await app.pumpShell(
          tester,
          size: size,
          headerActions: const [SyncBar(sync: null, auth: null)],
        );

        final bar = find.byType(NotchNavBar);
        expect(bar, findsOneWidget);
        expect(tester.widget<NotchNavBar>(bar).dock, isFalse);
        expect(
          find.descendant(
            of: find.byType(CameraBar),
            matching: find.byType(BrandMark),
          ),
          findsOneWidget,
          reason: '마크는 위쪽 막대에',
        );
        for (final cell in [1, 2, 3, 0]) {
          await tester.tap(find.byKey(NotchNavBar.cellKey(cell)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$cell 번 칸');
        }

        await tester.tap(find.byKey(NotchNavBar.cellKey(2)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '7슬롯 표');
      });

      testWidgets('로그 줄은 숨어 있다가 상태 점을 누르면 보이고, 누르면 펼쳐진다', (tester) async {
        await tester.runAsync(app.session.connect);
        await app.pumpShell(tester, size: size);
        expect(
          find.byType(LogLine),
          findsNothing,
          reason: '실패가 없으면 자리를 차지하지 않는다',
        );

        await tester.tap(find.byKey(CameraBar.dotKey));
        // The line comes up from the bottom bar.
        await tester.pumpAndSettle();
        final log = find.byKey(LogPanel.panelKey);
        expect(
          tester.getSize(log).height,
          greaterThanOrEqualTo(AppBreakpoints.phoneTap),
        );
        expect(find.byType(LogLine), findsOneWidget, reason: '접힌 한 줄');

        await tester.tap(log);
        await tester.pumpAndSettle();

        expect(find.byType(LogLine), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      });

      testWidgets('실패가 나면 로그 줄이 스스로 보인다', (tester) async {
        await app.pumpShell(tester, size: size);
        await tester.runAsync(() async => app.session.log.add('연결 실패: 없음'));
        await tester.pump();

        expect(find.text('연결 실패: 없음'), findsOneWidget);
      });

      testWidgets('레시피 편집과 세트 편집이 넘치지 않는다', (tester) async {
        await app.pumpShell(tester, size: size);
        await tester.tap(find.byTooltip('새 레시피'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '레시피 편집');

        await tester.tap(find.byTooltip('레시피 목록으로'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(NotchNavBar.cellKey(1)));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('새 세트'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '세트 편집');
      });

      testWidgets('비교·쓰기 화면이 넘치지 않는다', (tester) async {
        final loadout = (await tester.runAsync(() async {
          final night = await app.library.saveRecipe(
            Recipe(
              id: 'r-night',
              name: 'Night',
              values: const {'highlight': 1.5, 'filmSimulation': 0x11},
              updatedAt: DateTime.utc(2026),
            ),
          );
          await app.session.connect();
          return app.library.saveLoadout(
            Loadout(
              id: 'l1',
              name: '야간',
              slots: [null, night.id, null, null, null, null, null],
              updatedAt: DateTime.utc(2026),
            ),
          );
        }))!;
        await app.pumpPage(
          tester,
          ApplyLoadoutPage(
            session: app.session,
            library: app.library,
            loadout: loadout,
          ),
          size: size,
        );
        await TestApp.settle(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('카메라에 저장'), findsOneWidget);
      });
    });
  }

  testWidgets('글꼴을 크게 키운 좁은 화면에서도 카메라 막대가 넘치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await app.pumpShell(
      tester,
      size: phoneSizes['화면 크기 확대']!,
      headerActions: const [SyncBar(sync: null, auth: null)],
    );

    expect(tester.takeException(), isNull);
    expect(find.byTooltip('연결'), findsOneWidget);
  });

  testWidgets('탭마다 제목이 같은 높이에 있다', (tester) async {
    await app.pumpShell(tester, size: phoneSizes['S26 울트라 세로']!);
    double top(String title) => tester
        .getTopLeft(
          find
              .descendant(
                of: find.byType(StillChrome),
                matching: find.textContaining(title),
              )
              .first,
        )
        .dy;
    final heights = <String, double>{};
    for (final (cell, title) in [
      (0, '레시피'),
      (1, '세트'),
      (2, '카메라'),
      (3, '사진'),
    ]) {
      await tester.tap(find.byKey(NotchNavBar.cellKey(cell)));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      heights[title] = top(title);
    }
    expect(heights.values.toSet(), hasLength(1), reason: '$heights');
  });

  testWidgets('글꼴을 크게 키운 좁은 화면에서도 세트 카드의 단추가 잘리지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(
      () => app.library.saveLoadout(
        Loadout(
          id: 'l1',
          name: '야간',
          slots: List.filled(7, null),
          updatedAt: DateTime.utc(2026),
        ),
      ),
    );
    await app.pumpShell(tester, size: phoneSizes['화면 크기 확대']!);
    await tester.tap(find.byKey(NotchNavBar.cellKey(1)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    final card = tester.getRect(find.byKey(LoadoutListPage.cardKey('l1')));
    for (final tooltip in ['수정', '비교']) {
      final button = tester.getRect(find.byTooltip(tooltip));
      expect(card.contains(button.center), isTrue, reason: '$tooltip 단추');
    }
  });

  testWidgets('창 크기가 배치 기준을 넘나들어도 화면 상태가 남는다', (tester) async {
    await tester.runAsync(app.session.connect);
    await app.pumpShell(tester, index: 2);
    await tester.tap(find.byKey(SlotsPage.slotKey(7)));
    await tester.pumpAndSettle();

    TestApp.useWindow(tester, phoneSizes['S26 울트라 세로']!);
    await tester.pumpAndSettle();

    expect(tester.widget<NotchNavBar>(find.byType(NotchNavBar)).dock, isFalse);
    // The phone's slot cards are tall; C7 starts below the fold.
    await tester.scrollUntilVisible(
      find.byKey(SlotsPage.slotKey(7)),
      100,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final row = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.byKey(SlotsPage.slotKey(7)),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(row.properties.selected, isTrue, reason: '고른 슬롯이 남는다');
  });

  testWidgets('넓은 창에서는 가운데 독 막대에 네 칸을 둔다', (tester) async {
    await app.pumpShell(tester);

    final bar = find.byType(NotchNavBar);
    expect(tester.widget<NotchNavBar>(bar).dock, isTrue);
    expect(tester.widget<NotchNavBar>(bar).items, hasLength(4));
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      find.descendant(
        of: find.byType(CameraBar),
        matching: find.byType(BrandMark),
      ),
      findsOneWidget,
    );
  });

  testWidgets('넓은 창에서는 Ctrl·⌘ + 숫자로 화면을 옮긴다', (tester) async {
    await app.pumpShell(tester);
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final modifier = mac
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;

    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();

    expect(tester.widget<NotchNavBar>(find.byType(NotchNavBar)).selected, 1);
    expect(find.byTooltip('새 세트'), findsOneWidget);
  });

  testWidgets('탭을 바꾸면 두 화면이 함께 돌아 넘어가고, 끝나면 앞 화면은 숨는다', (tester) async {
    await app.pumpShell(tester, size: const Size(412, 915));
    await tester.pumpAndSettle();
    bool offstage(int tab) =>
        tester.widget<Offstage>(find.byKey(ValueKey('tab-$tab'))).offstage;

    await tester.tap(find.byKey(NotchNavBar.cellKey(1)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(offstage(0), isFalse, reason: '떠나는 화면도 도는 동안 보인다');
    expect(offstage(1), isFalse);

    await tester.pumpAndSettle();
    expect(offstage(0), isTrue);
    expect(offstage(1), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('휴대폰에서 저장할 것이 생기면 하단 막대가 접히고, 저장 단추만 남는다', (tester) async {
    await tester.runAsync(app.session.connect);
    await app.pumpShell(tester, index: 2, size: const Size(412, 915));
    await TestApp.settle(tester);
    await tester.pumpAndSettle();
    expect(find.byType(NotchNavBar), findsOneWidget);

    await tester.tap(find.byKey(SlotsPage.slotKey(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Velvia/VIVID').first);
    await tester.pumpAndSettle();

    expect(find.byKey(ShutterBar.buttonKey), findsOneWidget);
    expect(find.byType(NotchNavBar), findsNothing);
  });

  testWidgets('탭을 옮기면 촬영 단추도 그 탭 것으로 바뀌고, 돌아오면 다시 보인다', (tester) async {
    await tester.runAsync(app.session.connect);
    await app.pumpShell(tester, index: 2);
    await TestApp.settle(tester);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(SlotsPage.slotKey(5)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SlotsPage.slotKey(5)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(SlotsPage.rowKey('grain')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SlotsPage.rowKey('grain')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(KnobSelector<double>),
        matching: find.text('OFF'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ShutterBar.buttonKey), findsOneWidget, reason: '카메라 탭');

    await tester.tap(find.byKey(NotchNavBar.cellKey(0)));
    await tester.pumpAndSettle();
    expect(find.byKey(ShutterBar.buttonKey), findsNothing, reason: '레시피 탭');

    await tester.tap(find.byKey(NotchNavBar.cellKey(2)));
    await tester.pumpAndSettle();
    expect(find.byKey(ShutterBar.buttonKey), findsOneWidget, reason: '다시 카메라');
  });
}
