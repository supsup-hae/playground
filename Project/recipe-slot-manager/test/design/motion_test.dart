import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

void main() {
  double opacityOf(WidgetTester tester, String text) => tester
      .widget<FadeTransition>(
        // The nearest one; the route above fades too.
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  test('Reveal: 차례 사이가 줄어들며(물결) 일곱 번째 뒤로는 같이 시작한다', () {
    final gaps = [
      for (var i = 1; i < AppMotion.waveMs.length; i++)
        AppMotion.waveMs[i] - AppMotion.waveMs[i - 1],
    ];
    for (var i = 1; i < gaps.length; i++) {
      expect(gaps[i], lessThan(gaps[i - 1]));
    }
    expect(Reveal.delayOf(20), Reveal.delayOf(6));
  });

  testWidgets('Reveal: 뒤 차례일수록 늦게 나타나고, 끝나면 모두 보인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            Reveal(child: Text('a')),
            Reveal(index: 3, child: Text('b')),
          ],
        ),
      ),
    );
    await tester.pump(Reveal.delayOf(3) - const Duration(milliseconds: 20));

    expect(opacityOf(tester, 'a'), greaterThan(0));
    expect(opacityOf(tester, 'b'), 0, reason: '아직 차례가 아니다');

    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'a'), 1);
    expect(opacityOf(tester, 'b'), 1);
  });

  testWidgets('Arrive: 연결 실패 카드는 96% 에서 흐림과 함께 커진다', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Arrive(shake: true, child: Text('a')),
      ),
    );
    await tester.pump();
    final scales = tester
        .widgetList<Transform>(
          find.ancestor(of: find.text('a'), matching: find.byType(Transform)),
        )
        .map((t) => t.transform.entry(0, 0));
    expect(scales.reduce((a, b) => a < b ? a : b), closeTo(0.96, 0.001));
    expect(find.byType(ImageFiltered), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(ImageFiltered), findsNothing);
  });

  testWidgets('움직임 줄이기면 Reveal 은 바로 보인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Reveal(index: 5, child: Text('a')),
        ),
      ),
    );

    expect(opacityOf(tester, 'a'), 1);
  });

  testWidgets('PressScale: 누르는 동안 작아졌다 떼면 돌아오고, 안쪽 누르기는 그대로 닿는다', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PressScale(
            child: TextButton(onPressed: () => taps++, child: const Text('a')),
          ),
        ),
      ),
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(scale(), AppMotion.pressScale);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(taps, 1);
  });

  testWidgets('showAppDialog: 커지며 나타나고, 바깥을 누르면 닫힌다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppDialog<void>(
              context: context,
              builder: (_) => const Dialog(child: Text('창')),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('열기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final scale = tester.widget<ScaleTransition>(
      find
          .ancestor(of: find.text('창'), matching: find.byType(ScaleTransition))
          .first,
    );
    expect(scale.scale.value, lessThan(1), reason: '작게 시작한다');

    await tester.pumpAndSettle();
    expect(find.text('창'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('창'), findsNothing);
  });

  testWidgets('테마의 버튼은 누르는 동안 작아진다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Center(
          child: FilledButton(onPressed: () {}, child: const Text('a')),
        ),
      ),
    );
    Iterable<double> scales() => tester
        .widgetList<AnimatedScale>(
          find.descendant(
            of: find.byType(FilledButton),
            matching: find.byType(AnimatedScale),
          ),
        )
        .map((s) => s.scale);
    expect(scales(), everyElement(1));

    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(scales(), everyElement(AppMotion.pressScale));
    await gesture.up();
    await tester.pumpAndSettle();
  });
}
