import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ui/import_parts.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/import/file_pick.dart';
import 'package:recipe_slot_manager/ptp/ptp_transport.dart';
import 'package:recipe_slot_manager/ui/import_menu.dart';
import 'package:recipe_slot_manager/ui/import_page.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/recipe_list_page.dart';

import '../support/exif_builder.dart';
import '../support/test_app.dart';

/// Pasting an image is a desktop thing; phones pick from the gallery.
final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

void main() {
  late TestApp app;
  PickedFile? picked;
  PickedFile? pasted;
  var pastes = 0;
  late Future<List<String>> Function() recognized;

  setUp(() {
    app = TestApp();
    picked = null;
    pasted = null;
    pastes = 0;
    recognized = () async => const [];
  });
  tearDown(() => app.dispose());

  ImportTools tools() => ImportTools(
    pickJpeg: () async => picked,
    pickImage: () async => picked,
    pasteImage: () async {
      pastes++;
      return pasted;
    },
    recognizeText: (_) => recognized(),
  );

  Future<void> open(WidgetTester tester, {Size? size}) async {
    await app.pumpPage(
      tester,
      Scaffold(
        body: RecipeListPage(
          library: app.library,
          session: app.session,
          photos: app.photos(),
          onShowPhotos: (_) {},
          importTools: tools(),
        ),
      ),
      size: size ?? TestApp.largeWindow,
    );
    await tester.tap(find.byTooltip('가져오기'));
    await tester.pumpAndSettle();
  }

  Future<void> source(WidgetTester tester, String title) async {
    await TestApp.tapAndWait(tester, find.text(title));
    await tester.pumpAndSettle();
  }

  Future<void> importIt(WidgetTester tester) async {
    await TestApp.tapAndWait(tester, find.text('레시피로 가져오기'));
    await tester.pumpAndSettle();
  }

  /// The shutter offers the import and can be pressed.
  bool canImport(WidgetTester tester) =>
      find.text('레시피로 가져오기').evaluate().isNotEmpty &&
      tester.widget<InkWell>(find.byKey(ShutterBar.buttonKey)).onTap != null;

  testWidgets('가져오기 버튼은 누를 수 있는 크기이고, 가져오기 화면을 연다', (tester) async {
    await app.pumpPage(
      tester,
      Scaffold(
        body: RecipeListPage(
          library: app.library,
          session: app.session,
          photos: app.photos(),
          onShowPhotos: (_) {},
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(ImportMenu)).height,
      AppBreakpoints.iconSide,
      reason: '넓은 창의 아이콘 단추는 40(휴대폰 44)',
    );
    await tester.tap(find.byTooltip('가져오기'));
    await tester.pumpAndSettle();

    expect(find.byType(ImportPage), findsOneWidget);
    expect(find.text('레시피 가져오기'), findsOneWidget);
    for (final title in ['카메라', '사진 정보', '이미지 텍스트']) {
      expect(find.text(title), findsOneWidget);
    }
  });

  group('카메라', () {
    testWidgets('연결되지 않았으면 연결부터 하라고 알린다', (tester) async {
      await open(tester);
      await source(tester, '카메라');

      expect(find.text('카메라를 먼저 연결하세요'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('카메라를 먼저 연결하세요')),
        isSemantics(isLiveRegion: true),
      );
      expect(canImport(tester), isFalse);
    });

    testWidgets('알림 옆 연결 단추로 연결하면 슬롯을 읽는다', (tester) async {
      await open(tester);
      await source(tester, '카메라');

      await TestApp.tapAndWait(tester, find.byTooltip('연결'));
      await tester.pumpAndSettle();

      expect(app.session.connected, isTrue);
      expect(find.text('카메라를 먼저 연결하세요'), findsNothing);
      expect(find.text('Recipe 1'), findsOneWidget);
    });

    testWidgets('다른 카메라 작업 중이면 끝난 뒤 하라고 알리고 명령을 보내지 않는다', (tester) async {
      await tester.runAsync(app.session.connect);
      final running = Completer<void>();
      unawaited(app.session.run('쓰기', () => running.future));
      app.transport.sent.clear();
      await open(tester);
      await source(tester, '카메라');

      expect(find.text('카메라 작업이 끝난 뒤 다시 시도하세요'), findsOneWidget);
      expect(app.transport.sent, isEmpty);
      running.complete();
      await TestApp.settle(tester);
    });

    testWidgets('슬롯을 읽지 못하면 이유를 알린다', (tester) async {
      await tester.runAsync(app.session.connect);
      app.transport.failure = const PtpTransportException('USB 응답 시간 초과');
      await open(tester);
      await source(tester, '카메라');

      expect(find.text('USB 응답 시간 초과'), findsOneWidget);
    });

    testWidgets('슬롯을 고르면 그 이름과 값으로 가져온다', (tester) async {
      await tester.runAsync(app.session.connect);
      await open(tester);
      await source(tester, '카메라');

      expect(canImport(tester), isFalse, reason: '슬롯을 고르기 전');
      await tester.tap(find.text('Recipe 3'));
      await tester.pumpAndSettle();
      await TestApp.tapAndWait(tester, find.text('레시피로 가져오기'));

      expect(find.byType(SavePopup), findsOneWidget);
      await tester.pumpAndSettle();
      expect(app.library.recipes.single.name, 'Recipe 3');
      expect(find.byType(ImportPage), findsNothing);
    });
  });

  group('사진 정보', () {
    testWidgets('JPEG 을 고르면 EXIF 값을 보이고 가져온다', (tester) async {
      picked = (
        name: 'DSCF0001',
        bytes: jpegWithExif(
          makerNote: fujiMakerNote({
            0x1401: (tiffShort, [0x600]),
            0x1041: (tiffSLong, [-16]),
            0x1047: (tiffSLong, [64]),
          }),
        ),
      );
      await open(tester);
      await source(tester, '사진 정보');
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      expect(find.text('DSCF0001'), findsWidgets);
      expect(find.text('설정값 3개 불러옴'), findsOneWidget);
      await importIt(tester);
      final saved = app.library.recipes.single;
      expect(saved.name, 'DSCF0001');
      expect(saved.values, {
        'filmSimulation': 0x0B,
        'highlight': 1,
        'grain': 3,
      });
    });

    testWidgets('같은 값의 레시피가 이미 있으면 새로 만들지 않고 그 레시피라고 알린다', (tester) async {
      await tester.runAsync(
        () => app.library.saveRecipe(
          Recipe(
            id: 'mine',
            name: '내 클래식 크롬',
            values: const {'filmSimulation': 0x0B, 'highlight': 1, 'grain': 3},
            updatedAt: DateTime.utc(2026),
          ),
        ),
      );
      picked = (
        name: 'DSCF0001',
        bytes: jpegWithExif(
          makerNote: fujiMakerNote({
            0x1401: (tiffShort, [0x600]),
            0x1041: (tiffSLong, [-16]),
            0x1047: (tiffSLong, [64]),
          }),
        ),
      );
      await open(tester);
      await source(tester, '사진 정보');
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();
      await TestApp.tapAndWait(tester, find.text('레시피로 가져오기'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(app.library.recipes.single.id, 'mine');
      expect(app.library.versionsOf('mine'), hasLength(1));
      expect(find.text('이미 있는 레시피'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('사진 파일 이름이 기존 레시피 이름과 같아도 그 레시피를 고치지 않고 새로 만든다', (
      tester,
    ) async {
      await tester.runAsync(
        () => app.library.saveRecipe(
          Recipe(
            id: 'old',
            name: 'DSCF0001',
            values: const {'filmSimulation': 0x01},
            updatedAt: DateTime.utc(2026),
          ),
        ),
      );
      picked = (
        name: 'DSCF0001',
        bytes: jpegWithExif(
          makerNote: fujiMakerNote({
            0x1401: (tiffShort, [0x600]),
            0x1041: (tiffSLong, [-16]),
            0x1047: (tiffSLong, [64]),
          }),
        ),
      );
      await open(tester);
      await source(tester, '사진 정보');
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();
      await importIt(tester);

      expect(app.library.recipeById('old')!.values, {'filmSimulation': 0x01});
      expect(app.library.versionsOf('old'), hasLength(1));
      expect(app.library.recipes, hasLength(2));
    });

    testWidgets('JPEG 이 아니면 이유를 알리고 가져오지 않는다', (tester) async {
      picked = (
        name: 'shot',
        bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
      );
      await open(tester);
      await source(tester, '사진 정보');
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      expect(find.text('JPEG 파일이 아닙니다'), findsOneWidget);
      expect(canImport(tester), isFalse);
    });

    testWidgets('파일을 고르지 않으면 아무 일도 없다', (tester) async {
      await open(tester);
      await source(tester, '사진 정보');
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      expect(find.byKey(FilePickArea.areaKey), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(canImport(tester), isFalse);
    });
  });

  group('이미지 글자', () {
    testWidgets('이미지를 고르면 읽는 중을 보인 뒤 읽은 줄과 값을 보이고 가져온다', (tester) async {
      picked = (name: 'insta', bytes: Uint8List(4));
      final reading = Completer<List<String>>();
      recognized = () => reading.future;
      await open(tester);

      expect(
        find.byKey(FilePickArea.areaKey),
        findsOneWidget,
        reason: '처음 고른 곳',
      );
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      expect(find.bySemanticsLabel('이미지 읽는 중'), findsOneWidget);
      expect(canImport(tester), isFalse);

      reading.complete(['Film Simulation: Eterna', 'Shadow: -1', '고양이']);
      await TestApp.settle(tester);
      await tester.pumpAndSettle();

      expect(find.text('Shadow: -1'), findsOneWidget);
      expect(find.text('3줄 중 2줄에서 설정값 2개 인식됨'), findsOneWidget);
      // R4-B: the image stays large above the read lines.
      expect(find.bySemanticsLabel('고른 이미지'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(ImagePreview)).dy,
        lessThan(tester.getTopLeft(find.text('Shadow: -1')).dy),
      );
      expect(
        tester.getSize(find.byType(ImagePreview)).height,
        ImagePreview.height,
      );
      await importIt(tester);
      expect(app.library.recipes.single.values, {
        'filmSimulation': 0x10,
        'shadow': -1,
      });
    });

    testWidgets('읽은 값은 윗줄 것부터 차례로 칸에 들어가고, 끝나면 모두 보인다', (tester) async {
      picked = (name: 'insta', bytes: Uint8List(4));
      recognized = () async => ['Shadow: -1', 'Highlight: +2', 'Color: +4'];
      await open(tester);
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));

      // Each value takes one press beat; halfway only the first are in.
      await tester.pump(AppMotion.press + const Duration(milliseconds: 20));
      expect(find.text('-1'), findsOneWidget);
      expect(find.text('+4'), findsNothing, reason: '마지막 줄은 아직');

      await tester.pumpAndSettle();
      expect(find.text('+2'), findsOneWidget);
      expect(find.text('+4'), findsOneWidget);
    });

    testWidgets('값 줄을 누르면 그 값을 읽은 원본 줄이 함께 골라진다', (tester) async {
      picked = (name: 'insta', bytes: Uint8List(4));
      recognized = () async => ['Film Simulation: Eterna', 'Shadow: -1'];
      await open(tester);
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      bool selected(String text) =>
          tester.getSemantics(find.text(text)).flagsCollection.isSelected ==
          Tristate.isTrue;
      await tester.tap(find.text('SHADOW'));
      await tester.pumpAndSettle();

      expect(selected('Shadow: -1'), isTrue);
      expect(selected('Film Simulation: Eterna'), isFalse);

      await tester.tap(find.text('Film Simulation: Eterna'));
      await tester.pumpAndSettle();
      expect(selected('Shadow: -1'), isFalse);
      expect(selected('Film Simulation: Eterna'), isTrue);
    });

    testWidgets('가져오기를 빠르게 두 번 눌러도 한 번만 저장한다', (tester) async {
      picked = (name: 'insta', bytes: Uint8List(4));
      recognized = () async => ['Shadow: -1'];
      await open(tester);
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      final button = find.text('레시피로 가져오기');
      await tester.tap(button);
      await tester.tap(button);
      await TestApp.settle(tester);
      await tester.pumpAndSettle();

      expect(app.library.recipes, hasLength(1));
    });

    testWidgets('레시피 항목을 찾지 못하면 알리고 가져오지 않는다', (tester) async {
      picked = (name: 'cat', bytes: Uint8List(4));
      recognized = () async => ['고양이 사진'];
      await open(tester);
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      expect(find.text('이미지에서 레시피 설정값을 찾지 못했습니다'), findsOneWidget);
      expect(canImport(tester), isFalse);
    });

    testWidgets('"다른 이미지" 는 처음 고르기로 돌아간다', (tester) async {
      picked = (name: 'insta', bytes: Uint8List(4));
      recognized = () async => ['Shadow: -1'];
      await open(tester);
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('다른 이미지'));
      await tester.pumpAndSettle();

      expect(find.byKey(FilePickArea.areaKey), findsOneWidget);
      expect(canImport(tester), isFalse);
    });
  });

  group('이미지 받기', () {
    const lines = ['Film Simulation: Eterna', 'Shadow: -1'];

    /// Drops [name]; with [exists] it is a real file in a temp folder.
    Future<void> drop(
      WidgetTester tester,
      String name, {
      bool exists = true,
    }) async {
      final path = exists
          ? await tester.runAsync(() async {
              final dir = await Directory.systemTemp.createTemp('drop');
              addTearDown(() => dir.delete(recursive: true));
              final file = File('${dir.path}/$name');
              await file.writeAsBytes([1, 2, 3, 4]);
              return file.path;
            })
          : '/없는 폴더/$name';
      final target = tester.widget<DropTarget>(find.byType(DropTarget));
      target.onDragDone!(
        DropDoneDetails(
          files: [DropItemFile(path!, name: name)],
          localPosition: Offset.zero,
          globalPosition: Offset.zero,
        ),
      );
      await TestApp.settle(tester);
      await tester.pumpAndSettle();
    }

    testWidgets('휴대폰에서는 붙여 넣기가 없고, 칸을 누르면 갤러리에서 고른다', (tester) async {
      await open(tester);
      expect(find.textContaining('붙여 넣기'), findsNothing);
      expect(find.text('갤러리에서 고르기'), findsOneWidget);
    });

    testWidgets('"붙여 넣기" 는 클립보드의 이미지를 읽는다', variant: desktop, (tester) async {
      pasted = (name: '붙여 넣은 이미지', bytes: Uint8List(4));
      recognized = () async => lines;
      await open(tester);

      await TestApp.tapAndWait(tester, find.textContaining('붙여 넣기'));
      await tester.pumpAndSettle();

      expect(find.text('Shadow: -1'), findsOneWidget);
      expect(canImport(tester), isTrue);
    });

    testWidgets('클립보드에 이미지가 없으면 알린다', variant: desktop, (tester) async {
      await open(tester);

      await TestApp.tapAndWait(tester, find.textContaining('붙여 넣기'));
      await tester.pumpAndSettle();

      expect(find.text('클립보드에 이미지가 없습니다'), findsOneWidget);
      expect(find.byKey(FilePickArea.areaKey), findsOneWidget);
    });

    testWidgets('Ctrl+V 로 붙여 넣고, 이름 칸에서는 글자 붙여 넣기를 막지 않는다', (tester) async {
      pasted = (name: '붙여 넣은 이미지', bytes: Uint8List(4));
      recognized = () async => lines;
      await open(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await TestApp.settle(tester);
      await tester.pumpAndSettle();
      expect(pastes, 1);
      expect(find.text('Shadow: -1'), findsOneWidget);

      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await TestApp.settle(tester);
      expect(pastes, 1, reason: '이름 칸에 있을 때는 이미지를 읽지 않는다');
    });

    testWidgets('이미지 파일을 놓으면 이미지 글자로 바꿔 읽는다', (tester) async {
      recognized = () async => lines;
      await tester.runAsync(app.session.connect);
      await open(tester);
      await source(tester, '카메라');

      await drop(tester, 'card.png');

      expect(find.text('Shadow: -1'), findsOneWidget);
      expect(find.text('card'), findsOneWidget, reason: '확장자 뺀 파일 이름');
    });

    testWidgets('레시피 화면에 이미지를 놓으면 가져오기가 그 이미지를 읽으며 열린다', (tester) async {
      recognized = () async => lines;
      await app.pumpPage(
        tester,
        Scaffold(
          body: RecipeListPage(
            library: app.library,
            session: app.session,
            photos: app.photos(),
            onShowPhotos: (_) {},
            importTools: tools(),
          ),
        ),
      );

      await drop(tester, 'card.png');

      expect(find.byType(ImportPage), findsOneWidget);
      expect(find.text('Shadow: -1'), findsOneWidget);
    });

    testWidgets('놓은 파일을 읽지 못하면 알린다', (tester) async {
      await open(tester);

      await drop(tester, 'gone.png', exists: false);

      expect(find.textContaining('파일을 읽지 못했습니다'), findsOneWidget);
      expect(find.byKey(FilePickArea.areaKey), findsOneWidget);
    });

    testWidgets('이미지가 아닌 파일을 놓으면 알린다', (tester) async {
      await open(tester);

      await drop(tester, 'notes.txt');

      expect(find.textContaining('이미지 파일이 아닙니다'), findsOneWidget);
      expect(canImport(tester), isFalse);
    });
  });

  for (final size in [const Size(360, 780), const Size(915, 412)]) {
    testWidgets('휴대폰 크기 $size 에서 넘치지 않는다', (tester) async {
      picked = (name: 'insta', bytes: Uint8List(4));
      recognized = () async => ['Film Simulation: Eterna', 'Shadow: -1'];
      await open(tester, size: size);
      await TestApp.tapAndWait(tester, find.byKey(FilePickArea.areaKey));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
