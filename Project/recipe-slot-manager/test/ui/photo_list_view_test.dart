import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ui/photo_list_view.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

import '../support/test_app.dart';

void main() {
  PhotoEntry entry(String name, DateTime? shotAt) => (
    photo: IndexedPhoto(
      sourceId: 's1',
      file: (id: name, name: name, size: 1, modifiedMs: 1),
      info: PhotoInfo(shotAt: shotAt),
    ),
    place: null,
  );

  /// [count] photos a minute apart, newest first, ending at [end].
  List<PhotoEntry> burst(String prefix, DateTime end, int count) => [
    for (var i = 0; i < count; i++)
      entry('$prefix$i.jpg', end.subtract(Duration(minutes: i))),
  ];

  group('묶기', () {
    test('달 → 날 → 30분 넘게 쉰 곳에서 나뉜 묶음', () {
      final months = PhotoGroups.of([
        ...burst('a', DateTime(2026, 11, 3, 18), 3),
        ...burst('b', DateTime(2026, 11, 3, 14), 2),
        ...burst('c', DateTime(2026, 11, 1, 9), 1),
        ...burst('d', DateTime(2026, 10, 30, 9), 1),
        entry('x.jpg', null),
      ]);

      expect(
        [for (final m in months) m.label],
        ['2026-11', '2026-10', PhotoGroups.noDate],
      );
      final busy = months.first.days.first;
      expect(busy.label, '2026-11-03');
      expect(busy.count, 5);
      expect([for (final s in busy.sessions) s.entries.length], [3, 2]);
      expect(busy.sessions.first.span, '17:58–18:00');
      expect(months.first.count, 6);
    });

    test('날짜 없는 사진은 한 묶음', () {
      final months = PhotoGroups.of([
        entry('x.jpg', null),
        entry('y.jpg', null),
      ]);
      expect(months.single.days.single.sessions.single.entries, hasLength(2));
    });
  });

  group('목록', () {
    late TestApp app;

    setUp(() => app = TestApp());
    tearDown(() => app.dispose());

    Future<void> pump(WidgetTester tester, List<PhotoEntry> entries) =>
        app.pumpPage(
          tester,
          size: const Size(1000, 900),
          Scaffold(
            body: PhotoListView(
              entries: entries,
              thumbnails: PhotoThumbnails(app.photoIndexer),
              onOpen: (_) {},
            ),
          ),
        );

    testWidgets('긴 묶음은 두 줄만 보이고, 마지막 칸이 남은 수를 센 뒤 펴고 접는다', (tester) async {
      await pump(tester, burst('a', DateTime(2026, 11, 3, 18), 40));
      await tester.pumpAndSettle();

      // Six columns: 12 cells, the last one counting 29 more.
      expect(find.byType(PhotoThumbnail), findsNWidgets(12));
      expect(find.text('+29'), findsOneWidget);
      expect(find.text('2026-11-03'), findsOneWidget);
      expect(find.text('40장'), findsOneWidget);

      await tester.tap(find.byKey(PhotoListView.moreKey('2026-11-03', 0)));
      await tester.pumpAndSettle();
      expect(find.text('+29'), findsNothing);
      await tester.scrollUntilVisible(find.text('접기'), 300);
      expect(find.byType(PhotoThumbnail), findsWidgets);

      await tester.tap(find.text('접기'));
      await tester.pumpAndSettle();
      expect(find.text('+29'), findsOneWidget);
    });

    testWidgets('펼친 묶음은 새 사진이 앞에 들어와도 그대로 펼쳐져 있다', (tester) async {
      final a = burst('a', DateTime(2026, 11, 3, 15), 20);
      final b = burst('b', DateTime(2026, 11, 3, 11), 25);
      await pump(tester, [...a, ...b]);
      await tester.pumpAndSettle();
      expect(find.text('+9'), findsOneWidget);

      await tester.tap(find.byKey(PhotoListView.moreKey('2026-11-03', 1)));
      await tester.pumpAndSettle();
      expect(find.text('+14'), findsNothing);

      await pump(tester, [
        ...burst('c', DateTime(2026, 11, 3, 18), 30),
        ...a,
        ...b,
      ]);
      await tester.pumpAndSettle();
      expect(find.text('+19'), findsOneWidget);
      expect(find.text('+9'), findsOneWidget);
      expect(find.text('+14'), findsNothing);
    });

    testWidgets('날 머리를 누르면 그날을 접는다', (tester) async {
      await pump(tester, [
        ...burst('a', DateTime(2026, 11, 3, 18), 3),
        ...burst('b', DateTime(2026, 11, 3, 12), 2),
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(PhotoThumbnail), findsNWidgets(5));
      expect(find.text('17:58–18:00 · 3장'), findsOneWidget);

      await tester.tap(find.byKey(PhotoListView.dayKey('2026-11-03')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoThumbnail), findsNothing);
      expect(find.text('5장'), findsOneWidget, reason: '머리는 남는다');
    });

    testWidgets('달 머리에서 다른 달로 건너뛴다', (tester) async {
      await pump(tester, [
        for (var d = 28; d >= 1; d--)
          ...burst('n$d-', DateTime(2026, 11, d, 18), 12),
        for (var d = 20; d >= 2; d--)
          ...burst('o$d-', DateTime(2026, 10, d, 9), 12),
      ]);
      await tester.pumpAndSettle();
      expect(find.byKey(PhotoListView.dayKey('2026-10-20')), findsNothing);

      await tester.tap(find.text('2026-11 · 336장'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2026-10 · 228장').last);
      await tester.pumpAndSettle();

      final day = find.byKey(PhotoListView.dayKey('2026-10-20'));
      expect(day, findsOneWidget);
      // Right under the month head that stays on top.
      expect(tester.getTopLeft(day).dy, closeTo(PhotoListView.monthHeight, 1));
    });
  });
}
