import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/notch_nav_bar.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/locator.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/apply_loadout_page.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  testWidgets('셸은 모든 목적지 화면을 오류 없이 오간다', (tester) async {
    await app.pumpShell(tester);

    for (final cell in [1, 2, 3, 0]) {
      await tester.tap(find.byKey(NotchNavBar.cellKey(cell)));
      // 슬롯 화면의 대기 다이얼은 계속 돌아서 끝까지 기다리지 않고 전환 시간만큼 진행한다.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: '$cell 번 칸');
    }
    expect(find.text('카메라 없음'), findsOneWidget);
  });

  testWidgets('새 레시피에서 흑백 시뮬레이션을 고르면 컬러 대신 모노 필드가 보이고, 저장된다', (tester) async {
    await app.pumpShell(tester);
    await tester.tap(find.byTooltip('새 레시피'));
    await tester.pumpAndSettle();

    expect(find.text('COLOR'), findsOneWidget);
    expect(find.text('MONOCHROMATIC COLOR WC'), findsNothing);

    // The film row is picked first, so its choices are already open.
    await tester.tap(find.text('B&W'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();

    expect(find.text('COLOR'), findsNothing);
    expect(find.text('MONOCHROMATIC COLOR WC'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'Mono');
    await TestApp.tapAndWait(tester, find.text('저장'));

    final saved = app.library.recipes.single;
    expect(saved.name, 'Mono');
    expect(saved.values, {'filmSimulation': 0x0C});
    final popup = find.byType(SavePopup);
    expect(popup, findsOneWidget, reason: '레시피 저장 팝업');
    expect(
      find.descendant(of: popup, matching: find.text('Mono')),
      findsOneWidget,
    );
    for (var slot = 1; slot <= 7; slot++) {
      expect(
        tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(slot))).lit,
        isTrue,
        reason: '레시피 저장은 C1–C7 점이 모두 켜진다',
      );
    }
    await tester.pumpAndSettle();
    // The group head comes first; the editor beside shows ACROS too.
    await tester.tap(find.text('ACROS').first);
    await tester.pumpAndSettle();
    expect(find.text('Mono'), findsWidgets, reason: '목록과 옆 편집에 저장한 레시피');
  });

  testWidgets('레시피 이름은 카메라 슬롯이 받는 25자까지만 들어간다', (tester) async {
    await app.pumpShell(tester);
    await tester.tap(find.byTooltip('새 레시피'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('recipe-name')),
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123',
    );
    await TestApp.tapAndWait(tester, find.text('저장'));

    expect(app.library.recipes.single.name, 'ABCDEFGHIJKLMNOPQRSTUVWXY');
  });

  testWidgets('새 세트에서 C2 에 레시피를 고르고 저장한다', (tester) async {
    final kodak = (await tester.runAsync(
      () => app.library.saveRecipe(
        Recipe(
          id: newRecipeId(),
          name: 'Kodak',
          values: const {'filmSimulation': 0x11},
          updatedAt: DateTime.utc(2026),
        ),
      ),
    ))!;
    await app.pumpShell(tester, index: 1);
    await tester.tap(find.byTooltip('새 세트'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(LoadoutEditorPage.slotKey(2)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LoadoutEditorPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kodak').last);
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.text('세트 저장'));

    final saved = app.library.loadouts.single;
    expect(saved.slots, [null, kodak.id, null, null, null, null, null]);
    expect(
      find.descendant(of: find.byType(SavePopup), matching: find.text('세트 저장')),
      findsOneWidget,
    );
    expect(
      tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(2))).lit,
      isTrue,
    );
    await tester.pumpAndSettle();
  });

  group('ApplyLoadoutPage', () {
    late Loadout loadout;

    Future<void> prepare(WidgetTester tester, {Future<void>? pause}) async {
      await tester.runAsync(() async {
        final night = await app.library.saveRecipe(
          Recipe(
            id: 'r-night',
            name: 'Night',
            values: const {'highlight': 1.5},
            updatedAt: DateTime.utc(2026),
          ),
        );
        loadout = await app.library.saveLoadout(
          Loadout(
            id: 'l1',
            name: '야간',
            slots: [null, night.id, null, null, null, null, null],
            updatedAt: DateTime.utc(2026),
          ),
        );
        await app.session.connect();
      });
      app.transport.pause = pause;
      await app.pumpPage(
        tester,
        ApplyLoadoutPage(
          session: app.session,
          library: app.library,
          loadout: loadout,
          placeLogger: app.placeLogger,
        ),
      );
      await TestApp.settle(tester);
      // Let the shutter strip finish rising.
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('C1–C7 을 읽는 동안 기종 다이얼 로딩을 보이고, 다 읽으면 비교를 보인다', (tester) async {
      final gate = Completer<void>();
      await prepare(tester);
      await tester.runAsync(() async => app.session.markDisconnected());
      await tester.pump();
      app.transport.pause = gate.future;
      await tester.tap(find.text('카메라 연결 후 사용자 설정 불러오기'));
      await tester.pump();

      final loader = find.byType(DialSpinLoader);
      expect(loader, findsOneWidget);
      expect(tester.widget<DialSpinLoader>(loader).model, 'X-T5');

      app.transport.pause = null;
      gate.complete();
      await TestApp.settle(tester);
      expect(loader, findsNothing);
      expect(find.byKey(ApplyLoadoutPage.slotKey(7)), findsOneWidget);
    });

    testWidgets('C1–C7 한 판에 바뀌는 슬롯만 "카메라 지금 → 세트" 로 보이고 값은 비교하지 않는다', (
      tester,
    ) async {
      await prepare(tester);

      final c2 = find.byKey(ApplyLoadoutPage.slotKey(2));
      expect(
        find.descendant(of: c2, matching: find.text('Night')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: c2, matching: find.byIcon(AppIcons.arrowRight)),
        findsOneWidget,
      );
      expect(find.text('카메라 그대로'), findsNWidgets(6));
      expect(find.text('바뀌는 슬롯 1개 · C2'), findsOneWidget);
      expect(find.text('HIGHLIGHT'), findsNothing, reason: '값 비교 없음');
      expect(find.text('+1.5'), findsNothing);

      // Only the changing slot is silver.
      BoxDecoration? deco(int slot) =>
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byKey(ApplyLoadoutPage.slotKey(slot)),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration?;
      expect(deco(2)?.gradient, AppDecor.plate);
      expect(deco(1)?.gradient, isNull);
    });

    testWidgets('카메라가 없으면 연결 단추로 연결하고 C1–C7 을 읽어 비교한다', (tester) async {
      await tester.runAsync(() async {
        loadout = await app.library.saveLoadout(
          Loadout(
            id: 'l3',
            name: '연결 전',
            slots: List.filled(7, null),
            updatedAt: DateTime.utc(2026),
          ),
        );
      });
      await app.pumpPage(
        tester,
        ApplyLoadoutPage(
          session: app.session,
          library: app.library,
          loadout: loadout,
        ),
      );

      await TestApp.tapAndWait(tester, find.text('카메라 연결 후 사용자 설정 불러오기'));

      expect(app.session.connected, isTrue);
      expect(find.text('카메라 그대로'), findsNWidgets(7));
      expect(find.text('바뀌는 슬롯 없음'), findsOneWidget);
    });

    testWidgets('카메라와 같은 레시피가 든 슬롯은 같음으로 보인다', (tester) async {
      await tester.runAsync(() async {
        await app.session.connect();
        final camera = await app.session.readSlots();
        final same = await app.library.saveRecipe(
          Recipe(
            id: 'same',
            name: camera[2].name,
            values: decodeSlot(camera[2]),
            updatedAt: DateTime.utc(2026),
          ),
        );
        loadout = await app.library.saveLoadout(
          Loadout(
            id: 'l2',
            name: '그대로',
            slots: [null, null, same.id, null, null, null, null],
            updatedAt: DateTime.utc(2026),
          ),
        );
      });
      await app.pumpPage(
        tester,
        ApplyLoadoutPage(
          session: app.session,
          library: app.library,
          loadout: loadout,
        ),
      );
      await TestApp.settle(tester);

      expect(find.text('같음'), findsOneWidget);
      expect(find.text('바뀌는 슬롯 없음'), findsOneWidget);
    });

    testWidgets('이름은 같고 값만 다른 슬롯은 바뀌는 값 수를 보인다', (tester) async {
      await tester.runAsync(() async {
        await app.session.connect();
        final camera = await app.session.readSlots();
        final values = {...decodeSlot(camera[2]), 'highlight': 2.0};
        final same = await app.library.saveRecipe(
          Recipe(
            id: 'same-name',
            name: camera[2].name,
            values: values,
            updatedAt: DateTime.utc(2026),
          ),
        );
        loadout = await app.library.saveLoadout(
          Loadout(
            id: 'l4',
            name: '값만',
            slots: [null, null, same.id, null, null, null, null],
            updatedAt: DateTime.utc(2026),
          ),
        );
      });
      await app.pumpPage(
        tester,
        ApplyLoadoutPage(
          session: app.session,
          library: app.library,
          loadout: loadout,
        ),
      );
      await TestApp.settle(tester);

      expect(find.textContaining('값 1개 바뀜'), findsOneWidget);
      expect(find.text('바뀌는 슬롯 1개 · C3'), findsOneWidget);
    });

    testWidgets('쓰기가 실패하면 비교를 비우고 다시 읽게 하며 로그에 남긴다', (tester) async {
      await prepare(tester);
      app.transport.rejectSet[0xD18C] = 0x201D;

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));

      expect(find.text('저장 실패'), findsOneWidget);
      expect(find.text('다시 불러오기'), findsOneWidget);
      expect(
        app.session.log.entries.map((e) => e.$2),
        contains(startsWith('카메라에 저장 실패')),
      );
    });

    testWidgets('7슬롯 쓰기는 백업을 남기고, 레시피가 있는 슬롯만 쓰고, 걸린 시간을 보인다', (tester) async {
      await prepare(tester);
      app.transport.sent.clear();

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));

      expect(app.transport.slots[2]![0xD19D], u16(15));
      expect(app.transport.slots[1]![0xD19D], u16(1));
      expect(app.transport.slots[3]![0xD19D], u16(3));
      final backups = (await tester.runAsync(app.backups.list))!;
      expect(backups, hasLength(1));
      final backup = (await tester.runAsync(
        () => app.backups.load(backups.single),
      ))!;
      expect(backup.slots[1].props[0xD19D], u16(2), reason: '쓰기 전 값');
      expect(find.textContaining('초'), findsOneWidget);
      final popup = find.byType(SavePopup);
      expect(popup, findsOneWidget);
      expect(
        find.descendant(of: popup, matching: find.text('Night')),
        findsOneWidget,
      );
      expect(
        tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(2))).lit,
        isTrue,
      );
      expect(
        tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(1))).lit,
        isFalse,
      );
      await tester.pumpAndSettle();
    });

    testWidgets('저장이 끝나면 위치 권한을 먼저 묻고, 위치와 세트를 기록한다', (tester) async {
      app.locator.fix = (
        point: (latitude: 35.6587, longitude: 139.7005),
        accuracy: 8,
      );
      await prepare(tester);

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));
      await TestApp.settle(tester);

      expect(app.locator.accessRequests, 1);
      final saved = app.placeLogStore.logs.single;
      expect(saved.loadoutName, '야간');
      expect(saved.slots, [null, 'Night', null, null, null, null, null]);
      expect(saved.location, (latitude: 35.6587, longitude: 139.7005));
      expect(saved.model, app.session.model);
    });

    testWidgets('위치 권한을 거부해도 저장하고 위치 없이 기록한다', (tester) async {
      app.locator
        ..granted = false
        ..failure = const LocateException('denied', '위치 권한이 없습니다');
      await prepare(tester);

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));
      await TestApp.settle(tester);

      expect(app.transport.slots[2]![0xD19D], u16(15));
      expect(app.placeLogStore.logs.single.missingReason, '위치 권한이 없습니다');
    });

    testWidgets('카메라가 값을 거부하면 저장 팝업 대신 실패 팝업을 띄우고 기록하지 않는다', (tester) async {
      await prepare(tester);
      app.transport.rejectSet[0xD19D] = 0x201D;

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));
      await TestApp.settle(tester);

      expect(find.text('저장 실패'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SavePopup),
          matching: find.textContaining('C2 하이라이트'),
        ),
        findsOneWidget,
      );
      expect(app.placeLogStore.logs, isEmpty);
    });

    testWidgets('레시피가 하나도 없는 세트는 카메라 작업 전에 멈추고 알린다', (tester) async {
      app.backups.directory.createSync(recursive: true);
      await tester.runAsync(() async {
        loadout = await app.library.saveLoadout(
          Loadout(
            id: 'l4',
            name: '빈 세트',
            slots: List.filled(7, null),
            updatedAt: DateTime.utc(2026),
          ),
        );
        await app.session.connect();
      });
      await app.pumpPage(
        tester,
        ApplyLoadoutPage(
          session: app.session,
          library: app.library,
          loadout: loadout,
          placeLogger: app.placeLogger,
        ),
      );
      await TestApp.settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      app.transport.sent.clear();

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));

      expect(find.text('세트에 레시피가 없습니다'), findsOneWidget);
      expect(app.transport.propWrites, isEmpty);
      expect(app.backups.directory.listSync(), isEmpty);
      expect(app.locator.accessRequests, 0);
      expect(app.placeLogStore.logs, isEmpty);
    });

    testWidgets('저장이 실패하면 기록하지 않는다', (tester) async {
      await prepare(tester);
      app.transport.rejectSet[0xD18C] = 0x201D;

      await TestApp.tapAndWait(tester, find.text('카메라에 저장'));
      await TestApp.settle(tester);

      expect(app.placeLogStore.logs, isEmpty);
    });
  });
}
