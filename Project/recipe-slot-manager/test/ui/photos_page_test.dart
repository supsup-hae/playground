import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place.dart';
import 'package:recipe_slot_manager/photo/place_log.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/photo_sources_panel.dart';
import 'package:recipe_slot_manager/ui/photo_filters.dart';
import 'package:recipe_slot_manager/ui/photo_list_view.dart';
import 'package:recipe_slot_manager/ui/photo_peek.dart';
import 'package:recipe_slot_manager/ui/photos_page.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';

import '../support/test_app.dart';

const eterna = 0x10;
const classicNeg = 0x11;

void main() {
  late TestApp app;

  const shibuya = (latitude: 35.6587, longitude: 139.7005);
  const harajuku = (latitude: 35.6702, longitude: 139.7027);
  const namba = (latitude: 34.6662, longitude: 135.5012);

  IndexedPhoto photo(
    String name, {
    DateTime? shotAt,
    GeoPoint? location,
    int? film,
  }) => IndexedPhoto(
    sourceId: 's1',
    file: (id: name, name: name, size: 1, modifiedMs: 1),
    info: PhotoInfo(
      shotAt: shotAt,
      utcOffset: const Duration(hours: 9),
      location: location,
      model: 'X-T5',
      recipe: {'filmSimulation': ?film?.toDouble(), 'highlight': -2},
    ),
  );

  Future<void> seed(WidgetTester tester) => tester.runAsync(() async {
    await app.photoStore.saveSource(
      const PhotoSource(
        id: 's1',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        location: '/photos',
      ),
    );
    await app.photoStore.replacePhotos('s1', [
      photo(
        'a.jpg',
        shotAt: DateTime.utc(2025, 10, 12, 15, 26),
        location: shibuya,
        film: eterna,
      ),
      photo(
        'b.jpg',
        shotAt: DateTime.utc(2025, 10, 12, 16),
        location: harajuku,
        film: eterna,
      ),
      photo(
        'c.jpg',
        shotAt: DateTime.utc(2025, 10, 14, 9),
        location: namba,
        film: classicNeg,
      ),
      photo('d.jpg', shotAt: DateTime.utc(2026, 3, 1), film: eterna),
      photo('e.jpg'),
    ]);
    await app.placeStore.save(
      placeKey(shibuya),
      const Place(
        country: '일본',
        admin: '도쿄도',
        locality: '시부야구',
        subLocality: '진난',
      ),
    );
    await app.placeStore.save(
      placeKey(harajuku),
      const Place(
        country: '일본',
        admin: '도쿄도',
        locality: '시부야구',
        subLocality: '진구마에',
      ),
    );
    await app.placeStore.save(
      placeKey(namba),
      const Place(country: '일본', admin: '오사카부', locality: '오사카시'),
    );
  });

  Future<void> seedLogs(WidgetTester tester) => tester.runAsync(() async {
    await app.placeLogStore.add(
      PlaceLog(
        id: 'tokyo',
        loggedAt: DateTime.utc(2025, 10, 12, 6),
        utcOffset: const Duration(hours: 9),
        location: shibuya,
        accuracy: 12,
        loadoutId: 'l1',
        loadoutName: '도쿄 밤',
        slots: ['Eterna 밤', null, null, null, null, null, 'Classic Neg.'],
      ),
    );
    await app.placeLogStore.add(
      PlaceLog(
        id: 'home',
        loggedAt: DateTime.utc(2026, 3, 1),
        utcOffset: const Duration(hours: 9),
        loadoutId: 'l2',
        loadoutName: '아침 산책',
        slots: List.filled(7, null),
        missingReason: '위치 권한이 없습니다',
      ),
    );
    await app.placeStore.save(
      placeKey(shibuya),
      const Place(
        country: '일본',
        admin: '도쿄도',
        locality: '시부야구',
        subLocality: '진난',
      ),
    );
  });

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<void> pumpPhotos(
    WidgetTester tester, {
    Size size = TestApp.largeWindow,
    PhotoSource? picked,
    bool photos = true,
    bool logs = false,
  }) async {
    if (photos) await seed(tester);
    if (logs) await seedLogs(tester);
    await app.pumpPage(
      tester,
      Scaffold(
        body: PhotosPage(
          setup: app.photos(addSource: (_) async => picked),
          library: app.library,
        ),
      ),
      size: size,
    );
    await tester.pumpAndSettle();
  }

  /// Opens photo [id]: on wide windows a tap shows it beside the grid
  /// ([PhotoPeek]) and "크게 보기" opens it.
  Future<void> openPhoto(WidgetTester tester, String id) async {
    await tester.tap(find.byKey(ValueKey('photo-$id')));
    await tester.pumpAndSettle();
    if (find.byKey(PhotoPeek.openKey).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(PhotoPeek.openKey));
      await tester.pumpAndSettle();
    }
  }

  /// [finder] inside the grid, not the picked photo beside it.
  Finder inList(Finder finder) =>
      find.descendant(of: find.byType(PhotoListView), matching: finder);

  /// The count above the results (day heads in the list also count).
  Finder countText(String text) => find.byElementPredicate(
    (e) =>
        e.widget is Text &&
        (e.widget as Text).data == text &&
        e.findAncestorWidgetOfExactType<PhotoListView>() == null,
  );

  /// A filter panel row by its label.
  Finder row(String label) => find.widgetWithText(PhotoFilterRow, label);

  /// The count shown on a filter panel row.
  String rowCount(WidgetTester tester, String label) => tester
      .widget<Text>(
        find.descendant(
          of: row(label),
          matching: find.byKey(PhotoFilterRow.countKey),
        ),
      )
      .data!;

  Future<void> pick(WidgetTester tester, String menu, String option) async {
    await tester.tap(find.text(menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option).last);
    await tester.pumpAndSettle();
  }

  testWidgets('사진이 없으면 거르기 판 없이 가운데에 "사진 폴더 없음"과 폴더 고르기', (tester) async {
    await pumpPhotos(tester, photos: false);

    expect(find.text('사진 폴더 없음'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '폴더 고르기'), findsOneWidget);
    expect(find.byType(PhotoFilterRow), findsNothing);
    expect(find.text('0장'), findsNothing);
    final area = tester.getRect(find.byType(EmptyArea));
    expect(
      tester.getCenter(find.text('사진 폴더 없음')).dx,
      closeTo(area.center.dx, 1),
    );
  });

  testWidgets('출처가 없어도 다른 기기에서 받은 사진은 목록에 보인다', (tester) async {
    await tester.runAsync(
      () => app.photoStore.replaceOtherDevice([
        IndexedPhoto(
          sourceId: otherDeviceSourceId,
          file: (id: 'k', name: 'DSCF9999.JPG', size: 0, modifiedMs: 0),
          info: PhotoInfo(shotAt: DateTime.utc(2026, 5, 5)),
        ),
      ]),
    );
    await pumpPhotos(tester, photos: false);

    expect(find.text('사진 출처를 추가하세요'), findsNothing);
    expect(countText('1장'), findsOneWidget);
    expect(inList(find.text('다른 기기')), findsOneWidget);
  });

  testWidgets('다른 기기 사진은 썸네일 자리에 "다른 기기", 상세에 "현재 기기에 없는 사진"', (tester) async {
    await seed(tester);
    await tester.runAsync(
      () => app.photoStore.replaceOtherDevice([
        IndexedPhoto(
          sourceId: otherDeviceSourceId,
          file: (id: 'k', name: 'DSCF9999.JPG', size: 0, modifiedMs: 0),
          info: PhotoInfo(shotAt: DateTime.utc(2026, 5, 5)),
        ),
      ]),
    );
    await app.pumpPage(
      tester,
      Scaffold(
        body: PhotosPage(setup: app.photos(), library: app.library),
      ),
    );
    await tester.pumpAndSettle();

    expect(inList(find.text('다른 기기')), findsOneWidget);
    await openPhoto(tester, 'k');

    expect(find.text('현재 기기에 없는 사진입니다'), findsOneWidget);
  });

  group('기록 보기', () {
    testWidgets('세트 저장 기록을 달마다 실버 판에 최신순으로, 때·세트·도시·슬롯 수와 함께 보인다', (
      tester,
    ) async {
      await pumpPhotos(tester, logs: true);

      await tester.tap(find.text('기록'));
      await tester.pumpAndSettle();

      expect(countText('기록 2개'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('2026. 03')).dy,
        lessThan(tester.getTopLeft(find.text('2025. 10')).dy),
      );
      expect(find.text('10. 12  15:00'), findsOneWidget);
      expect(find.text('도쿄 밤'), findsOneWidget);
      expect(find.text('시부야구, 일본'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('슬롯 2개')), findsOneWidget);
      expect(find.text('03. 01  09:00'), findsOneWidget);
      expect(find.text('위치 없음'), findsWidgets);
      expect(
        row('ETERNA/CINEMA'),
        findsNothing,
        reason: '필름 시뮬레이션은 사진에만 쓰는 조건',
      );
    });

    testWidgets('기록 줄을 누르면 주소·정확도·레시피를 시트로 보인다', (tester) async {
      await pumpPhotos(tester, logs: true);
      await tester.tap(find.text('기록'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('도쿄 밤'));
      await tester.pumpAndSettle();

      final sheet = find.byType(BottomSheet);
      for (final text in [
        '15:00 · 도쿄 밤',
        '일본 도쿄도 시부야구 진난 (약 12m)',
        'C1 Eterna 밤 · C7 Classic Neg.',
      ]) {
        expect(
          find.descendant(of: sheet, matching: find.text(text)),
          findsOneWidget,
        );
      }

      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('아침 산책'));
      await tester.pumpAndSettle();
      expect(find.text('위치 없음 (위치 권한이 없습니다)'), findsOneWidget);
    });

    testWidgets('검색어와 지역 조건을 기록에도 쓴다', (tester) async {
      await pumpPhotos(tester, logs: true);
      await tester.tap(find.text('기록'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '산책');
      await tester.pump(PhotosPage.typingPause);
      await tester.pumpAndSettle();
      expect(countText('기록 1개'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      app.photoFilter.value = const PhotoFilter(country: '일본');
      await tester.pumpAndSettle();
      expect(find.text('도쿄 밤'), findsOneWidget);
      expect(find.text('아침 산책'), findsNothing);
    });

    testWidgets('사진 출처가 없어도 기록을 보이고, 기록이 없으면 안내한다', (tester) async {
      await pumpPhotos(tester, photos: false);
      await tester.tap(find.text('기록'));
      await tester.pumpAndSettle();
      expect(find.text('기록 없음'), findsOneWidget);

      await seedLogs(tester);
      await tester.pumpAndSettle();
      expect(find.text('도쿄 밤'), findsOneWidget);
    });

    testWidgets('지도에서 세트 저장 위치를 켜면 기록 점이 보이고, 누르면 그 기록', (tester) async {
      await pumpPhotos(tester, logs: true);
      await tester.tap(find.text('지도'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('log-tokyo')), findsNothing);

      expect(rowCount(tester, '세트 저장 위치'), '1');
      await tester.tap(row('세트 저장 위치'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const ValueKey('log-tokyo'))),
        const Size.square(AppControl.touchMin),
      );
      await tester.tap(find.byKey(const ValueKey('log-tokyo')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('15:00 · 도쿄 밤'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('목록은 날짜별로 최신순, 날짜 줄에 장소 이름을 보인다', (tester) async {
    // Without the picked photo beside the grid (A1-3), which repeats the date.
    await pumpPhotos(tester, size: const Size(1100, 1400));

    expect(countText('5장'), findsOneWidget);
    final dates = ['2026-03-01', '2025-10-14', '2025-10-12', '날짜 없음'];
    final tops = [
      // The day head, after the month head that also says 날짜 없음.
      for (final d in dates) tester.getTopLeft(find.textContaining(d).last).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(find.text('2025-10-12 · 시부야구, 일본'), findsOneWidget);
    expect(find.text('2025-10-14 · 오사카시, 일본'), findsOneWidget);
  });

  testWidgets('검색어로 거른다', (tester) async {
    await pumpPhotos(tester);

    await tester.enterText(find.byType(TextField), '시부야 eterna');
    await tester.pump(PhotosPage.typingPause);
    await tester.pumpAndSettle();

    expect(countText('2장'), findsOneWidget);
  });

  testWidgets('필름 판의 줄로 거르고, 걸린 조건 칩을 누르면 푼다', (tester) async {
    await pumpPhotos(tester);

    expect(rowCount(tester, 'CLASSIC Neg.'), '1');
    await tester.tap(row('CLASSIC Neg.'));
    await tester.pumpAndSettle();

    expect(countText('1장'), findsOneWidget);
    expect(app.photoFilter.value.films, {classicNeg});

    await tester.tap(find.bySemanticsLabel('CLASSIC Neg. 조건 풀기'));
    await tester.pumpAndSettle();
    expect(app.photoFilter.value.films, isEmpty);
    expect(countText('5장'), findsOneWidget);
  });

  testWidgets('레시피 칩은 그 레시피로 찍은 사진 수를 보이고, 누르면 거른다', (tester) async {
    await tester.runAsync(() async {
      await app.library.saveRecipe(
        Recipe(
          id: 'r1',
          name: 'Eterna 밤',
          values: {'filmSimulation': eterna.toDouble(), 'highlight': -2},
          updatedAt: DateTime.utc(2026),
        ),
      );
      await app.library.saveRecipe(
        Recipe(
          id: 'r2',
          name: '쓰지 않은 레시피',
          values: {'filmSimulation': eterna.toDouble(), 'highlight': 3},
          updatedAt: DateTime.utc(2026),
        ),
      );
    });
    await pumpPhotos(tester);

    expect(row('쓰지 않은 레시피'), findsNothing);
    expect(rowCount(tester, 'Eterna 밤'), '3');
    await tester.tap(row('Eterna 밤'));
    await tester.pumpAndSettle();

    expect(countText('3장'), findsOneWidget);
    expect(app.photoFilter.value.recipes, {'r1'});
  });

  testWidgets('고른 레시피로 찍은 사진이 없어져도 칩이 남아 해제할 수 있다', (tester) async {
    await tester.runAsync(
      () => app.library.saveRecipe(
        Recipe(
          id: 'r1',
          name: '바꾼 레시피',
          values: {'filmSimulation': eterna.toDouble(), 'highlight': 3},
          updatedAt: DateTime.utc(2026),
        ),
      ),
    );
    app.photoFilter.value = const PhotoFilter(recipes: {'r1'});
    await pumpPhotos(tester);

    expect(rowCount(tester, '바꾼 레시피'), '0');
    await tester.tap(row('바꾼 레시피'));
    await tester.pumpAndSettle();

    expect(app.photoFilter.value.recipes, isEmpty);
  });

  testWidgets('연도를 고르면 걸린 조건 칩이 생긴다', (tester) async {
    await pumpPhotos(tester);

    await pick(tester, '연도', '2025');

    expect(countText('3장'), findsOneWidget);
    expect(find.bySemanticsLabel('2025년 조건 풀기'), findsOneWidget);
  });

  testWidgets('연도를 고른 뒤 전체를 고르면 해제된다', (tester) async {
    await pumpPhotos(tester);
    await pick(tester, '연도', '2025');

    await pick(tester, '연도', '전체');

    expect(countText('5장'), findsOneWidget);
    expect(app.photoFilter.value.year, isNull);
  });

  testWidgets('판 머리의 지우기는 그 판의 조건을 모두 푼다', (tester) async {
    await pumpPhotos(tester);
    await pick(tester, '연도', '2025');
    await tester.tap(row('위치 없음'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('DATE & PLACE 지우기'));
    await tester.pumpAndSettle();

    expect(app.photoFilter.value.year, isNull);
    expect(app.photoFilter.value.noLocationOnly, isFalse);
  });

  testWidgets('지역은 나라 → 광역 → 도시 차례로 고르고, 해제할 수 있다', (tester) async {
    await pumpPhotos(tester);

    await pick(tester, '지역', '일본');
    expect(countText('3장'), findsOneWidget);

    await pick(tester, '지역', '도쿄도');
    expect(countText('2장'), findsOneWidget);
    expect(find.text('일본 › 도쿄도'), findsWidgets);

    await pick(tester, '지역', '전체');
    expect(countText('5장'), findsOneWidget);
  });

  testWidgets('위치 없음 줄은 위치 없는 사진만 보인다', (tester) async {
    await pumpPhotos(tester);

    expect(rowCount(tester, '위치 없음'), '2');
    await tester.tap(row('위치 없음'));
    await tester.pumpAndSettle();

    expect(countText('2장'), findsOneWidget);
  });

  testWidgets('지도에서 묶인 점을 누르면 그 사진 목록, 사진을 누르면 상세', (tester) async {
    await pumpPhotos(tester);

    await tester.tap(find.text('지도'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsWidgets);

    final cluster = find.byKey(const ValueKey('cluster-2'));
    expect(cluster, findsOneWidget, reason: '시부야·하라주쿠 2장이 한 점');
    await tester.tap(cluster);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('photo-a.jpg')).last);
    await tester.pumpAndSettle();

    expect(find.byType(PhotoDetailPage), findsOneWidget);
  });

  group('A1③ 고른 사진 곁 칸', () {
    testWidgets('넓은 창에서 사진을 누르면 상세 대신 오른쪽 360 칸에 보이고, 크게 보기로 연다', (
      tester,
    ) async {
      await pumpPhotos(tester);
      expect(find.byType(PhotoPeek), findsOneWidget);
      expect(tester.getSize(find.byType(PhotoPeek)).width, PhotoPeek.width);

      await tester.tap(find.byKey(const ValueKey('photo-a.jpg')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoDetailPage), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(PhotoListView.pickedKey),
          matching: find.byKey(const ValueKey('photo-a.jpg')),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(PhotoPeek.openKey));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoDetailPage), findsOneWidget);
    });

    testWidgets('창 폭이 1920·1200 을 넘나들어도 고른 사진이 남는다', (tester) async {
      final pickedB = find.descendant(
        of: find.byKey(PhotoListView.pickedKey),
        matching: find.byKey(const ValueKey('photo-b.jpg')),
      );
      await seed(tester);
      await app.pumpShell(tester, index: 3, size: const Size(2560, 1300));
      await tester.pumpAndSettle();
      expect(pickedB, findsNothing, reason: '처음에는 다른 사진이 골라져 있다');
      await tester.tap(find.byKey(const ValueKey('photo-b.jpg')));
      await tester.pumpAndSettle();
      expect(pickedB, findsOneWidget);

      for (final size in [
        const Size(1100, 860),
        const Size(2560, 1300),
        const Size(1440, 900),
      ]) {
        TestApp.useWindow(tester, size);
        await tester.pumpAndSettle();
        if (size.width >= AppBreakpoints.wide) {
          expect(pickedB, findsOneWidget, reason: '$size');
        }
      }
    });

    testWidgets('1200 보다 좁으면 곁 칸 없이 누르면 바로 상세', (tester) async {
      await pumpPhotos(tester, size: const Size(1100, 900));
      expect(find.byType(PhotoPeek), findsNothing);

      await tester.tap(find.byKey(const ValueKey('photo-a.jpg')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoDetailPage), findsOneWidget);
    });
  });

  group('사진 상세', () {
    Future<void> openA(WidgetTester tester) => openPhoto(tester, 'a.jpg');

    testWidgets('목록에서 연 상세는 몇 번째인지 보이고 이전·다음 사진으로 넘긴다', (tester) async {
      await pumpPhotos(tester);
      await openA(tester);

      final counter = find.textContaining(RegExp(r'^\d+ / \d+$'));
      expect(counter, findsOneWidget);
      final first = tester.widget<Text>(counter).data!;
      await tester.tap(find.byTooltip('다음 사진'));
      await tester.pumpAndSettle();

      expect(find.byType(PhotoDetailPage), findsOneWidget);
      expect(tester.widget<Text>(counter).data, isNot(first));
      await tester.tap(find.byTooltip('이전 사진'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(counter).data, first);
    });

    testWidgets('사진을 넘기는 동안 머리는 서 있고 사진만 옆으로 감긴다', (tester) async {
      await pumpPhotos(tester);
      await openA(tester);
      final back = tester.getRect(find.byTooltip('사진 목록으로'));
      final photo = tester.getRect(find.byKey(PhotoDetailPage.imageKey));

      await tester.tap(find.byTooltip('다음 사진'));
      await tester.pump();
      await tester.pump(AppMotion.advance ~/ 2);

      expect(tester.getRect(find.byTooltip('사진 목록으로')), back);
      final moving = tester.getRect(find.byKey(PhotoDetailPage.imageKey).first);
      expect(moving.top, photo.top, reason: '가로로만 감긴다');
      expect(moving.left, lessThan(photo.left));
      await tester.pumpAndSettle();
    });

    testWidgets('사진 아래 한 줄에 레시피·필름·값·시각·기종·장소를 보인다', (tester) async {
      await pumpPhotos(tester);
      await openA(tester);

      for (final title in ['SHOT', 'RECIPE', 'PLACE']) {
        expect(find.text(title), findsNothing, reason: '판 없이 한 줄');
      }
      final photo = tester.getRect(find.byKey(PhotoDetailPage.imageKey));
      for (final text in [
        '2025-10-12 15:26 (+09:00)',
        'X-T5',
        '이름 없는 설정',
        'ETERNA/CINEMA',
      ]) {
        expect(find.text(text), findsOneWidget);
        expect(
          tester.getTopLeft(find.text(text)).dy,
          greaterThan(photo.bottom),
        );
      }
      expect(find.textContaining('하이라이트'), findsOneWidget);
      expect(find.text('일본 도쿄도 시부야구 진난 · 지도'), findsOneWidget);
    });

    testWidgets('같은 레시피가 없으면 레시피로 가져와 바로 저장하고, 그 레시피를 보인다', (tester) async {
      await pumpPhotos(tester);
      await openA(tester);

      await TestApp.tapAndWait(tester, find.text('레시피로 가져오기'));
      await tester.pumpAndSettle();

      final saved = app.library.recipes.single;
      expect(saved.name, 'a');
      expect(saved.values['highlight'], -2);
      expect(find.text('a'), findsOneWidget);
      expect(find.text('v1  →'), findsOneWidget);
    });

    testWidgets('레시피로 가져오기를 빠르게 두 번 눌러도 한 번만 저장한다', (tester) async {
      await pumpPhotos(tester);
      await openA(tester);

      final button = find.text('레시피로 가져오기');
      await tester.tap(button);
      await tester.tap(button);
      await TestApp.settle(tester);
      await tester.pumpAndSettle();

      expect(app.library.recipes, hasLength(1));
    });

    testWidgets('같은 레시피가 있으면 이름과 버전을 보이고, 누르면 레시피 편집', (tester) async {
      await tester.runAsync(
        () => app.library.saveRecipe(
          Recipe(
            id: 'r1',
            name: 'Eterna 밤',
            values: {'filmSimulation': eterna.toDouble(), 'highlight': -2},
            updatedAt: DateTime.utc(2026),
          ),
        ),
      );
      await pumpPhotos(tester);
      await openA(tester);

      expect(find.text('Eterna 밤'), findsOneWidget);
      await tester.tap(find.text('v1  →'));
      await tester.pumpAndSettle();

      expect(find.byType(RecipeEditorPage), findsOneWidget);
    });

    testWidgets('넓은 화면에서 사진은 폭을 다 쓰고, 지도는 장소를 눌러야 그 아래에 받는다', (tester) async {
      await pumpPhotos(tester);
      await openA(tester);

      final photo = tester.getRect(find.byKey(PhotoDetailPage.imageKey));
      final page = tester.getRect(find.byType(PhotoDetailPage));
      expect(photo.width, greaterThan(page.width - 2 * AppSpacing.lg - 4));
      expect(find.byKey(PhotoDetailPage.placeKey), findsNothing);
      expect(find.byType(FlutterMap), findsNothing);

      await tester.tap(find.byKey(PhotoDetailPage.showMapKey));
      await tester.pumpAndSettle();
      final place = tester.getRect(find.byKey(PhotoDetailPage.placeKey));
      expect(place.top, greaterThan(photo.bottom));
      expect(find.text('일본 도쿄도 시부야구 진난 · 지도 닫기'), findsOneWidget);
    });
  });

  testWidgets('조건에 맞는 사진이 없으면 그렇다고 알리고, 조건 지우기로 다시 모두 보인다', (tester) async {
    await pumpPhotos(tester);

    await tester.enterText(find.byType(TextField), '없는 장소');
    await tester.pump(PhotosPage.typingPause);
    await tester.pumpAndSettle();

    expect(find.text('조건에 맞는 사진 없음'), findsOneWidget);
    await tester.tap(find.text('조건 지우기'));
    await tester.pumpAndSettle();
    expect(find.text('조건에 맞는 사진 없음'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('지도에 찍을 위치가 없으면 위치 동기화를 안내한다', (tester) async {
    await pumpPhotos(tester);
    await tester.tap(row('위치 없음'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('지도'));
    await tester.pumpAndSettle();

    expect(find.textContaining('위치가 있는 사진이 없습니다'), findsOneWidget);
  });

  testWidgets('출처 버튼은 출처 관리를 시트로 연다', (tester) async {
    await pumpPhotos(tester);

    await tester.tap(find.byKey(PhotosPage.sourcesKey));
    await tester.pumpAndSettle();

    expect(find.byType(PhotoSourcesPanel), findsOneWidget);
  });

  testWidgets('출처 시트 안의 알림은 시트 위에 보인다', (tester) async {
    await pumpPhotos(
      tester,
      picked: const PhotoSource(
        id: 'dup',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        location: '/photos',
      ),
    );
    await tester.tap(find.byKey(PhotosPage.sourcesKey));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('폴더 추가'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('이미 추가한 폴더입니다'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('찾기 조건은 화면을 다시 만들어도 남는다', (tester) async {
    await pumpPhotos(tester);
    await tester.tap(row('CLASSIC Neg.'));
    await tester.pumpAndSettle();

    await app.pumpPage(
      tester,
      Scaffold(
        body: PhotosPage(setup: app.photos(), library: app.library),
      ),
    );
    await tester.pumpAndSettle();

    expect(countText('1장'), findsOneWidget);
  });

  testWidgets('좁은 화면에서는 거르기 단추가 걸린 조건 수를 보이고 판을 연다', (tester) async {
    app.photoFilter.value = const PhotoFilter(noLocationOnly: true);
    await pumpPhotos(tester, size: const Size(412, 915));

    expect(row('위치 없음'), findsNothing, reason: '판은 접혀 있다');
    expect(find.byTooltip('조건으로 좁히기, 1개 켜짐'), findsOneWidget);

    await tester.tap(find.byKey(PhotosPage.filterKey));
    await tester.pumpAndSettle();
    expect(row('위치 없음'), findsOneWidget);
  });

  for (final size in const [Size(360, 800), Size(412, 915), Size(915, 412)]) {
    testWidgets('휴대폰 크기 $size 에서 목록·지도·상세가 넘치지 않는다', (tester) async {
      await pumpPhotos(tester, size: size, logs: true);
      expect(tester.takeException(), isNull, reason: '목록');

      await tester.tap(find.text('지도'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '지도');

      await tester.tap(find.text('기록'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '기록');

      await tester.tap(find.text('목록'));
      await tester.pumpAndSettle();
      // 가로 화면은 검색·필터 아래 목록이 짧아 내려야 보인다.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('photo-a.jpg')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.byKey(const ValueKey('photo-a.jpg')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '상세');
    });
  }
}
