import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';

Future<BuildContext> _pumpHost(
  WidgetTester tester, {
  bool reduceMotion = false,
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          body: Builder(
            builder: (context) {
              captured = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    ),
  );
  return captured;
}

List<bool> _dots(WidgetTester tester) => [
  for (var i = 1; i <= 7; i++)
    tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(i))).lit,
];

void main() {
  testWidgets('저장한 슬롯 점만 켜고, 번호·이름·완료 문구를 보인다', (tester) async {
    final context = await _pumpHost(tester);
    showSavePopup(
      context,
      big: 'C3',
      slots: const [3],
      names: const ['CAFE-ETERNA'],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('C3'), findsOneWidget);
    expect(find.text('CAFE-ETERNA'), findsOneWidget);
    expect(find.text('저장'), findsOneWidget);
    expect(_dots(tester), [false, false, true, false, false, false, false]);
  });

  testWidgets('여러 슬롯을 저장하면 이름 앞에 슬롯 번호를 붙인다', (tester) async {
    final context = await _pumpHost(tester);
    showSavePopup(
      context,
      big: '도쿄 밤 산책',
      slots: const [1, 2],
      names: const ['Night', 'Day'],
      done: '세트 저장',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.text('C1'), findsOneWidget);
    expect(find.text('C2'), findsOneWidget);
    expect(find.text('세트 저장'), findsOneWidget);
    expect(_dots(tester), [true, true, false, false, false, false, false]);
  });

  testWidgets('sweep 이면 C1–C7 점이 모두 켜진다', (tester) async {
    final context = await _pumpHost(tester);
    showSavePopup(
      context,
      big: 'v4',
      names: const ['CAFE-ETERNA'],
      sweep: true,
      done: '수정 완료',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2000));

    expect(_dots(tester), everyElement(isTrue));
    expect(find.text('수정 완료'), findsOneWidget);
  });

  testWidgets('조금 뒤 저절로 닫히고, 누르면 바로 닫힌다', (tester) async {
    final context = await _pumpHost(tester);
    showSavePopup(context, big: 'C3', slots: const [3], names: const ['A']);
    await tester.pump();
    expect(find.byType(SavePopup), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsNothing);

    showSavePopup(context, big: 'C4', slots: const [4], names: const ['B']);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(SavePopup));
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsNothing);
  });

  testWidgets('화면 읽기는 번호·이름·완료 문구를 한 번에 알린다', (tester) async {
    final handle = tester.ensureSemantics();
    final context = await _pumpHost(tester);
    showSavePopup(
      context,
      big: 'C3',
      slots: const [3],
      names: const ['CAFE-ETERNA'],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    expect(find.bySemanticsLabel('C3 CAFE-ETERNA 저장'), findsOneWidget);
    handle.dispose();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('움직임 줄이기면 처음부터 점이 켜진 채로 보인다', (tester) async {
    final context = await _pumpHost(tester, reduceMotion: true);
    showSavePopup(context, big: 'C5', slots: const [5], names: const ['A']);
    await tester.pump();
    await tester.pump();

    expect(_dots(tester), [false, false, false, false, true, false, false]);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('실패 팝업은 어느 슬롯이 왜 안 됐는지 보이고, 점 대신 빈 고리를 둔다', (tester) async {
    final context = await _pumpHost(tester);
    showSaveFailure(
      context,
      big: 'C3',
      slot: 3,
      name: 'CAFE-ETERNA',
      reason: 'USB 연결이 끊겼습니다',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('저장 못 함'), findsOneWidget);
    expect(find.text('USB 연결이 끊겼습니다'), findsOneWidget);
    expect(_dots(tester), everyElement(isFalse));
    expect(
      tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(3))).failed,
      isTrue,
    );

    await tester.tap(find.byType(SavePopup));
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsNothing);
  });

  testWidgets('다시 시도를 누르면 닫고 다시 시도한다', (tester) async {
    var retried = 0;
    final context = await _pumpHost(tester);
    showSaveFailure(
      context,
      big: 'C3',
      slot: 3,
      reason: 'USB 연결이 끊겼습니다',
      onRetry: () => retried++,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(retried, 1);
    expect(find.byType(SavePopup), findsNothing);
  });
}
