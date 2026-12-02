import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

import '../support/exif_builder.dart';
import '../support/test_app.dart';
import '../support/tiny_jpeg.dart';

void main() {
  late TestApp app;
  final thumbnail = Uint8List.fromList([0xFF, 0xD8, 1, 0xFF, 0xD9]);

  IndexedPhoto photo({int modifiedMs = 1}) => IndexedPhoto(
    sourceId: 's1',
    file: (id: 'a.jpg', name: 'a.jpg', size: 100, modifiedMs: modifiedMs),
  );

  setUp(() async {
    app = TestApp();
    await app.photoStore.saveSource(
      const PhotoSource(
        id: 's1',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        location: '/photos',
      ),
    );
    app.photoReader.put('a.jpg', bytes: jpegWithExif(thumbnail: thumbnail));
  });
  tearDown(() => app.dispose());

  test('같은 사진은 한 번만 읽고, 수정 시각이 바뀌면 다시 읽는다', () async {
    final thumbnails = PhotoThumbnails(app.photoIndexer);

    expect(await thumbnails.of(photo()), thumbnail);
    await thumbnails.of(photo());
    await thumbnails.of(photo(modifiedMs: 2));

    expect(app.photoReader.reads, ['a.jpg', 'a.jpg']);
  });

  test('읽지 못한 사진은 기억하지 않고 다음에 다시 읽는다', () async {
    final thumbnails = PhotoThumbnails(app.photoIndexer);
    app.photoReader.readError = const PhotoSourceException('폴더를 찾을 수 없습니다');

    expect(await thumbnails.of(photo()), isNull);
    app.photoReader.readError = null;

    expect(await thumbnails.of(photo()), thumbnail);
  });

  test('썸네일이 없는 사진은 없음으로 기억한다', () async {
    app.photoReader.put('a.jpg', bytes: jpegWithExif());
    final thumbnails = PhotoThumbnails(app.photoIndexer);

    expect(await thumbnails.of(photo()), isNull);
    expect(await thumbnails.of(photo()), isNull);
    expect(app.photoReader.reads, ['a.jpg']);
  });

  testWidgets('누를 수 없는 썸네일은 단추로 읽히지 않는다', (tester) async {
    final thumbnails = PhotoThumbnails(app.photoIndexer);
    Future<void> pump(VoidCallback? onTap) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.square(
            dimension: 100,
            child: PhotoThumbnail(
              photo: photo(),
              thumbnails: thumbnails,
              onTap: onTap,
            ),
          ),
        ),
      ),
    );

    await pump(null);
    expect(
      tester.getSemantics(find.byType(PhotoThumbnail)),
      isSemantics(label: 'a.jpg', isButton: false),
    );
    await pump(() {});
    expect(
      tester.getSemantics(find.byType(PhotoThumbnail)),
      isSemantics(label: 'a.jpg', isButton: true),
    );
  });

  for (final (orientation, turns, mirrored) in [
    (1, null, false),
    (3, 2, false),
    (6, 1, false),
    (8, 3, false),
    (2, null, true),
  ]) {
    testWidgets('방향 $orientation 인 사진의 썸네일은 바로 서게 돌린다', (tester) async {
      app.photoReader.put(
        'a.jpg',
        bytes: jpegWithExif(
          thumbnail: tinyJpeg,
          ifd0Tags: {
            0x0112: (tiffShort, [orientation]),
          },
        ),
      );
      final thumbnails = PhotoThumbnails(app.photoIndexer);
      await tester.runAsync(() => thumbnails.oriented(photo()));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox.square(
              dimension: 100,
              child: PhotoThumbnail(photo: photo(), thumbnails: thumbnails),
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
      final rotated = find.descendant(
        of: find.byType(Image),
        matching: find.byType(RotatedBox),
      );
      if (turns == null) {
        expect(rotated, findsNothing);
      } else {
        expect(tester.widget<RotatedBox>(rotated).quarterTurns, turns);
      }
      expect(
        find.descendant(
          of: find.byType(Image),
          matching: find.byType(Transform),
        ),
        mirrored ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('큰 칸은 사진 전체를 읽어 썸네일 위에 그린다', (tester) async {
    app.photoReader.put('a.jpg', bytes: jpegWithExif(thumbnail: tinyJpeg));
    final thumbnails = PhotoThumbnails(app.photoIndexer);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox.square(
            dimension: 300,
            child: PhotoThumbnail(
              photo: photo(),
              thumbnails: thumbnails,
              sharp: true,
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }

    // The thumbnail and the whole photo, read once more in full.
    expect(find.byType(Image), findsNWidgets(2));
    expect(app.photoReader.reads, ['a.jpg', 'a.jpg']);
  });

  testWidgets('작은 칸의 다른 기기 사진은 글자 없이 아이콘만 보인다', (tester) async {
    const other = IndexedPhoto(
      sourceId: otherDeviceSourceId,
      file: (id: 'k', name: 'k.jpg', size: 0, modifiedMs: 0),
    );
    Future<void> pump(Size size) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.fromSize(
              size: size,
              child: PhotoThumbnail(
                photo: other,
                thumbnails: PhotoThumbnails(app.photoIndexer),
              ),
            ),
          ),
        ),
      ),
    );

    await pump(const Size(40, 28));
    await tester.pump();
    expect(find.text('다른 기기'), findsNothing);
    expect(find.byType(Icon), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pump(const Size(120, 120));
    await tester.pump();
    expect(find.text('다른 기기'), findsOneWidget);
  });
}
