import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ptp/ptp_string.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/place.dart';
import 'package:recipe_slot_manager/photo/place_log.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/apply_loadout_page.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';
import 'package:recipe_slot_manager/ui/loadout_list_page.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<Loadout> loadout(String id, String name, List<String?> slots) =>
      app.library.saveLoadout(
        Loadout(
          id: id,
          name: name,
          slots: slots,
          updatedAt: DateTime.utc(2026),
        ),
      );

  Future<void> pump(WidgetTester tester, {Size size = TestApp.largeWindow}) =>
      app.pumpPage(
        tester,
        Scaffold(
          body: LoadoutListPage(
            library: app.library,
            session: app.session,
            placeLogger: app.placeLogger,
            places: app.placeStore,
          ),
        ),
        size: size,
      );

  /// 필름 통의 화면 순서(위에서 아래, 왼쪽에서 오른쪽).
  List<String> order(WidgetTester tester, List<String> ids) {
    final at = {
      for (final id in ids)
        id: tester.getTopLeft(find.byKey(LoadoutListPage.canisterKey(id))),
    };
    return [...ids]..sort((a, b) {
      final dy = at[a]!.dy.compareTo(at[b]!.dy);
      return dy != 0 ? dy : at[a]!.dx.compareTo(at[b]!.dx);
    });
  }

  testWidgets('카드에 세트 이름, 홈 점, C1–C7 줄과 필름 이름을 보인다', (tester) async {
    await tester.runAsync(() async {
      final night = await app.library.saveRecipe(
        Recipe(
          id: 'r-night',
          name: 'Night',
          values: const {'filmSimulation': 0x11},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await loadout('l1', '야간', [night.id, null, null, null, null, null, null]);
    });
    await pump(tester);

    final card = find.byKey(LoadoutListPage.cardKey('l1'));
    Finder inCard(Finder f) => find.descendant(of: card, matching: f);
    expect(inCard(find.text('야간')), findsOneWidget);
    expect(inCard(find.text('Night')), findsOneWidget);
    expect(
      inCard(find.text(filmOf(const {'filmSimulation': 0x11}))),
      findsOneWidget,
    );
    expect(inCard(find.text('비워 둠')), findsNWidgets(6));
    for (var slot = 1; slot <= 7; slot++) {
      expect(inCard(find.text('C$slot')), findsOneWidget);
    }
    expect(inCard(find.bySemanticsLabel('슬롯 1개에 레시피')), findsOneWidget);
    expect(inCard(find.text('—')), findsOneWidget, reason: '카메라에 저장한 적 없음');
    expect(inCard(find.text('카메라')), findsNothing);
    expect(inCard(find.byTooltip('수정')), findsOneWidget);
    expect(inCard(find.byTooltip('비교')), findsOneWidget);
  });

  testWidgets('최근 카메라에 저장한 곳과 때를 보이고, 최근 저장 순으로 늘어놓는다', (tester) async {
    await tester.runAsync(() async {
      await loadout('a', '가을', List.filled(7, null));
      await loadout('b', '바다', List.filled(7, null));
      await loadout('c', '카페', List.filled(7, null));
      const shibuya = (latitude: 35.6587, longitude: 139.7005);
      await app.placeStore.save(
        placeKey(shibuya),
        const Place(country: '일본', admin: '도쿄도', locality: '시부야구'),
      );
      PlaceLog log(String id, String loadoutId, DateTime at) => PlaceLog(
        id: id,
        loggedAt: at,
        utcOffset: const Duration(hours: 9),
        location: loadoutId == 'c' ? shibuya : null,
        loadoutId: loadoutId,
        loadoutName: loadoutId,
        slots: List.filled(7, null),
      );
      await app.placeLogStore.addAll([
        log('1', 'c', DateTime.utc(2026, 10, 26, 12, 40)),
        log('2', 'b', DateTime.utc(2026, 8, 14, 1, 5)),
        log('3', 'c', DateTime.utc(2026, 9, 30, 6, 22)),
      ]);
    });
    await pump(tester);

    expect(order(tester, ['a', 'b', 'c']), ['c', 'b', 'a']);
    // The first set's card shows until another canister is picked.
    expect(find.text('시부야구   10. 26  21:40'), findsOneWidget);
    await tester.tap(find.byKey(LoadoutListPage.canisterKey('b')));
    await tester.pumpAndSettle();
    // Once on the card's last line and once in the aside beside it (wide
    // test window), which says why there is no place.
    expect(find.text('08. 14  10:05'), findsNWidgets(2), reason: '장소를 모르면 때만');
    expect(find.text('위치 없음'), findsOneWidget);

    await tester.tap(find.text('이름'));
    await tester.pumpAndSettle();

    expect(order(tester, ['a', 'b', 'c']), ['a', 'b', 'c']);
  });

  testWidgets('지금 카메라 C1–C7 과 같은 세트에만 카메라 표시를 단다', (tester) async {
    await tester.runAsync(() async {
      await app.session.connect();
      final camera = await app.session.readSlots();
      final same = await app.library.saveRecipe(
        Recipe(
          id: 'same',
          name: camera[0].name,
          values: decodeSlot(camera[0]),
          updatedAt: DateTime.utc(2026),
        ),
      );
      final other = await app.library.saveRecipe(
        Recipe(
          id: 'other',
          name: 'Other',
          values: const {'highlight': 1.5},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await loadout('on', '지금', [same.id, ...List.filled(6, null)]);
      await loadout('off', '다른', [other.id, ...List.filled(6, null)]);
    });
    await pump(tester);

    Finder mark(String id) => find.descendant(
      of: find.byKey(LoadoutListPage.canisterKey(id)),
      matching: find.text('카메라'),
    );
    expect(mark('on'), findsOneWidget);
    expect(mark('off'), findsNothing);
  });

  testWidgets('이름 정렬은 대소문자를 가리지 않고, 같은 이름은 원래 순서를 지킨다', (tester) async {
    await tester.runAsync(() async {
      await loadout('z', 'Banana', List.filled(7, null));
      await loadout('y', 'apple', List.filled(7, null));
      await loadout('x', 'Banana', List.filled(7, null));
    });
    await pump(tester);

    await tester.tap(find.text('이름'));
    await tester.pumpAndSettle();

    final listed = app.library.loadouts.map((l) => l.id).toList();
    final bananas = listed.where((id) => id != 'y').toList();
    expect(order(tester, ['x', 'y', 'z']), ['y', ...bananas]);
  });

  testWidgets('휴대폰 폭에서는 카드 단추와 정렬 단추가 44px 이상이고 긴 글도 넘치지 않는다', (tester) async {
    await tester.runAsync(() async {
      final long = await app.library.saveRecipe(
        Recipe(
          id: 'long',
          name: 'A very long recipe name for a narrow phone',
          values: const {'filmSimulation': 0x11},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await loadout('a', '가을', [long.id, ...List.filled(6, null)]);
    });
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 900));

    for (final label in ['수정', '비교']) {
      expect(
        tester.getSize(find.byTooltip(label)).height,
        greaterThanOrEqualTo(44),
        reason: label,
      );
    }
    for (final label in ['카메라에 저장', '이름']) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      expect(
        tester.getSize(button).height,
        greaterThanOrEqualTo(44),
        reason: label,
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('카드의 편집은 세트 편집을, 비교는 세트 비교를 연다', (tester) async {
    await tester.runAsync(() => loadout('a', '가을', List.filled(7, null)));
    await pump(tester);

    await tester.tap(find.byTooltip('수정'));
    await tester.pumpAndSettle();
    expect(find.byType(LoadoutEditorPage), findsOneWidget);

    await tester.tap(find.byTooltip('세트 목록으로'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('비교'));
    await tester.pumpAndSettle();
    expect(find.byType(ApplyLoadoutPage), findsOneWidget);
  });

  testWidgets('카드의 저장은 비교 화면 대신 확인 창을 거쳐 백업을 남긴 뒤 카메라에 쓴다', (tester) async {
    app.backups.directory.createSync(recursive: true);
    await tester.runAsync(() async {
      final night = await app.library.saveRecipe(
        Recipe(
          id: 'r-night',
          name: 'Night',
          values: const {'filmSimulation': 0x11},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await loadout('l1', '야간', [null, night.id, null, null, null, null, null]);
    });
    await pump(tester);

    await tester.tap(find.text('카메라에 저장'));
    await tester.pumpAndSettle();
    expect(find.text('"야간" 세트를 카메라에 저장'), findsOneWidget);
    expect(find.text('C2  Night'), findsOneWidget, reason: '레시피가 든 슬롯만');
    await TestApp.tapAndWait(tester, find.byKey(confirmLoadoutKey));

    expect(find.byType(ApplyLoadoutPage), findsNothing);
    expect(
      app.transport.slots[2]![FujiProp.presetName],
      encodePtpString('Night'),
    );
    expect(app.backups.directory.listSync(), hasLength(1));
    final backups = (await tester.runAsync(app.backups.list))!;
    final backup = (await tester.runAsync(
      () => app.backups.load(backups.single),
    ))!;
    expect(backup.slots[1].name, 'Recipe 2', reason: '쓰기 전 값');
    expect(backup.reason, '세트 "야간" 저장 전');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('세트 저장이 중간에 끊기면 바뀌었을 수 있는 슬롯과 백업을 알리고, 다시 시도로 마저 쓴다', (
    tester,
  ) async {
    app.backups.directory.createSync(recursive: true);
    await tester.runAsync(() async {
      Future<Recipe> recipe(String id, String name, double film) =>
          app.library.saveRecipe(
            Recipe(
              id: id,
              name: name,
              values: {'filmSimulation': film},
              updatedAt: DateTime.utc(2026),
            ),
          );
      final night = await recipe('r-night', 'Night', 0x11);
      final day = await recipe('r-day', 'Day', 0x10);
      await loadout('l1', '야간', [
        null,
        night.id,
        day.id,
        null,
        null,
        null,
        null,
      ]);
    });
    await pump(tester);
    // C2 takes its name and film, then the cable comes out on C3.
    app.transport.dropAfterWrites = 2;

    await tester.tap(find.text('카메라에 저장'));
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.byKey(confirmLoadoutKey));

    expect(find.text('저장 실패'), findsOneWidget);
    expect(
      find.textContaining(
        '바뀌었을 수 있는 슬롯: C2, C3\n카메라 탭 ⋯ › 백업에서 복원으로 저장 전 상태로 되돌릴 수 있습니다',
      ),
      findsOneWidget,
    );
    expect(
      app.transport.slots[2]![FujiProp.presetName],
      encodePtpString('Night'),
    );

    app.transport.failure = null;
    await tester.tap(find.text('다시 시도'));
    await TestApp.settle(tester);

    expect(find.text('저장 실패'), findsNothing);
    expect(
      app.transport.slots[3]![FujiProp.presetName],
      encodePtpString('Day'),
    );
    expect(app.backups.directory.listSync(), hasLength(2));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('확인 창에서 취소하면 카메라에 쓰지 않고 백업도 남기지 않는다', (tester) async {
    app.backups.directory.createSync(recursive: true);
    await tester.runAsync(() async {
      final night = await app.library.saveRecipe(
        Recipe(
          id: 'r-night',
          name: 'Night',
          values: const {'filmSimulation': 0x11},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await loadout('l1', '야간', [null, night.id, null, null, null, null, null]);
    });
    await pump(tester);
    final before = app.transport.slots[2]![FujiProp.presetName];

    await tester.tap(find.text('카메라에 저장'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('취소')),
    );
    await tester.pumpAndSettle();

    expect(find.text('"야간" 세트를 카메라에 저장'), findsNothing);
    expect(app.transport.slots[2]![FujiProp.presetName], before);
    expect(app.backups.directory.listSync(), isEmpty);
  });

  testWidgets('레시피가 하나도 없는 세트는 저장할 수 없다', (tester) async {
    await tester.runAsync(() => loadout('a', '가을', List.filled(7, null)));
    await pump(tester);

    final save = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '카메라에 저장'),
    );
    expect(save.onPressed, isNull);
  });

  testWidgets('넓은 창은 고른 통의 선반 줄 아래로, 휴대폰은 고른 줄 아래로 카드를 펼친다(D1·M1)', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await loadout('a', '가을', List.filled(7, null));
      await loadout('b', '바다', List.filled(7, null));
    });
    await pump(tester, size: const Size(1280, 800));
    await tester.pumpAndSettle();
    Rect at(Key key) => tester.getRect(find.byKey(key));
    final a = at(LoadoutListPage.canisterKey('a'));
    final b = at(LoadoutListPage.canisterKey('b'));
    expect(a.top, b.top, reason: '통은 선반 한 줄에');
    expect(find.byKey(LoadoutListPage.cardKey('a')), findsOneWidget);
    expect(find.byKey(LoadoutListPage.cardKey('b')), findsNothing);
    // D1: the card unfolds under the shelf row, as wide as the shelf.
    final card = at(LoadoutListPage.cardKey('a'));
    expect(card.top, greaterThan(a.bottom));
    expect(card.left, lessThanOrEqualTo(a.left));
    expect(card.right, greaterThan(b.right));

    await tester.tap(find.byKey(LoadoutListPage.canisterKey('b')));
    await tester.pumpAndSettle();
    expect(find.byKey(LoadoutListPage.cardKey('b')), findsOneWidget);
    expect(find.byKey(LoadoutListPage.cardKey('a')), findsNothing);

    await pump(tester, size: const Size(412, 915));
    await tester.pumpAndSettle();
    final rowA = at(LoadoutListPage.canisterKey('a'));
    final rowB = at(LoadoutListPage.canisterKey('b'));
    expect(rowA.left, rowB.left, reason: '휴대폰은 한 줄에 하나');
    // The picked set (b) unfolds under its own row.
    expect(at(LoadoutListPage.cardKey('b')).top, greaterThan(rowB.bottom));

    await tester.tap(find.byKey(LoadoutListPage.canisterKey('b')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(LoadoutListPage.cardKey('b')),
      findsNothing,
      reason: '다시 누르면 접힘',
    );

    await tester.tap(find.byKey(LoadoutListPage.canisterKey('a')));
    await tester.pumpAndSettle();
    expect(at(LoadoutListPage.cardKey('a')).top, greaterThan(rowA.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('휴대폰에서 처음 펼쳐져 있는 첫 세트는 한 번 누르면 접힌다', (tester) async {
    await tester.runAsync(() async {
      await loadout('a', '가을', List.filled(7, null));
      await loadout('b', '겨울', List.filled(7, null));
    });
    await pump(tester, size: const Size(412, 915));
    await tester.pumpAndSettle();
    final first =
        tester.getTopLeft(find.byKey(LoadoutListPage.canisterKey('a'))).dy <
            tester.getTopLeft(find.byKey(LoadoutListPage.canisterKey('b'))).dy
        ? 'a'
        : 'b';
    expect(find.byKey(LoadoutListPage.cardKey(first)), findsOneWidget);

    await tester.tap(find.byKey(LoadoutListPage.canisterKey(first)));
    await tester.pumpAndSettle();
    expect(find.byKey(LoadoutListPage.cardKey(first)), findsNothing);
  });

  testWidgets('휴대폰 줄은 누르면 눌렸다 돌아오고, 펼친 C1–C7 줄은 차례로 나타난다(P2)', (tester) async {
    await tester.runAsync(() async {
      await loadout('a', '가을', List.filled(7, null));
    });
    await pump(tester, size: const Size(412, 915));
    await tester.pumpAndSettle();
    final row = find.byKey(LoadoutListPage.canisterKey('a'));
    expect(
      find.descendant(of: row, matching: find.byType(PressScale)),
      findsOneWidget,
    );
    final card = find.byKey(LoadoutListPage.cardKey('a'));
    expect(
      find.descendant(of: card, matching: find.byType(Reveal)),
      findsNWidgets(7),
    );

    // Wide (D1): the same motion, the lines come in one after another.
    await pump(tester, size: const Size(1280, 800));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(LoadoutListPage.cardKey('a')),
        matching: find.byType(Reveal),
      ),
      findsNWidgets(7),
    );
  });

  testWidgets('넓은 창에서 둘째 선반 줄의 통을 고르면 그 줄과 다음 줄 사이에 펼친다(D1)', (tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 12; i++) {
        await loadout('s$i', '세트 $i', List.filled(7, null));
      }
    });
    await pump(tester, size: const Size(1280, 900));
    await tester.pumpAndSettle();
    Rect at(Key key) => tester.getRect(find.byKey(key));
    final ids = [for (var i = 0; i < 12; i++) 's$i'];
    final tops = {
      for (final id in ids) id: at(LoadoutListPage.canisterKey(id)).top,
    };
    final rows = tops.values.toSet().toList()..sort();
    expect(rows.length, greaterThan(1), reason: '선반이 두 줄 이상');
    final second = ids.firstWhere((id) => tops[id] == rows[1]);

    await tester.tap(find.byKey(LoadoutListPage.canisterKey(second)));
    await tester.pumpAndSettle();
    final card = at(LoadoutListPage.cardKey(second));
    final secondRow = at(LoadoutListPage.canisterKey(second));
    expect(card.top, greaterThan(secondRow.bottom));
    final below = ids.where(
      (id) => at(LoadoutListPage.canisterKey(id)).top > secondRow.top,
    );
    for (final id in below) {
      expect(at(LoadoutListPage.canisterKey(id)).top, greaterThan(card.bottom));
    }
    expect(tester.takeException(), isNull);
  });
}
