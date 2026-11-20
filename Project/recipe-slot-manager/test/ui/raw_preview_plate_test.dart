import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/fuji_camera.dart';
import 'package:recipe_slot_manager/camera/raw_developer.dart';
import 'package:recipe_slot_manager/ui/raw_preview_plate.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;
  late RawDeveloper developer;
  var values = <String, double>{'highlight': 1};

  setUp(() {
    app = TestApp();
    app.transport.rawBaseProfile = Uint8List(625)..[0] = 30;
    developer = RawDeveloper(
      FujiCamera(app.transport, slotSwitchDelay: Duration.zero),
      pollInterval: Duration.zero,
      pollTimeout: const Duration(seconds: 1),
    );
    values = {'highlight': 1};
  });
  tearDown(() => app.dispose());

  Future<void> pump(WidgetTester tester) => app.pumpPage(
    tester,
    Scaffold(
      body: SingleChildScrollView(
        child: RawPreviewPlate(
          session: app.session,
          developer: developer,
          values: () => values,
          pickRaf: () async => (name: 'DSCF0042', bytes: Uint8List(1024)),
        ),
      ),
    ),
  );

  testWidgets('RAF 를 보낸 뒤 지금 값으로 현상하면 결과가 보인다', (tester) async {
    await tester.runAsync(app.session.connect);
    await pump(tester);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '현재 설정으로 현상'))
          .onPressed,
      isNull,
      reason: 'RAF 가 없다',
    );

    await TestApp.tapAndWait(tester, find.byTooltip('RAF 고르기'));
    expect(find.text('DSCF0042'), findsOneWidget);
    await TestApp.tapAndWait(tester, find.text('현재 설정으로 현상'));
    await tester.pumpAndSettle();

    expect(find.byKey(RawPreviewPlate.resultKey), findsOneWidget);
    expect(app.transport.writtenProfiles, hasLength(1));
  });

  testWidgets('현상한 뒤 값이 바뀌면 다시 현상하라고 알린다', (tester) async {
    await tester.runAsync(app.session.connect);
    await pump(tester);
    await TestApp.tapAndWait(tester, find.byTooltip('RAF 고르기'));
    await TestApp.tapAndWait(tester, find.text('현재 설정으로 현상'));
    await tester.pumpAndSettle();
    expect(find.text('설정이 바뀌었습니다. 다시 현상해 확인하세요'), findsNothing);

    values = {'highlight': -1};
    await pump(tester);

    expect(find.text('설정이 바뀌었습니다. 다시 현상해 확인하세요'), findsOneWidget);
  });

  testWidgets('카메라가 없으면 RAF 고르기 대신 연결 단추가 있고, 누르면 연결한다', (tester) async {
    await pump(tester);

    expect(find.byTooltip('RAF 고르기'), findsNothing);
    expect(find.text('카메라를 연결하면 현상할 수 있습니다'), findsOneWidget);
    await TestApp.tapAndWait(tester, find.byTooltip('카메라 연결'));

    expect(app.session.connected, isTrue);
    expect(find.byTooltip('RAF 고르기'), findsOneWidget);
    expect(app.transport.raf, isNull);
  });
}
