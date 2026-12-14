import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/camera/slot_backup_store.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/notch_nav_bar.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/ptp/ptp_string.dart';
import 'package:recipe_slot_manager/ptp/ptp_transport.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';
import 'package:recipe_slot_manager/ui/settings_plates.dart';
import 'package:recipe_slot_manager/ui/slots_page.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

import '../support/fake_ptp_transport.dart';
import '../support/test_app.dart';

const film = 0xD192;
const grain = 0xD195;
const shadow = 0xD19E;
const highlight = 0xD19D;

/// Null when the shutter does not offer [label], else whether it can be
/// pressed.
Future<bool?> shutter(WidgetTester tester, String label) async {
  await tester.pumpAndSettle();
  if (find.text(label).evaluate().isEmpty) return null;
  return tester.widget<InkWell>(find.byKey(ShutterBar.buttonKey)).onTap != null;
}

void main() {
  late TestApp app;
  late Directory root;
  late FakePtpTransport transport;
  late SlotBackupStore store;

  setUp(() {
    app = TestApp();
    root = app.backups.directory..createSync(recursive: true);
    transport = app.transport;
    store = app.backups;
  });

  tearDown(() => app.dispose());

  Future<void> pumpPage(WidgetTester tester, {Size? size}) =>
      app.pumpShell(tester, index: 2, size: size ?? TestApp.largeWindow);

  Future<void> tapAndWait(WidgetTester tester, Finder finder) =>
      TestApp.tapAndWait(tester, finder);

  Future<void> connectAndRead(WidgetTester tester, {Size? size}) async {
    await pumpPage(tester, size: size);
    await tapAndWait(tester, find.byTooltip('연결'));
  }

  /// The slot pane's list (the first scrollable may be a sideways chip row).
  final paneScroll = find
      .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
      .first;

  /// Picks [slot]; on phones that also opens its editor.
  Future<void> selectSlot(WidgetTester tester, int slot) async {
    // Phone cards are tall enough that a lower slot starts off screen.
    await tester.scrollUntilVisible(
      find.byKey(SlotsPage.slotKey(slot)),
      100,
      scrollable: paneScroll,
    );
    await tester.ensureVisible(find.byKey(SlotsPage.slotKey(slot)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SlotsPage.slotKey(slot)));
    await tester.pumpAndSettle();
  }

  /// Opens the head's "more" menu and picks restore.
  Future<void> openRestore(WidgetTester tester) async {
    await tester.tap(find.byKey(SlotsPage.moreKey));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.text('백업에서 복원'));
  }

  /// [field] 줄을 고르고, 그 묶음의 선택지에서 [option] 을 누른다.
  Future<void> choose(WidgetTester tester, String field, String option) async {
    // Large text pushes the row below the fold, where the list has not built it.
    await tester.scrollUntilVisible(
      find.byKey(SlotsPage.rowKey(field)),
      100,
      scrollable: paneScroll,
    );
    await tester.ensureVisible(find.byKey(SlotsPage.rowKey(field)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SlotsPage.rowKey(field)));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(KnobSelector<double>),
        matching: find.text(option),
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<String, double> cameraValues(int slot) => decodeSlot(
    SlotSnapshot(slot: slot, name: '', props: transport.slots[slot]!),
  );

  Future<void> closePopup(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  }

  testWidgets('연결 후 C1–C7 을 읽으면 슬롯마다 이름과 필름이 보인다', (tester) async {
    await connectAndRead(tester);

    expect(find.text('X-T5'), findsOneWidget);
    for (var slot = 1; slot <= 7; slot++) {
      expect(find.byKey(SlotsPage.slotKey(slot)), findsOneWidget);
    }
    expect(find.text('Recipe 5'), findsOneWidget);
    expect(find.text('PRO Neg. Std'), findsWidgets);
  });

  testWidgets('슬롯을 고르면 그 슬롯의 값을 FILM·WHITE BALANCE·TONE 묶음으로 보인다', (
    tester,
  ) async {
    await connectAndRead(tester);

    await selectSlot(tester, 5);

    expect(find.text('C5'), findsWidgets);
    for (final title in ['FILM', 'WHITE BALANCE', 'TONE']) {
      expect(find.text(title), findsWidgets);
    }
    expect(
      find.descendant(
        of: find.byKey(SlotsPage.rowKey('grain')),
        matching: find.text('STRONG, LARGE'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(SlotsPage.rowKey('highlight')),
        matching: find.text('+0.5'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('값을 바꾸면 저장 단추가 켜지고, 되돌리면 꺼진다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    expect(await shutter(tester, 'C5에 저장'), isNull);

    await choose(tester, 'grain', 'OFF');

    expect(await shutter(tester, 'C5에 저장'), isTrue);
    expect(find.textContaining('→'), findsNothing, reason: '바뀐 값을 늘어놓지 않는다');

    await choose(tester, 'grain', 'STRONG, LARGE');
    expect(await shutter(tester, 'C5에 저장'), isNull);
  });

  testWidgets('값을 바꿔 쓰면 백업을 먼저 남기고 카메라에 쓴다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');

    await tapAndWait(tester, find.text('C5에 저장'));

    expect(transport.slots[5]![grain], u16(1));
    final backups = await tester.runAsync(store.list);
    expect(backups, hasLength(1));
    await closePopup(tester);
  });

  testWidgets('쓰기 전 백업과 비교 기준은 카메라에서 새로 읽은 값이다', (tester) async {
    await connectAndRead(tester);
    // 화면에서 읽은 뒤 카메라 본체에서 C5 섀도가 바뀐 상황.
    transport.slots[5]![shadow] = u16(77);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');

    await tapAndWait(tester, find.text('C5에 저장'));

    final files = (await tester.runAsync(store.list))!;
    final backup = (await tester.runAsync(() => store.load(files.single)))!;
    expect(backup.slots[4].props[shadow], u16(77));
    expect(transport.slots[5]![shadow], u16(77));
    expect(transport.slots[5]![grain], u16(1));
    await closePopup(tester);
  });

  testWidgets('한 슬롯을 써도 다른 슬롯의 수정은 남는다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 4);
    await choose(tester, 'grain', 'OFF');
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');

    await tapAndWait(tester, find.text('C5에 저장'));
    await closePopup(tester);
    await selectSlot(tester, 4);

    expect(await shutter(tester, 'C4에 저장'), isTrue);
  });

  testWidgets('레시피로 바꾸면 그 레시피 이름과 값을 슬롯에 쓴다', (tester) async {
    await tester.runAsync(
      () => app.library.saveRecipe(
        Recipe(
          id: 'r-night',
          name: 'Night',
          values: const {'filmSimulation': 0x10, 'highlight': 1.5},
          updatedAt: DateTime.utc(2026),
        ),
      ),
    );
    await connectAndRead(tester);
    await selectSlot(tester, 5);

    await tester.tap(find.byKey(SlotsPage.recipeMenuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Night').last);
    await tester.pumpAndSettle();

    expect(find.text('현재 카메라 설정: Recipe 5'), findsOneWidget);
    expect(find.textContaining('→'), findsNothing, reason: '값 차이는 보이지 않는다');
    await tapAndWait(tester, find.text('C5에 저장'));

    expect(transport.slots[5]![FujiProp.presetName], encodePtpString('Night'));
    expect(cameraValues(5)['filmSimulation'], 0x10);
    expect(cameraValues(5)['highlight'], 1.5);
    final popup = find.byType(SavePopup);
    expect(
      find.descendant(of: popup, matching: find.text('Night')),
      findsOneWidget,
    );
    await closePopup(tester);
  });

  testWidgets('긴 레시피 이름은 카메라 슬롯이 받는 25자까지만 쓴다', (tester) async {
    const long = 'Kodachrome Sunset Boulevard 64';
    await tester.runAsync(
      () => app.library.saveRecipe(
        Recipe(
          id: 'r-long',
          name: long,
          values: const {'filmSimulation': 0x10},
          updatedAt: DateTime.utc(2026),
        ),
      ),
    );
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await tester.tap(find.byKey(SlotsPage.recipeMenuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(long).last);
    await tester.pumpAndSettle();

    await tapAndWait(tester, find.text('C5에 저장'));

    expect(
      transport.slots[5]![FujiProp.presetName],
      encodePtpString(long.substring(0, 25).trimRight()),
    );
    await closePopup(tester);
  });

  testWidgets('쓰지 않은 변경이 있으면 복원 전에 버릴지 묻고, 취소하면 남긴다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');

    await openRestore(tester);
    expect(find.textContaining('저장하지 않은 변경'), findsOneWidget);
    await tapAndWait(
      tester,
      find.descendant(of: find.byType(AlertDialog), matching: find.text('취소')),
    );

    expect(await shutter(tester, 'C5에 저장'), isTrue);
  });

  testWidgets('복원 창은 팝업 테마의 좁은 폭(320)이 아니라 제 폭(480)을 쓴다', (tester) async {
    await tester.runAsync(
      () =>
          File('${root.path}/slots-20990101-000000-000.json')
              .writeAsString('{}'),
    );
    await connectAndRead(tester);
    await openRestore(tester);

    expect(tester.getSize(find.byType(PlateCard).last).width, 480);
  });

  for (final scale in [1.6, 2.0]) {
    testWidgets('360 폭에서 글자 $scale배여도 넘치지 않는다', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.runAsync(app.session.connect);
      await pumpPage(tester, size: const Size(360, 800));
      await selectSlot(tester, 5);
      await choose(tester, 'grain', 'OFF');
      await tester.scrollUntilVisible(
        find.text('C5에 저장'),
        -100,
        scrollable: paneScroll,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('C5에 저장'), findsOneWidget);
    });
  }

  testWidgets('다른 탭에 다녀와도 저장하지 않은 수정이 남는다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');
    expect(find.text('C5에 저장'), findsOneWidget);

    await tester.tap(find.byKey(NotchNavBar.cellKey(0)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(NotchNavBar.cellKey(2)));
    await tester.pumpAndSettle();

    expect(await shutter(tester, 'C5에 저장'), isTrue, reason: '바꾼 값이 그대로다');
  });

  testWidgets('⋯ 메뉴에서 세트를 고르면 확인 창을 거쳐 C1–C7 에 쓰고, 카메라에 있는 세트는 고를 수 없다', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final night = await app.library.saveRecipe(
        Recipe(
          id: 'r-night',
          name: 'Night',
          values: const {'filmSimulation': 0x11},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await app.library.saveLoadout(
        Loadout(
          id: 'l1',
          name: '야간',
          slots: [null, night.id, null, null, null, null, null],
          updatedAt: DateTime.utc(2026),
        ),
      );
    });
    await connectAndRead(tester);
    final set = find.byKey(SlotsPage.loadoutKey('l1'));

    // Cancel first: nothing is written.
    await tester.tap(find.byKey(SlotsPage.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(set);
    await tester.pumpAndSettle();
    expect(find.text('"야간" 세트를 카메라에 저장'), findsOneWidget);
    await tapAndWait(
      tester,
      find.descendant(of: find.byType(AlertDialog), matching: find.text('취소')),
    );
    expect(
      transport.slots[2]![FujiProp.presetName],
      isNot(encodePtpString('Night')),
    );

    await tester.tap(find.byKey(SlotsPage.moreKey));
    await tester.pumpAndSettle();
    await tester.tap(set);
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(confirmLoadoutKey));
    expect(transport.slots[2]![FujiProp.presetName], encodePtpString('Night'));
    await closePopup(tester);

    expect(find.text('Night'), findsWidgets, reason: '새로 읽은 C2');
    // A3: the written slot's dot rippled once; the block under the cards
    // names the set now on the camera.
    final column = tester.widget<SlotColumn>(find.byType(SlotColumn));
    expect(column.writing, isNull);
    expect(column.done, {2});
    expect(
      find.descendant(
        of: find.byKey(SlotsPage.wholeKey),
        matching: find.text('야간'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(SlotsPage.moreKey));
    await tester.pumpAndSettle();
    expect(
      tester.widget<PopupMenuItem<VoidCallback>>(set).enabled,
      isFalse,
      reason: '이미 카메라에 있다',
    );
  });

  group('A3 넓은 창 슬롯 카드', () {
    testWidgets('1200 이상이면 카드와 C1–C7 전체 칸, 바꾼 슬롯의 점에 고리를 단다', (tester) async {
      await connectAndRead(tester);

      expect(tester.widget<SlotColumn>(find.byType(SlotColumn)).cards, isTrue);
      expect(find.byKey(SlotsPage.wholeKey), findsOneWidget);
      expect(find.text('같은 세트 없음'), findsOneWidget);
      expect(find.byKey(SlotColumn.ringKey(5)), findsNothing);

      await selectSlot(tester, 5);
      await choose(tester, 'grain', 'OFF');
      expect(find.byKey(SlotColumn.ringKey(5)), findsOneWidget);

      // Below 1200 the slots are rows again; the ring stays.
      TestApp.useWindow(tester, const Size(1100, 900));
      await tester.pumpAndSettle();
      expect(tester.widget<SlotColumn>(find.byType(SlotColumn)).cards, isFalse);
      expect(find.byKey(SlotsPage.wholeKey), findsNothing);
      expect(find.byKey(SlotColumn.ringKey(5)), findsOneWidget);
      expect(await shutter(tester, 'C5에 저장'), isTrue, reason: '수정이 남는다');
    });

    testWidgets('한 슬롯을 쓰면 그 점이 쓰는 동안 켜지고, 다 쓰면 물결 하나', (tester) async {
      await connectAndRead(tester);
      await selectSlot(tester, 3);
      await selectSlot(tester, 5);
      await choose(tester, 'grain', 'OFF');

      await tapAndWait(tester, find.text('C5에 저장'));

      final column = tester.widget<SlotColumn>(find.byType(SlotColumn));
      expect(column.writing, isNull);
      expect(column.done, {5});
      expect(column.pending, isEmpty);
      await closePopup(tester);
    });
  });

  testWidgets('다른 화면이 슬롯을 바꿔 쓰면 그 슬롯의 저장하지 않은 수정은 버린다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');
    await selectSlot(tester, 4);
    await choose(tester, 'grain', 'OFF');

    // Another screen wrote C5 (a set save) and read the camera back.
    transport.slots[5]![shadow] = u16(77);
    await tester.runAsync(
      () => app.session.run('다른 화면', app.session.readSlots),
    );
    await tester.pumpAndSettle();

    await selectSlot(tester, 5);
    expect(
      await shutter(tester, 'C5에 저장'),
      isNull,
      reason: '옛 값에 대고 한 수정은 버린다',
    );
    await selectSlot(tester, 4);
    expect(
      await shutter(tester, 'C4에 저장'),
      isTrue,
      reason: '바뀌지 않은 슬롯의 수정은 남는다',
    );
    expect(
      [for (final (_, line) in app.session.log.entries) line],
      contains('C5 카메라 값이 바뀌어 저장 전 수정값 지움'),
      reason: '버린 수정은 기록에 알린다',
    );
    expect(
      [for (final (_, line) in app.session.log.entries) line]
          .where((l) => l.startsWith('C4 카메라 값 변경으로')),
      isEmpty,
    );
  });

  testWidgets('넓은 화면은 제목이 "카메라"이고 그 아래 줄에 기종을 적는다', (tester) async {
    await connectAndRead(tester);

    expect(find.text('카메라'), findsWidgets);
    expect(find.text('X-T5 · 사용자 설정 C1–C7'), findsOneWidget);
  });

  testWidgets('휴대폰 폭에서는 C1–C7 목록에서 고르고, 설정 편집으로 들어갔다 돌아온다', (tester) async {
    await tester.runAsync(app.session.connect);
    await pumpPage(tester, size: const Size(412, 915));

    await tester.tap(find.byKey(SlotsPage.slotKey(3)));
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('사용자 설정 목록으로'),
      findsOneWidget,
      reason: '한 번 눌러 바로 편집',
    );
    expect(find.byType(SettingsPlates), findsOneWidget);

    await tester.tap(find.byTooltip('사용자 설정 목록으로'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPlates), findsNothing);
    expect(find.text('C3 설정 편집 →'), findsNothing, reason: '줄을 누르면 편집이라 단추가 없다');

    await tester.tap(find.byKey(SlotsPage.slotKey(3)));
    await tester.pumpAndSettle();
    expect(
      find.byType(SettingsPlates),
      findsOneWidget,
      reason: '같은 줄을 다시 눌러 다시 연다',
    );
    expect(tester.takeException(), isNull);
  });

  Future<void> restoreFrom(WidgetTester tester, String content) async {
    await tester.runAsync(
      () =>
          File('${root.path}/slots-20990101-000000-000.json')
              .writeAsString(content),
    );
    await openRestore(tester);
    // The newest backup (this file) is picked first.
    await tapAndWait(tester, find.text('사용자 설정 복원'));
  }

  testWidgets('카메라 값이 앱이 모르는 코드면 그 코드를 보인다', (tester) async {
    // The fake camera puts the slot number in every property: WB 0x0001 is
    // not a mode the app knows.
    await connectAndRead(tester);

    expect(find.text('알 수 없는 값'), findsWidgets);
    expect(find.text('0x0001'), findsWidgets);
    // Plates with values the app could not name say how many (N4).
    expect(find.textContaining('못 읽음'), findsWidgets);
  });

  testWidgets('카메라가 없으면 제목과 빈 슬롯 C1–C7을 보이고, 확인할 것은 눌러야 펼친다', (tester) async {
    await pumpPage(tester);

    expect(find.byType(WaitingSlots), findsOneWidget);
    expect(find.text('연결 안 됨'), findsOneWidget);
    for (var slot = 1; slot <= 7; slot++) {
      expect(find.text('C$slot'), findsOneWidget);
    }
    expect(find.text('사용자 설정 불러오기'), findsNothing, reason: '카메라가 없으면 읽을 수 없다');
    expect(find.textContaining('PC 연결 모드'), findsNothing, reason: '접혀 있다');

    await tester.tap(find.byKey(WaitingSlots.helpKey));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('PC 연결 모드'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('휴대폰 폭·글자 2배에서도 연결 대기 안내가 넘치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPage(tester, size: const Size(360, 800));
    await tester.tap(find.byKey(WaitingSlots.helpKey));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
  });

  testWidgets('C1–C7 을 읽는 동안 기종 다이얼 로딩을 보이고, 다 읽으면 슬롯을 보인다', (tester) async {
    await pumpPage(tester);
    // Connecting reads C1–C7 itself; the fake pauses commands, not connect.
    final gate = Completer<void>();
    transport.pause = gate.future;

    await tester.tap(find.byTooltip('연결'));
    await tester.pump();
    final loader = find.byType(DialSpinLoader);
    expect(loader, findsOneWidget);
    expect(tester.widget<DialSpinLoader>(loader).model, 'X-T5');

    transport.pause = null;
    gate.complete();
    await TestApp.settle(tester);
    expect(loader, findsNothing);
    expect(find.text('Recipe 7'), findsOneWidget);
  });

  testWidgets('슬롯을 쓰면 그 슬롯 번호와 이름으로 저장 팝업을 띄우고, 잠시 뒤 닫는다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 7);
    await choose(tester, 'filmSimulation', 'MONOCHROME');

    await tapAndWait(tester, find.text('C7에 저장'));

    final popup = find.byType(SavePopup);
    expect(popup, findsOneWidget);
    expect(
      find.descendant(of: popup, matching: find.text('C7')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: popup, matching: find.text('Recipe 7')),
      findsOneWidget,
    );
    expect(
      tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(7))).lit,
      isTrue,
    );

    await closePopup(tester);
    expect(popup, findsNothing);
  });

  testWidgets('쓰기가 실패하면 실패 팝업을 띄우고, 다시 시도로 다시 쓴다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 7);
    await choose(tester, 'filmSimulation', 'MONOCHROME');
    transport.failure = const PtpTransportException('USB 연결이 끊겼습니다');

    await tapAndWait(tester, find.text('C7에 저장'));

    expect(find.text('저장 실패'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SavePopup),
        matching: find.textContaining('USB 연결이 끊겼습니다'),
      ),
      findsOneWidget,
      reason: '위쪽 막대에도 같은 이유가 보인다',
    );
    expect(
      find.textContaining('수정한 값은 그대로 남아 있습니다'),
      findsOneWidget,
      reason: '쓰지 못한 편집이 남아 있다고 알린다',
    );

    transport.failure = null;
    await tester.tap(find.text('다시 시도'));
    await TestApp.settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('저장 실패'), findsNothing);
    expect(find.byType(SavePopup), findsOneWidget, reason: '다시 연결해 쓰고 저장 팝업');
    expect(transport.slots[7]![film], u16(0x06));
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  });

  Finder inPopup(String text) => find.descendant(
    of: find.byType(SavePopup),
    matching: find.textContaining(text),
  );

  Future<void> closeFailure(WidgetTester tester) async {
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
  }

  testWidgets('카메라가 값을 거부하면 그 필드로 실패 팝업을 띄우고, 거부한 값만 저장할 것으로 남긴다', (
    tester,
  ) async {
    await tester.runAsync(
      () => app.library.saveRecipe(
        Recipe(
          id: 'r-night',
          name: 'Night',
          values: const {'filmSimulation': 0x10, 'highlight': 1.5},
          updatedAt: DateTime.utc(2026),
        ),
      ),
    );
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await tester.tap(find.byKey(SlotsPage.recipeMenuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Night').last);
    await tester.pumpAndSettle();
    transport.rejectSet[highlight] = 0x201D;

    await tapAndWait(tester, find.text('C5에 저장'));

    expect(find.text('저장 실패'), findsOneWidget);
    expect(inPopup('일부 설정값을 저장하지 못했습니다: C5 하이라이트'), findsOneWidget);
    expect(cameraValues(5)['filmSimulation'], 0x10, reason: '받아들인 값은 썼다');
    await closeFailure(tester);
    expect(
      find.descendant(
        of: find.byKey(SlotsPage.rowKey('highlight')),
        matching: find.text('+1.5'),
      ),
      findsOneWidget,
      reason: '거부한 값은 저장할 것으로 남는다',
    );
    expect(find.textContaining('현재 카메라 설정:'), findsNothing, reason: '이름은 썼다');
    expect(await shutter(tester, 'C5에 저장'), isTrue);
    expect(
      app.session.log.entries.map((e) => e.$2),
      contains('C5 D19D: 거부 (0x201d)'),
    );
  });

  testWidgets('복원할 때 카메라가 값을 거부하면 복원 팝업 대신 실패 팝업을 띄운다', (tester) async {
    await connectAndRead(tester);
    await tester.runAsync(app.session.backupFromCamera);
    final file = (await tester.runAsync(store.list))!.single;
    final json = (await tester.runAsync(file.readAsString))!;
    transport.rejectSet[grain] = 0x201D;

    await restoreFrom(tester, json);

    expect(find.text('저장 실패'), findsOneWidget);
    expect(inPopup('C1 그레인 효과'), findsOneWidget);
    await closeFailure(tester);
  });

  testWidgets('복원은 백업의 값을 카메라에 쓰고, 그 전에 지금 값을 백업한다', (tester) async {
    await connectAndRead(tester);
    await tester.runAsync(app.session.backupFromCamera);
    final file = (await tester.runAsync(store.list))!.single;
    final json = (await tester.runAsync(file.readAsString))!;
    // Changed on the camera after the backup.
    transport.slots[3]![shadow] = u16(77);

    await restoreFrom(tester, json);

    expect(transport.slots[3]![shadow], u16(3));
    final files = (await tester.runAsync(store.list))!;
    final loaded = [
      for (final f in files) (await tester.runAsync(() => store.load(f)))!,
    ];
    final before = loaded.singleWhere((b) => b.reason == '복원 전');
    expect(before.slots[2].props[shadow], u16(77));
    await closePopup(tester);
  });

  group('카메라 레시피를 보관함으로', () {
    /// The menu closes first; the library writes (seven recipes, each a
    /// file write) run after it, until the log says they are done.
    Future<void> saved(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        if (app.session.log.entries.last.$2.startsWith('레시피로 저장')) break;
        await TestApp.settle(tester);
      }
      await tester.pumpAndSettle();
    }

    Future<void> menu(WidgetTester tester, Key item) async {
      await tester.tap(find.byKey(SlotsPage.moreKey));
      await tester.pumpAndSettle();
      await tapAndWait(tester, find.byKey(item));
      await saved(tester);
    }

    testWidgets('레시피로 모두 저장은 슬롯마다 레시피를 만들고, 다시 해도 늘지 않는다', (tester) async {
      await connectAndRead(tester);

      await menu(tester, SlotsPage.keepAllKey);
      final count = app.library.recipes.length;
      expect(count, greaterThan(0));
      expect(
        app.session.log.entries.last.$2,
        allOf(startsWith('레시피로 저장:'), contains('새 레시피 $count개')),
      );

      await menu(tester, SlotsPage.keepAllKey);
      expect(app.library.recipes, hasLength(count));
      expect(app.session.log.entries.last.$2, contains('변경 없음 $count개'));
    });

    testWidgets('넓은 창 왼쪽 아래 칸의 두 단추도 ⋯ 메뉴와 같은 일을 한다', (tester) async {
      await connectAndRead(tester);

      await tapAndWait(tester, find.byKey(SlotsPage.wholeKeepAllKey));
      await saved(tester);
      expect(app.library.recipes, isNotEmpty);

      await tapAndWait(tester, find.byKey(SlotsPage.wholeSaveAsSetKey));
      expect(find.byType(LoadoutEditorPage), findsOneWidget);
    });

    testWidgets('슬롯 하나는 레시피 메뉴 옆 단추로 저장한다', (tester) async {
      await connectAndRead(tester);
      await selectSlot(tester, 3);

      await tapAndWait(tester, find.byKey(SlotsPage.keepSlotKey));
      await saved(tester);

      expect(app.library.recipes, hasLength(1));
      expect(app.library.recipes.single.name, app.session.lastSlots![2].name);
      await tester.pumpAndSettle();
    });

    testWidgets('쓰지 않은 값이 있는 슬롯은 레시피로 저장 단추가 쉰다', (tester) async {
      await connectAndRead(tester);
      await selectSlot(tester, 5);
      await choose(tester, 'grain', 'OFF');

      expect(
        tester
            .widget<AppIconButton>(find.byKey(SlotsPage.keepSlotKey))
            .onPressed,
        isNull,
      );
    });

    testWidgets('세트로 저장은 레시피를 저장하고 이름을 정할 세트 편집 화면을 연다', (tester) async {
      await connectAndRead(tester);

      await menu(tester, SlotsPage.saveAsSetKey);

      expect(find.byType(LoadoutEditorPage), findsOneWidget);
      final name = tester.widget<TextField>(
        find.byKey(LoadoutEditorPage.nameKey),
      );
      expect(name.controller!.text, startsWith('카메라 '));
      expect(app.library.loadouts, isEmpty, reason: '세트는 이름을 정해 저장할 때');

      await tester.enterText(find.byKey(LoadoutEditorPage.nameKey), '도쿄 밤');
      await TestApp.tapAndWait(tester, find.byKey(ShutterBar.buttonKey));
      await tester.pumpAndSettle();

      final set = app.library.loadouts.single;
      expect(set.name, '도쿄 밤');
      final recipes = app.library.slotRecipes(set);
      expect(
        recipes.whereType<Recipe>(),
        hasLength(app.library.recipes.length),
      );
      expect(
        loadoutOnCamera(recipes, app.session.lastSlots),
        isTrue,
        reason: '지금 카메라에 든 세트로 보인다',
      );
    });

    testWidgets('세트를 저장하지 않고 나오면 레시피는 보관함에 남았다고 알린다', (tester) async {
      await connectAndRead(tester);
      await menu(tester, SlotsPage.saveAsSetKey);
      final count = app.library.recipes.length;

      await tester.tap(find.byTooltip('세트 목록으로'));
      await tester.pumpAndSettle();
      // A new set asks before leaving; leaving drops only the set.
      if (find.text('버리기').evaluate().isNotEmpty) {
        await tester.tap(find.text('버리기'));
        await tester.pumpAndSettle();
      }

      expect(app.library.loadouts, isEmpty);
      expect(app.library.recipes, hasLength(count));
      expect(find.textContaining('세트는 저장하지 않았습니다'), findsOneWidget);
    });
  });

  testWidgets('백업에서 복원하면 C1–C7 점이 모두 켜지는 복원 팝업을 띄운다', (tester) async {
    await connectAndRead(tester);
    await tester.runAsync(app.session.backupFromCamera);
    final file = (await tester.runAsync(store.list))!.single;
    final json = (await tester.runAsync(file.readAsString))!;

    await restoreFrom(tester, json);

    expect(find.text('복원'), findsOneWidget);
    for (var slot = 1; slot <= 7; slot++) {
      expect(
        tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(slot))).lit,
        isTrue,
      );
    }
    await closePopup(tester);
  });

  testWidgets('백업이 하나도 없으면 "백업 없음" 이고 복원 단추는 꺼져 있다', (tester) async {
    await connectAndRead(tester);
    final files = (await tester.runAsync(store.list))!;
    for (final file in files) {
      await tester.runAsync(file.delete);
    }

    await openRestore(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('백업 없음'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '사용자 설정 복원'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('형식이 잘못된 백업은 "읽을 수 없음" 으로 보이고 고를 수 없다', (tester) async {
    await connectAndRead(tester);
    transport.sent.clear();

    await restoreFrom(tester, '{"model": "X-T5", "slots": "broken"}');

    expect(find.text('읽을 수 없음'), findsOneWidget);
    expect(transport.propWrites, isEmpty);
  });

  testWidgets('복원할 백업은 최신이 위에, 때·이유·든 슬롯과 함께 보이고, 닫으면 아무것도 쓰지 않는다', (
    tester,
  ) async {
    await connectAndRead(tester);
    await tester.runAsync(
      () => app.session.backupFromCamera(reason: '세트 저장 전'),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.runAsync(() => app.session.backupFromCamera(reason: '복원 전'));
    transport.sent.clear();

    await openRestore(tester);

    expect(
      tester.getTopLeft(find.text('복원 전')).dy,
      lessThan(tester.getTopLeft(find.text('세트 저장 전')).dy),
    );
    expect(find.bySemanticsLabel(RegExp('슬롯 7개')), findsNWidgets(2));
    await tapAndWait(tester, find.text('닫기'));
    expect(find.text('사용자 설정 복원'), findsNothing);
    expect(transport.propWrites, isEmpty);
  });

  testWidgets('다른 카메라의 백업은 쓰지 않고 실패 팝업으로 알린다', (tester) async {
    await connectAndRead(tester);
    transport.sent.clear();

    await restoreFrom(
      tester,
      '{"model": "X-H2", "createdAt": "2026-10-16T00:00:00.000Z", '
      '"slots": [{"slot": 1, "name": "C1", "props": {"D19D": "0f00"}}]}',
    );

    expect(inPopup('다른 카메라의 백업입니다'), findsOneWidget);
    expect(transport.propWrites, isEmpty);
    expect(
      app.session.log.entries.map((e) => e.$2),
      contains(contains('X-H2')),
    );
    await closeFailure(tester);
    expect(find.byKey(SlotsPage.slotKey(1)), findsOneWidget, reason: '쓰지 않았다');
  });

  testWidgets('백업할 때 읽지 못한 값이 있으면 쓰지 않고 실패로 알린다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');
    transport
      ..unsupported.add(0xD1A1)
      ..sent.clear();

    await tapAndWait(tester, find.text('C5에 저장'));

    expect(inPopup('백업할 설정값을 읽지 못했습니다: C1 고감도 노이즈 감소'), findsOneWidget);
    expect(transport.propWrites, isEmpty);
    expect(await tester.runAsync(store.list), isEmpty);
  });

  testWidgets('백업을 저장하지 못하면 쓰지 않는다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');
    // A plain file where the backup folder goes: saving fails even as root.
    root.deleteSync(recursive: true);
    File(root.path).writeAsStringSync('');
    transport.sent.clear();

    await tapAndWait(tester, find.text('C5에 저장'));

    expect(find.text('저장 실패'), findsOneWidget);
    expect(transport.propWrites, isEmpty);
    expect(transport.slots[5]![grain], u16(5));
  });

  testWidgets('읽은 뒤 다른 카메라가 연결되면 읽기 전에는 그 카메라에 쓰지 않는다', (tester) async {
    await connectAndRead(tester);
    await selectSlot(tester, 5);
    await choose(tester, 'grain', 'OFF');
    // Another body plugged in, and reading it failed: the screen still
    // shows the first camera's slots.
    await tester.runAsync(() async {
      app.session.markDisconnected();
      transport
        ..model = 'X-H2'
        ..rejectSet[FujiProp.presetSlot] = 0x2005;
      await app.session.connect();
      transport.rejectSet.clear();
    });
    await tester.pumpAndSettle();
    expect(app.session.model, 'X-H2');
    transport.sent.clear();

    await tapAndWait(tester, find.text('C5에 저장'));

    expect(inPopup('다른 카메라가 연결되었습니다'), findsOneWidget);
    expect(transport.propWrites, isEmpty);
    expect(await tester.runAsync(store.list), isEmpty);
  });
}
