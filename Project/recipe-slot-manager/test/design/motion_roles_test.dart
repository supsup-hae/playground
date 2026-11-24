import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// The roles of the motion system (design/canvas/MotionSystem.dc.html).
void main() {
  group('ScreenTurn', () {
    Future<AnimationController> pumpTurn(WidgetTester tester) async {
      final turn = AnimationController(
        vsync: const TestVSync(),
        duration: AppMotion.open,
      );
      addTearDown(turn.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ScreenTurn(
            turn: turn,
            toward: 1,
            entering: false,
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StillChrome(child: Text('머리')),
                SizedBox(height: 300),
                Text('본문'),
              ],
            ),
          ),
        ),
      );
      return turn;
    }

    testWidgets('본문은 돌아도 StillChrome 머리는 제자리에 있다', (tester) async {
      final turn = await pumpTurn(tester);
      final head = tester.getTopLeft(find.text('머리'));
      final body = tester.getTopLeft(find.text('본문'));

      // Going out, early on while it still shows (it is gone by the half).
      turn.value = 0.1;
      await tester.pump();

      expect(
        (tester.getTopLeft(find.text('머리')) - head).distance,
        lessThan(0.5),
        reason: '머리는 돌지 않는다',
      );
      expect(
        (tester.getTopLeft(find.text('본문')) - body).distance,
        greaterThan(5),
        reason: '본문은 다이얼처럼 돈다',
      );
    });

    testWidgets('돌아가는 중에도 머리 끝의 단추가 눌린다', (tester) async {
      final turn = AnimationController(
        vsync: const TestVSync(),
        duration: AppMotion.open,
      );
      addTearDown(turn.dispose);
      var pressed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ScreenTurn(
            turn: turn,
            toward: 1,
            entering: true,
            child: Align(
              alignment: Alignment.topCenter,
              child: StillChrome(
                child: Row(
                  children: [
                    const Expanded(child: Text('머리')),
                    TextButton(
                      onPressed: () => pressed++,
                      child: const Text('끝'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final rest = tester.getCenter(find.text('끝'));
      turn.value = 0.3;
      await tester.pump();

      await tester.tapAt(rest);
      expect(pressed, 1);
    });

    testWidgets('움직임 줄이기면 돌지 않고 겹쳐 바뀌기만 한다', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final turn = await pumpTurn(tester);
      final body = tester.getTopLeft(find.text('본문'));
      turn.value = 0.5;
      await tester.pump();

      expect(tester.getTopLeft(find.text('본문')), body);
      final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
      expect(opacity.opacity, closeTo(0.5, 0.01));
    });
  });

  group('FilmStrip', () {
    Future<FilmController> pumpStrip(WidgetTester tester) async {
      final film = FilmController();
      addTearDown(film.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => film.advance(context, 1, 3),
                  child: const Text('다음'),
                ),
                Expanded(
                  child: FilmStrip(
                    controller: film,
                    count: 3,
                    itemBuilder: (_, i) => Center(child: Text('칸 $i')),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return film;
    }

    testWidgets('advance 는 감겨서 다음 칸에 선다', (tester) async {
      await pumpStrip(tester);
      await tester.tap(find.text('다음'));
      await tester.pump();
      await tester.pump(AppMotion.advance ~/ 2);
      expect(find.text('칸 0'), findsOneWidget, reason: '감기는 중에는 두 칸이 보인다');
      expect(find.text('칸 1'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('칸 0'), findsNothing);
      expect(find.text('칸 1'), findsOneWidget);
    });

    testWidgets('감기는 중에 다음을 또 누르면 두 칸 간다', (tester) async {
      final film = await pumpStrip(tester);
      await tester.tap(find.text('다음'));
      await tester.pump(AppMotion.advance ~/ 3);
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
      expect(film.page, 2);
    });

    testWidgets('끝 칸에서는 더 가지 않는다', (tester) async {
      final film = await pumpStrip(tester);
      film.jumpToPage(2);
      await tester.pump();
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
      expect(film.page, 2);
    });

    testWidgets('손가락을 따라 옆 칸으로 넘어간다', (tester) async {
      await pumpStrip(tester);
      await tester.fling(find.text('칸 0'), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('칸 1'), findsOneWidget);
    });
  });

  group('AppPageRoute', () {
    testWidgets('OpenFrom 카드에서 연 화면은 그 카드 자리에서 커진다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            pageTransitionsTheme: PageTransitionsTheme(
              builders: {
                for (final platform in TargetPlatform.values)
                  platform: const FocusPullTransitionsBuilder(),
              },
            ),
          ),
          home: Builder(
            builder: (context) => Align(
              alignment: Alignment.topLeft,
              child: OpenFrom(
                child: SizedBox(
                  width: 120,
                  height: 80,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      AppPageRoute<void>(
                        builder: (_) => const Scaffold(body: Text('상세')),
                      ),
                    ),
                    child: const Text('카드'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('카드'));
      await tester.pump();
      // The first frame of a push is laid out offstage.
      final route = ModalRoute.of(
        tester.element(find.text('상세', skipOffstage: false)),
      )!;
      expect(
        (route as AppPageRoute).origin,
        const Rect.fromLTWH(0, 0, 120, 80),
      );
      await tester.pump(AppMotion.open ~/ 4);
      expect(
        find.ancestor(of: find.text('상세'), matching: find.byType(ClipPath)),
        findsOneWidget,
        reason: '커지는 동안은 카드 모양으로 잘려 있다',
      );

      await tester.pumpAndSettle();
      expect(
        find.ancestor(of: find.text('상세'), matching: find.byType(ClipPath)),
        findsNothing,
      );
    });

    testWidgets('카드를 누른 채 끌면(스크롤) 그 카드에서 열지 않는다', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: OpenFrom(child: SizedBox(width: 120, height: 80)),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(60, 40));
      await gesture.moveBy(const Offset(0, 40));
      await gesture.up();
      expect(PressOrigin.take(), isNull);
    });

    test('누른 카드는 한 번만 쓴다', () {
      PressOrigin.record(const Rect.fromLTWH(0, 0, 10, 10));
      expect(PressOrigin.take(), isNotNull);
      expect(PressOrigin.take(), isNull);
    });

    testWidgets('여는 데 440, 닫는 데 300', (tester) async {
      final route = AppPageRoute<void>(builder: (_) => const SizedBox());
      expect(route.transitionDuration, AppMotion.open);
      expect(route.reverseTransitionDuration, AppMotion.close);
    });
  });

  group('showAppDialog 휴대폰', () {
    Future<List<Object?>> pumpPhone(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final results = <Object?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => results.add(
                await showAppDialog<bool>(
                  context: context,
                  builder: (_) => const AlertDialog(title: Text('지울까요?')),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      return results;
    }

    testWidgets('아래 끝에 붙어 엄지 가까이 온다', (tester) async {
      await pumpPhone(tester);
      final dialog = tester.getRect(find.byType(AlertDialog));
      expect(dialog.bottom, greaterThan(860 - 40));
    });

    testWidgets('아래로 끌면 닫히고 null 을 돌려준다', (tester) async {
      final results = await pumpPhone(tester);
      await tester.drag(find.text('지울까요?'), const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(find.text('지울까요?'), findsNothing);
      expect(results, [null]);
    });
  });
}
