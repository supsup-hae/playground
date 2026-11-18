import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/before_after.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tone_curve.dart';

void main() {
  testWidgets('저장할 것이 생기면 촬영 단추가 나오고, 누르면 저장하고, 없어지면 들어간다', (tester) async {
    final slot = ShutterSlot();
    final offer = ValueNotifier<SaveOffer?>(null);
    var saved = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShutterScope(
            slot: slot,
            child: ValueListenableBuilder(
              valueListenable: offer,
              builder: (_, value, _) =>
                  SaveOfferer(offer: value, child: const SizedBox()),
            ),
          ),
          bottomNavigationBar: ShutterBar(slot: slot),
        ),
      ),
    );
    expect(find.byKey(ShutterBar.buttonKey), findsNothing);

    offer.value = SaveOffer(label: 'C3에 저장', onSave: () => saved++);
    await tester.pumpAndSettle();
    expect(find.text('C3에 저장'), findsOneWidget);
    await tester.tap(find.byKey(ShutterBar.buttonKey));
    expect(saved, 1);

    offer.value = const SaveOffer(label: 'C3에 저장', busy: true);
    await tester.pump();
    await tester.pump();
    expect(find.text('저장 중'), findsOneWidget);
    await tester.tap(find.byKey(ShutterBar.buttonKey));
    expect(saved, 1, reason: '저장 중에는 다시 누를 수 없다');

    offer.value = null;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(ShutterBar.buttonKey), findsNothing);
  });

  testWidgets('같은 이름의 제안이 이어지면 누를 때 새 제안의 저장을 부른다', (tester) async {
    final slot = ShutterSlot();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(bottomNavigationBar: ShutterBar(slot: slot)),
      ),
    );
    final calls = <String>[];
    slot.offer = SaveOffer(label: '저장', onSave: () => calls.add('old'));
    await tester.pumpAndSettle();
    slot.offer = SaveOffer(label: '저장', onSave: () => calls.add('new'));
    await tester.pump();

    await tester.tap(find.byKey(ShutterBar.buttonKey));
    expect(calls, ['new']);
  });

  testWidgets('저장 중에는 "저장 중"으로 읽고 바뀌면 알린다', (tester) async {
    final slot = ShutterSlot()
      ..offer = const SaveOffer(label: 'C3에 저장', busy: true);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(bottomNavigationBar: ShutterBar(slot: slot)),
      ),
    );
    await tester.pump();

    expect(
      tester.getSemantics(find.byKey(ShutterBar.buttonKey)),
      matchesSemantics(
        label: '저장 중',
        isButton: true,
        hasEnabledState: true,
        isLiveRegion: true,
      ),
    );
    semantics.dispose();
  });

  double coreScale(WidgetTester tester) =>
      tester.getRect(find.byKey(ShutterBar.coreKey)).width / 38;

  testWidgets('누르는 동안 빨간 속이 80% 로 줄고, 떼면 돌아온다', (tester) async {
    final slot = ShutterSlot()..offer = SaveOffer(label: '저장', onSave: () {});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(bottomNavigationBar: ShutterBar(slot: slot)),
      ),
    );
    await tester.pumpAndSettle();
    expect(coreScale(tester), closeTo(1, 0.01));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(ShutterBar.buttonKey)),
    );
    await tester.pumpAndSettle();
    expect(coreScale(tester), closeTo(0.8, 0.01));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(coreScale(tester), closeTo(1, 0.01));
  });

  testWidgets('저장 중에는 속이 가운데부터 차오르고, 끝나면 저장한 값을 보인 뒤 들어간다', (tester) async {
    final slot = ShutterSlot()
      ..offer = SaveOffer(label: 'C3에 저장', onSave: () {});
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(bottomNavigationBar: ShutterBar(slot: slot)),
      ),
    );
    await tester.pumpAndSettle();

    slot.offer = const SaveOffer(
      label: 'C3에 저장',
      busy: true,
      saved: 'C3 · Night',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final early = coreScale(tester);
    await tester.pump(const Duration(milliseconds: 600));
    final later = coreScale(tester);
    expect(early, lessThan(0.5), reason: '가운데 점에서 시작한다');
    expect(later, greaterThan(early));
    expect(find.text('저장 중'), findsOneWidget);

    slot.offer = null;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('C3 · Night'), findsOneWidget);
    expect(coreScale(tester), closeTo(1, 0.01));

    await tester.pump(ShutterBar.savedHold);
    await tester.pumpAndSettle();
    expect(find.byKey(ShutterBar.buttonKey), findsNothing);
  });

  testWidgets('저장이 거절되어 제안이 남으면 저장한 값을 보이지 않는다', (tester) async {
    final slot = ShutterSlot()
      ..offer = const SaveOffer(label: 'C3에 저장', busy: true, saved: 'C3 · N');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(bottomNavigationBar: ShutterBar(slot: slot)),
      ),
    );
    await tester.pump();
    slot.offer = SaveOffer(label: 'C3에 저장', onSave: () {}, saved: 'C3 · N');
    await tester.pumpAndSettle();

    expect(find.text('C3에 저장'), findsOneWidget);
    expect(find.text('C3 · N'), findsNothing);
  });

  test('톤 곡선: 하이라이트는 밝은 쪽을 올리고 섀도우는 어두운 쪽을 내린다', () {
    expect(ToneCurve.at(0.8, 0, 0), closeTo(0.8, 1e-9));
    expect(ToneCurve.at(0.8, 2, 0), greaterThan(0.8));
    expect(ToneCurve.at(0.8, -2, 0), lessThan(0.8));
    expect(ToneCurve.at(0.2, 0, 2), lessThan(0.2));
    expect(ToneCurve.at(0.2, 2, 0), closeTo(0.2, 1e-9));
    expect(ToneCurve.at(0, 4, 4), 0);
    expect(ToneCurve.at(1, 4, 4), 1);
  });

  testWidgets('비교선을 끌면 선이 따라 움직인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            child: BeforeAfter(
              before: SizedBox(
                height: 200,
                child: ColoredBox(color: Colors.red),
              ),
              after: SizedBox(
                height: 200,
                child: ColoredBox(color: Colors.blue),
              ),
            ),
          ),
        ),
      ),
    );
    double lineCenter() =>
        tester.getCenter(find.byKey(BeforeAfter.lineKey)).dx -
        tester.getTopLeft(find.byType(BeforeAfter)).dx;
    expect(lineCenter(), closeTo(200, 1));
    await tester.tapAt(
      tester.getTopLeft(find.byType(BeforeAfter)) + const Offset(100, 50),
    );
    await tester.pump();
    expect(lineCenter(), closeTo(100, 1));
  });
}
