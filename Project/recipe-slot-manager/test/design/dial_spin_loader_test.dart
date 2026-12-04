import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool reduceMotion = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}

/// C1–C7 이름의 지금 색.
List<Color?> _labels(WidgetTester tester) => [
  for (var slot = 1; slot <= 7; slot++)
    tester.widget<Text>(find.byKey(DialSpinLoader.labelKey(slot))).style?.color,
];

void main() {
  testWidgets('읽는 중이면 마크가 돈 뒤 C1부터 C7까지 차례로 켜지고 기종이 나타난다', (tester) async {
    await _pump(tester, const DialSpinLoader(model: 'X-T5'));

    expect(_labels(tester), everyElement(AppColors.faint));

    // 첫 점은 마크가 멈춘 뒤(0.9초)부터, 이름은 그보다 조금 늦게(1.02–1.28초) 켜진다.
    await tester.pump(const Duration(milliseconds: 1350));
    final midway = _labels(tester);
    expect(midway.first, AppColors.text);
    expect(midway.last, AppColors.faint);

    await tester.pump(const Duration(milliseconds: 1200));
    expect(_labels(tester), everyElement(AppColors.text));
    expect(find.text('X-T5'), findsOneWidget);
  });

  testWidgets('읽는 중에는 기종 아래 무엇을 하는지 글로 보이고, 대기 중에는 보이지 않는다', (tester) async {
    await _pump(tester, const DialSpinLoader(model: 'X-T5'));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('사용자 설정 불러오는 중'), findsOneWidget);
    expect(find.text('C1–C7 슬롯을 불러오고 있습니다'), findsOneWidget);

    await _pump(tester, const DialSpinLoader.waiting());
    expect(find.text('사용자 설정 불러오는 중'), findsNothing);
  });

  testWidgets('화면 읽기는 무엇을 하는 중인지 한 번에 알린다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const DialSpinLoader(model: 'X-T5'));
    expect(
      tester.getSemantics(find.bySemanticsLabel('X-T5에서 사용자 설정 불러오는 중')),
      matchesSemantics(label: 'X-T5에서 사용자 설정 불러오는 중', isLiveRegion: true),
    );

    await _pump(tester, const DialSpinLoader.waiting());
    expect(find.bySemanticsLabel('카메라 연결 대기'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('카메라가 없으면 점이 C1부터 C7까지 하나씩 계속 돈다', (tester) async {
    await _pump(tester, const DialSpinLoader.waiting());

    final seen = <int>{};
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final labels = _labels(tester);
      final bright = [
        for (var s = 0; s < 7; s++)
          if (labels[s] != AppColors.faint) s + 1,
      ];
      expect(bright.length, lessThanOrEqualTo(2), reason: '한두 개씩만 켜진다');
      seen.addAll(bright);
    }
    expect(seen, containsAll([1, 2, 3, 4, 5, 6, 7]));
    expect(find.text('X-T5'), findsNothing);
  });

  testWidgets('움직임 줄이기면 처음부터 다 켜진 채로 멈춰 있다', (tester) async {
    await _pump(
      tester,
      const DialSpinLoader(model: 'X-T5'),
      reduceMotion: true,
    );
    await tester.pump();

    expect(_labels(tester), everyElement(AppColors.text));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('대기 첫 화면에서는 C1 차례 전이라 C2–C7 이 모두 꺼져 있다', (tester) async {
    await _pump(tester, const DialSpinLoader.waiting());
    await tester.pump(const Duration(milliseconds: 100));

    expect(_labels(tester).skip(1), everyElement(AppColors.faint));
  });

  testWidgets('대기 중 움직임 줄이기면 모두 꺼진 채 멈춰 있다', (tester) async {
    await _pump(tester, const DialSpinLoader.waiting(), reduceMotion: true);
    await tester.pump();

    expect(_labels(tester), everyElement(AppColors.faint));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('도는 중에 움직임 줄이기를 켜면 멈추고, 끄면 다시 돈다', (tester) async {
    await _pump(tester, const DialSpinLoader.waiting());
    await tester.pump(const Duration(milliseconds: 500));

    await _pump(tester, const DialSpinLoader.waiting(), reduceMotion: true);
    await tester.pump();
    expect(_labels(tester), everyElement(AppColors.faint));
    expect(tester.binding.hasScheduledFrame, isFalse);

    await _pump(tester, const DialSpinLoader.waiting());
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('같은 자리에서 대기가 읽기로 바뀌면 들어오는 움직임을 한 번 하고 멈춘다', (tester) async {
    await _pump(tester, const DialSpinLoader.waiting());
    await tester.pump(const Duration(milliseconds: 700));

    await _pump(tester, const DialSpinLoader(model: 'X-T5'));
    expect(_labels(tester), everyElement(AppColors.faint));
    await tester.pump(const Duration(seconds: 3));
    expect(_labels(tester), everyElement(AppColors.text));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('낮은 칸에서는 줄어들어 넘치지 않는다', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        height: 120,
        child: FittedBox(child: DialSpinLoader(model: 'X-T5')),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('작은 크기에서도 넘치지 않는다', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 160,
        child: DialSpinLoader(model: 'X-T5', size: 72),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
