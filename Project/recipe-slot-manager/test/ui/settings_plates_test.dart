import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/motion/feedback.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/settings_plates.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

void main() {
  late Map<String, double> values;
  late Map<String, String> picked;

  const camera = {
    'filmSimulation': 16.0, // ETERNA/CINEMA
    'dynamicRange': 400.0,
    'whiteBalance': 2.0, // Auto
    'wbShiftRed': 0.0,
    'wbShiftBlue': -2.0,
    'highlight': -1.0,
    'shadow': 0.0,
  };

  Future<void> pump(
    WidgetTester tester, {
    double width = 1000,
    double height = 1600,
  }) async {
    tester.view
      ..physicalSize = Size(width, height)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: SettingsPlates(
                values: values,
                camera: camera,
                picked: picked,
                rowKey: (id) => ValueKey('row-$id'),
                onPick: (section, id) =>
                    setState(() => picked = {...picked, section: id}),
                onChanged: (field, value) =>
                    setState(() => values = {...values, field.id: value}),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Beside TONE the mode list scrolls: bring a mode into view, then press it.
  Future<void> pick(WidgetTester tester, String mode) async {
    await tester.ensureVisible(find.text(mode));
    await tester.pumpAndSettle();
    await tester.tap(find.text(mode));
    await tester.pump();
  }

  setUp(() {
    values = {...camera};
    picked = const {};
  });

  testWidgets('필름은 Color/B&W 로 나눠 고르고, 지금 값의 계열이 먼저 펼쳐진다', (tester) async {
    await pump(tester);

    expect(find.text('Color'), findsOneWidget);
    expect(find.text('B&W'), findsOneWidget);
    expect(find.text('ETERNA/CINEMA'), findsWidgets);
    expect(find.text('ACROS'), findsNothing);

    await tester.tap(find.text('B&W'));
    await tester.pump();
    expect(find.text('ACROS'), findsOneWidget);
    expect(find.text('Velvia/VIVID'), findsNothing);
    expect(values['filmSimulation'], 16, reason: '계열만 바꿔서는 값이 바뀌지 않는다');

    await tester.tap(find.text('ACROS'));
    await tester.pump();
    expect(
      fieldById['filmSimulation']!.display(values['filmSimulation']!),
      'ACROS',
    );
  });

  testWidgets('WB 는 모드 목록에서 고르고, 형광등은 FL 1–3 으로 나눈다', (tester) async {
    await pump(tester);

    for (final mode in [
      'AUTO',
      'AMBIENCE PRIORITY',
      'DAYLIGHT',
      'SHADE',
      'FLUORESCENT LIGHT',
    ]) {
      expect(find.text(mode), findsOneWidget);
    }
    expect(find.text('CUSTOM 1'), findsNothing, reason: '확인 전 값은 고를 수 없다');
    await tester.tap(find.text('FL 2'));
    await tester.pump();
    expect(values['whiteBalance'], 2, reason: '형광등이 아니면 FL 은 눌리지 않는다');

    await pick(tester, 'FLUORESCENT LIGHT');
    expect(values['whiteBalance'], 0x8001);
    await tester.tap(find.text('FL 2'));
    await tester.pump();
    expect(values['whiteBalance'], 0x8002);
    await pick(tester, 'FLUORESCENT LIGHT');
    expect(values['whiteBalance'], 0x8002, reason: '형광등을 다시 눌러도 FL 2 그대로');

    await pick(tester, 'DAYLIGHT');
    expect(values['whiteBalance'], 0x0004);
  });

  testWidgets('색온도 모드면 K 눈금이 나온다', (tester) async {
    await pump(tester);
    // The mode in the list; the K scale carries the same official name and
    // only shows once the mode is picked.
    expect(find.text('COLOR TEMP.'), findsOneWidget);

    await pick(tester, 'COLOR TEMP.');

    expect(values['whiteBalance'], wbColorTemperature);
    values = {...values, 'colorTemperature': 5500};
    await pump(tester);
    expect(find.textContaining('5500'), findsWidgets);
  });

  testWidgets('WB 시프트는 격자와 화살표로 R·B 를 옮긴다', (tester) async {
    await pump(tester);
    expect(find.text('R 0  B −2'), findsOneWidget);

    await tester.tap(find.byTooltip('B 높이기'));
    await tester.pump();
    expect(values['wbShiftBlue'], -1);
    await tester.tap(find.byTooltip('R 높이기'));
    await tester.pump();
    expect(values['wbShiftRed'], 1);

    // Grid cells are 10 px apart around the centre; up is +B, right is +R.
    final grid = tester.getCenter(find.byKey(SettingsPlates.wbShiftKey));
    await tester.tapAt(grid + const Offset(-30, -40));
    await tester.pump();
    expect(values['wbShiftRed'], -3);
    expect(values['wbShiftBlue'], 4);
    expect(find.text('R −3  B +4'), findsOneWidget);
  });

  testWidgets('맥에서는 WB 시프트 화살표 없이 격자를 누르고 방향 키로 옮긴다', (tester) async {
    await pump(tester);
    expect(find.byTooltip('B 높이기'), findsNothing);
    expect(find.text('R 0'), findsOneWidget);
    expect(find.text('B −2'), findsOneWidget);

    await tester.tap(find.byKey(SettingsPlates.wbShiftKey));
    await tester.pump();
    expect(values['wbShiftRed'], 0);
    expect(values['wbShiftBlue'], 0);

    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowUp,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    expect(values['wbShiftRed'], 1);
    expect(values['wbShiftBlue'], 2);
    expect(find.text('R +1'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('넓으면 WB 판이 TONE 높이에 맞고 모드 목록이 스크롤된다', (tester) async {
    values = {...camera, 'whiteBalance': 0x8001};
    await pump(tester);
    await tester.pumpAndSettle();

    Rect plate(String title) => tester.getRect(
      find.ancestor(of: find.text(title), matching: find.byType(Reveal)).first,
    );
    expect(plate('WHITE BALANCE').height, plate('TONE').height);
    // The picked mode near the end of the list is scrolled into view.
    final list = tester.getRect(
      find
          .ancestor(
            of: find.text('FLUORESCENT LIGHT'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final picked = tester.getRect(find.text('FLUORESCENT LIGHT'));
    expect(picked.top, greaterThanOrEqualTo(list.top));
    expect(picked.bottom, lessThanOrEqualTo(list.bottom));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('TONE 은 고른 줄의 다이얼을 옆에 둔다', (tester) async {
    await pump(tester);

    expect(find.byType(DialKnob), findsOneWidget);
    // Wide: the dial is right of the rows, not opened under the picked row.
    expect(
      tester.getRect(find.byType(DialKnob)).left,
      greaterThanOrEqualTo(
        tester.getRect(find.byKey(const ValueKey('row-highlight'))).right,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('row-shadow')));
    await tester.pump();
    expect(picked['TONE'], 'shadow');
  });

  testWidgets('좁으면 고른 줄 바로 아래에 편집기가 열린다', (tester) async {
    picked = {'TONE': 'shadow'};
    await pump(tester, width: 400);
    await tester.pumpAndSettle();

    final dial = tester.getRect(find.byType(DialKnob));
    expect(
      dial.top,
      greaterThanOrEqualTo(
        tester.getRect(find.byKey(const ValueKey('row-shadow'))).bottom,
      ),
    );
    expect(
      dial.bottom,
      lessThanOrEqualTo(
        tester.getRect(find.byKey(const ValueKey('row-color'))).top,
      ),
      reason: '다음 줄(COLOR)보다 위',
    );
  });

  testWidgets('넓으면 WB 와 TONE 을 나란히, 좁으면 위아래로 둔다', (tester) async {
    double top(String title) =>
        tester.getTopLeft(find.byKey(SettingsPlates.plateKey(title))).dy;

    await pump(tester);
    expect(top('WHITE BALANCE'), top('TONE'));
    expect(top('FILM'), lessThan(top('TONE')));

    // E6-a: TONE keeps only its rows and dial; WHITE BALANCE takes the rest.
    const toneWidth = 260 + SlotSection.editorMinWidth + 2; // + panel border
    double width(String title) =>
        tester.getSize(find.byKey(SettingsPlates.plateKey(title))).width;
    expect(width('TONE'), toneWidth);
    expect(width('WHITE BALANCE'), greaterThan(width('TONE')));
    await pump(tester, width: 1600);
    expect(width('TONE'), toneWidth);

    await pump(tester, width: 500);
    expect(top('TONE'), lessThan(top('WHITE BALANCE')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('색온도 모드에서 K 값을 못 읽었으면 WB 판 배지가 센다', (tester) async {
    int unread() => tester
        .widgetList<UnreadBadge>(find.byType(UnreadBadge))
        .fold(0, (sum, b) => sum + b.count);

    values = {...camera, 'whiteBalance': wbColorTemperature.toDouble()};
    await pump(tester);
    final withoutKelvin = unread();

    values = {...values, 'colorTemperature': 5000};
    await pump(tester);
    expect(withoutKelvin - unread(), 1);
  });

  testWidgets('모르는 WB 코드는 모드를 고르기 전까지만 보인다', (tester) async {
    values = {...camera}..remove('whiteBalance');
    tester.view
      ..physicalSize = const Size(1000, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: SettingsPlates(
                values: values,
                camera: camera,
                picked: picked,
                unknown: values.containsKey('whiteBalance')
                    ? const {}
                    : const {'whiteBalance': 0x8020},
                rowKey: (id) => ValueKey('row-$id'),
                onPick: (_, _) {},
                onChanged: (field, value) =>
                    setState(() => values = {...values, field.id: value}),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('알 수 없는 값 (0x8020)'), findsOneWidget);
    await pick(tester, 'DAYLIGHT');
    expect(find.bySemanticsLabel('알 수 없는 값 (0x8020)'), findsNothing);
  });

  testWidgets('빈 값의 줄을 고르면 설정 단추 없이 바로 선택지가 보이고, 누르면 값이 정해진다', (tester) async {
    values = {};
    picked = {'FILM': 'grain'};
    await pump(tester, width: 400);
    await tester.pumpAndSettle();

    expect(find.text('설정'), findsNothing);
    await tester.tap(find.text('STRONG, LARGE'));
    await tester.pumpAndSettle();

    expect(values['grain'], isNotNull);
  });

  testWidgets('빈 값의 다이얼은 값 자리에 줄표를 보이고, 가운데를 누르면 비교 값으로 정해진다', (tester) async {
    values = {};
    picked = {'TONE': 'highlight'};
    await pump(tester, width: 400);
    await tester.pumpAndSettle();

    final dial = find.byType(DialKnob);
    expect(find.descendant(of: dial, matching: find.text('—')), findsOneWidget);
    await tester.ensureVisible(find.byKey(DialKnob.resetKey));
    await tester.tap(find.byKey(DialKnob.resetKey));
    await tester.pumpAndSettle();

    // The centre goes to the compared (camera) value, here −1.
    expect(values['highlight'], camera['highlight']);
  });

  testWidgets('좁은 화면의 다이얼은 값을 왼쪽에, 노브를 오른쪽에 둔다', (tester) async {
    picked = {'TONE': 'shadow'};
    await pump(tester, width: 400);
    await tester.pumpAndSettle();

    final knob = tester.getRect(find.byKey(DialKnob.knobKey));
    final value = tester.getRect(
      find.descendant(
        of: find.byType(DialKnob),
        matching: find.byType(TextButton),
      ),
    );
    expect(value.right, lessThanOrEqualTo(knob.left));
    expect(value.center.dy, inInclusiveRange(knob.top, knob.bottom));
  });

  testWidgets('아래 줄을 고르면 위에서 닫힌 편집기만큼 스크롤해 누른 줄이 제자리에 있다', (tester) async {
    picked = {'TONE': 'highlight'};
    await pump(tester, width: 400);
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('row-clarity'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(row).dy;

    await tester.tap(row);
    await tester.pump();

    expect(tester.getTopLeft(row).dy, moreOrLessEquals(before, epsilon: 1));
  });

  testWidgets('맥: 모드 목록 끝에서 휠을 더 굴리면 바깥 페이지가 내려간다', (tester) async {
    await pump(tester, height: 500);
    await tester.pumpAndSettle();
    final list = find
        .ancestor(of: find.text('AUTO'), matching: find.byType(Scrollable))
        .first;
    final inner = tester.state<ScrollableState>(list).position;
    final outer = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(outer.maxScrollExtent, greaterThan(0));
    final at = tester.getCenter(list);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);

    // Inside the list the wheel scrolls the list, not the page.
    await tester.sendEventToBinding(mouse.hover(at));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
    await tester.pumpAndSettle();
    expect(inner.pixels, greaterThan(0));
    expect(outer.pixels, 0);

    // At the list's end the wheel goes on to the page.
    inner.jumpTo(inner.maxScrollExtent);
    await tester.pump();
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
    await tester.pumpAndSettle();
    expect(outer.pixels, greaterThan(0));
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
