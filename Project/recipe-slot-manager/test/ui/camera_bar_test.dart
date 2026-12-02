import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ptp/ptp_transport.dart';
import 'package:recipe_slot_manager/ui/app_shell.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<void> pump(WidgetTester tester) =>
      app.pumpPage(tester, Scaffold(body: CameraBar(session: app.session)));

  String state(WidgetTester tester) => tester
      .getSemantics(find.byKey(CameraBar.dotKey))
      .getSemanticsData()
      .label;

  testWidgets('카메라가 없으면 "카메라 없음" 과 연결 단추', (tester) async {
    await pump(tester);

    expect(find.text('카메라 없음'), findsOneWidget);
    expect(find.byTooltip('연결'), findsOneWidget);
    expect(state(tester), '카메라 없음');
  });

  testWidgets('누를 수 있는 상태 점은 "작업 기록 보기" 단추로 읽힌다', (tester) async {
    await app.pumpPage(
      tester,
      Scaffold(
        body: CameraBar(session: app.session, onStateTap: () {}),
      ),
    );

    expect(
      tester.getSemantics(find.byKey(CameraBar.dotKey)),
      isSemantics(
        label: '카메라 없음',
        hint: '작업 기록 보기',
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('연결하는 동안 "연결 중" 이고 단추가 없다', (tester) async {
    final opening = Completer<void>();
    await pump(tester);
    unawaited(app.session.run('연결', () => opening.future));
    await tester.pump();

    expect(find.text('연결 중'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(state(tester), '연결 중');
    opening.complete();
    await TestApp.settle(tester);
  });

  testWidgets('연결되면 기종을 보이고 연결 단추가 없다', (tester) async {
    await tester.runAsync(app.session.connect);
    await pump(tester);

    expect(find.text('X-T5'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(state(tester), '연결됨');
  });

  testWidgets('연결을 잃으면 그 기종과 이유, 다시 연결 단추', (tester) async {
    await tester.runAsync(app.session.connect);
    await pump(tester);
    app.transport.failure = const PtpTransportException('USB 연결이 끊어졌습니다');
    await tester.runAsync(() => app.session.run('읽기', app.session.readSlots));
    await tester.pump();

    expect(find.text('X-T5'), findsOneWidget);
    expect(find.text('USB 연결이 끊어졌습니다'), findsOneWidget);
    expect(state(tester), '연결 끊김');

    app.transport.failure = null;
    await TestApp.tapAndWait(tester, find.byTooltip('다시 연결'));
    expect(find.text('USB 연결이 끊어졌습니다'), findsNothing);
    expect(state(tester), '연결됨');
  });

  testWidgets('연결에 바로 실패하면 연결 중 다이얼 뒤에 연결 실패와 다시 연결을 보인다', (tester) async {
    app.transport.connectFailure = const PtpTransportException('카메라 없음');
    await app.pumpShell(tester, size: const Size(412, 915));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(ConnectingVeil.dialKey), findsNothing);

    await tester.tap(find.byTooltip('연결'));
    await TestApp.settle(tester);
    expect(app.session.busy, isFalse, reason: '연결은 이미 실패로 끝났다');
    expect(find.byKey(ConnectingVeil.dialKey), findsOneWidget);
    expect(find.text('카메라 연결 중'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(ConnectingVeil.dialKey), findsNothing);
    final failed = find.byKey(ConnectingVeil.failedKey);
    expect(
      find.descendant(of: failed, matching: find.text('연결 실패')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: failed, matching: find.text('카메라 없음')),
      findsOneWidget,
    );

    // Buttons sit at the card's right edge at their own width.
    final card = tester.getRect(
      find
          .ancestor(of: find.text('연결 실패'), matching: find.byType(Container))
          .first,
    );
    final retry = tester.getRect(find.widgetWithText(FilledButton, '다시 연결'));
    final close = tester.getRect(find.widgetWithText(OutlinedButton, '닫기'));
    expect(
      retry.right,
      moreOrLessEquals(card.right - AppSpacing.lg, epsilon: 1),
    );
    expect(close.right, lessThan(retry.left));
    expect(retry.width, lessThan(card.width / 2 - AppSpacing.lg));

    // The camera is there now: trying again connects and the card goes.
    app.transport.connectFailure = null;
    await tester.tap(find.widgetWithText(FilledButton, '다시 연결'));
    await TestApp.settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(app.session.connected, isTrue);
    expect(failed, findsNothing);
  });

  testWidgets('연결 실패는 닫기로 닫는다', (tester) async {
    app.transport.connectFailure = const PtpTransportException('카메라 없음');
    await app.pumpShell(tester, size: const Size(412, 915));
    await tester.tap(find.byTooltip('연결'));
    await TestApp.settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('닫기'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(ConnectingVeil.failedKey), findsNothing);
    expect(app.session.connectFailure, isNull);
  });

  testWidgets('K1: 시작 다이얼을 이어 그리고, 로고가 카메라 막대의 마크 자리로 날아가 앉는다', (tester) async {
    // The start dial had turned in (900ms) but lit no dot yet.
    await app.pumpShell(
      tester,
      landFromBoot: true,
      bootAt: const Duration(milliseconds: 900),
    );
    Iterable<BrandMark> marks() =>
        tester.widgetList<BrandMark>(find.byType(BrandMark));

    // First frame: the start screen drawn again where it was.
    expect(find.byType(DialSpinLoader), findsOneWidget);
    // Centred on the window, as on the start screen (BootScreen).
    expect(
      tester.getCenter(find.byType(DialSpinLoader)),
      tester.view.physicalSize.center(Offset.zero) /
          tester.view.devicePixelRatio,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    final flying = marks().reduce((a, b) => a.size > b.size ? a : b);
    expect(flying.size, lessThan(144));
    expect(flying.size, greaterThan(28));
    // The dots still to come light up on the way, not all at once.
    expect(flying.dots![6].color.a, 0, reason: 'C7 은 아직');
    expect(flying.dots![0].color.a, greaterThan(0), reason: 'C1 은 켜짐');

    await tester.pumpAndSettle();
    expect(find.byType(DialSpinLoader), findsNothing);
    expect(marks().map((m) => m.size), [28], reason: '막대 마크만 남는다');
    expect(
      tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byType(BrandMark),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity,
      1,
    );
  });

  testWidgets('K1: 움직임 줄이기면 날아가지 않고 바로 막대 마크', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures.allOn;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await app.pumpShell(tester, landFromBoot: true);
    await tester.pump();
    expect(find.byType(BrandMark).evaluate().map((e) => e.size!.width), [28]);
  });
}
