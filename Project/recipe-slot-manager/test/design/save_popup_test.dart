import 'dart:async';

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
      // 팝업은 대화상자 경로(오버레이)에 뜨므로 앱 전체에 설정을 준다.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.expand();
          },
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

double _progress(WidgetTester tester, int slot) =>
    tester.widget<SavePopupDot>(find.byKey(SavePopupDot.keyOf(slot))).progress;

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
    expect(_progress(tester, 5), 1, reason: '움직이지 않고 바로 켜진 상태');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('점은 차례가 오면 켜진다 (처음에는 꺼져 있다)', (tester) async {
    final context = await _pumpHost(tester);
    showSavePopup(
      context,
      big: 'C3',
      slots: const [2, 3],
      names: const ['A', 'B'],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_progress(tester, 2), 0);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(_progress(tester, 2), 1);
    expect(_progress(tester, 3), 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('이름이 일곱 개여도 낮은 화면에서 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final context = await _pumpHost(tester);
    showSavePopup(
      context,
      big: '도쿄 밤 산책',
      sans: true,
      slots: const [1, 2, 3, 4, 5, 6, 7],
      names: const ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
      done: '세트 저장',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));

    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('팝업 위에 다른 화면이 올라와도 그 화면을 닫지 않고, 팝업만 닫힌다', (tester) async {
    final context = await _pumpHost(tester);
    showSavePopup(context, big: 'C3', slots: const [3], names: const ['A']);
    await tester.pump();
    final navigator = Navigator.of(context);
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('위 화면')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('위 화면'), findsOneWidget, reason: '팝업이 위 화면을 닫으면 안 된다');

    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsNothing);
    expect(find.text('위 화면'), findsNothing);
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

    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsNothing);
  });

  testWidgets('실패 팝업은 저절로 닫히지 않고, 아무 데나 눌러도 닫히지 않는다', (tester) async {
    final context = await _pumpHost(tester);
    showSaveFailure(context, big: 'C3', slot: 3, reason: '거부');
    await tester.pump();

    await tester.pump(const Duration(seconds: 30));
    await tester.tapAt(const Offset(4, 4));
    await tester.tap(find.text('거부'));
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsOneWidget);

    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(SavePopup), findsNothing);
  });

  testWidgets('실패 팝업은 다시 시도에, 없으면 닫기에 처음 포커스를 둔다', (tester) async {
    final context = await _pumpHost(tester);
    bool focused(String label) =>
        Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

    showSaveFailure(context, big: 'C3', reason: '거부', onRetry: () {});
    await tester.pumpAndSettle();
    expect(focused('다시 시도'), isTrue);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();

    showSaveFailure(context, big: 'C3', reason: '거부');
    await tester.pumpAndSettle();
    expect(focused('닫기'), isTrue);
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
