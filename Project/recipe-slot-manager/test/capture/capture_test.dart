// Renders app screens to PNG for side-by-side comparison with Figma
// (docs/plans/figma-match.plan.md). Skipped unless both variables are set:
// CAPTURE_DIR=<dir> KR_FONT=<Hangul ttf> flutter test test/capture
@Tags(['capture'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/ui/apply_loadout_page.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/slots_page.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';

import '../support/test_app.dart';

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
    );
  }
  await loader.load();
}

Future<void> _shot(WidgetTester tester, String name) async {
  final dir = Platform.environment['CAPTURE_DIR']!;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .descendant(
          of: find.byType(MaterialApp),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// The whole window, overlays (menus, dialogs) included.
Future<void> _shotAll(WidgetTester tester, String name) async {
  final dir = Platform.environment['CAPTURE_DIR']!;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// Why the captures are skipped, or null when they can run.
final String? _skip =
    Platform.environment['CAPTURE_DIR'] == null ||
        Platform.environment['KR_FONT'] == null
    ? 'CAPTURE_DIR and KR_FONT are not set'
    : null;

void main() {
  late TestApp app;
  setUpAll(() async {
    if (_skip != null) return;
    final kr = Platform.environment['KR_FONT']!;
    await _font('Roboto', [kr]);
    await _font('BarlowCondensed', [
      'assets/fonts/BarlowCondensed-SemiBold.ttf',
      'assets/fonts/BarlowCondensed-Bold.ttf',
    ]);
    await _font('PhosphorRegular', ['assets/fonts/Phosphor.ttf']);
    await _font('PhosphorFill', ['assets/fonts/Phosphor-Fill.ttf']);
  });
  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<void> seed(WidgetTester tester) => tester.runAsync(() async {
    await app.session.connect();
    final camera = await app.session.readSlots();
    for (var i = 0; i < 3; i++) {
      await app.library.saveRecipe(
        Recipe(
          id: 'c$i',
          name: camera[i].name,
          values: decodeSlot(camera[i]),
          tags: const ['밤'],
          updatedAt: DateTime.utc(2026),
        ),
      );
    }
    await app.library.saveRecipe(
      Recipe(
        id: 'e',
        name: 'CAFE-ETERNA',
        values: const {'filmSimulation': 0x10, 'highlight': 1},
        tags: const ['카페'],
        updatedAt: DateTime.utc(2026),
      ),
    );
    for (final (id, name, slots) in [
      ('l1', '도쿄 밤 산책', ['c0', 'c1', 'c2', 'e', null, null, null]),
      ('l2', '카페 투어', ['e', 'c1', null, null, null, null, null]),
    ]) {
      await app.library.saveLoadout(
        Loadout(
          id: id,
          name: name,
          slots: slots,
          updatedAt: DateTime.utc(2026),
        ),
      );
    }
  });

  for (final size in [
    const Size(1920, 1080),
    const Size(1520, 1000),
    const Size(1100, 720),
    const Size(960, 640),
    const Size(1440, 900),
    const Size(1280, 800),
    const Size(960, 1280),
    const Size(412, 900),
  ]) {
    for (var index = 0; index < 4; index++) {
      testWidgets('shell $index ${size.width}', skip: _skip != null, (
        tester,
      ) async {
        await seed(tester);
        await app.pumpShell(tester, index: index, size: size);
        await TestApp.settle(tester);
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        await _shot(
          tester,
          'app-$index-${size.width.toInt()}x${size.height.toInt()}',
        );
        final next = switch (index) {
          0 => find.byTooltip('가져오기'),
          1 => find.byTooltip('수정'),
          2 => find.text('사용자 설정 불러오기'),
          _ => null,
        };
        if (next == null || next.evaluate().isEmpty) return;
        await tester.tap(next.first);
        await TestApp.settle(tester);
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        await _shot(
          tester,
          'app-$index-${size.width.toInt()}x${size.height.toInt()}-b',
        );
        final back = find.byType(BackTile);
        if (index != 1 || back.evaluate().isEmpty) return;
        await tester.tap(back.first);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('비교').first);
        await TestApp.settle(tester);
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        await _shot(
          tester,
          'app-1-${size.width.toInt()}x${size.height.toInt()}-c',
        );
        final c4 = find.byKey(ApplyLoadoutPage.slotKey(4));
        if (c4.evaluate().isEmpty) return;
        await tester.ensureVisible(c4);
        await tester.tap(c4);
        await tester.pumpAndSettle();
        await _shot(
          tester,
          'app-1-${size.width.toInt()}x${size.height.toInt()}-d',
        );
      });
    }
    testWidgets('camera detail ${size.width}', skip: _skip != null, (
      tester,
    ) async {
      final w = '${size.width.toInt()}x${size.height.toInt()}';
      await seed(tester);
      await app.pumpShell(tester, index: 2, size: size);
      await TestApp.settle(tester);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(SlotsPage.moreKey));
      await tester.pumpAndSettle();
      await _shotAll(tester, 'app-2-$w-more');
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      final c3 = find.byKey(SlotsPage.slotKey(3));
      await tester.ensureVisible(c3);
      await tester.pumpAndSettle();
      await tester.tap(c3);
      await TestApp.settle(tester);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await _shot(tester, 'app-2-$w-edit');
      await tester.tap(find.byKey(SlotsPage.recipeMenuKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CAFE-ETERNA').last);
      await tester.pumpAndSettle();
      await _shot(tester, 'app-2-$w-loaded');
    });
    testWidgets('recipe end ${size.width}', skip: _skip != null, (
      tester,
    ) async {
      await seed(tester);
      await app.pumpShell(tester, index: 0, size: size);
      await TestApp.settle(tester);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      final editor = find.descendant(
        of: find.byType(RecipeEditor),
        matching: find.byType(Scrollable),
      );
      if (editor.evaluate().isEmpty) return;
      await tester.drag(editor.first, const Offset(0, -4000));
      await tester.pumpAndSettle();
      await _shot(
        tester,
        'app-0-${size.width.toInt()}x${size.height.toInt()}-end',
      );
    });
    testWidgets('camera waiting ${size.width}', skip: _skip != null, (
      tester,
    ) async {
      // No camera: the waiting dial turns for ever, so pump a fixed time.
      await app.pumpShell(tester, index: 2, size: size);
      await tester.pump(const Duration(seconds: 2));
      await _shot(
        tester,
        'app-2-${size.width.toInt()}x${size.height.toInt()}-wait',
      );
    });
  }
}
