import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/photo/media_folder_reader.dart'
    show photoChannel;

/// 고른 파일의 이름(확장자 제외)과 바이트. 고르지 않으면 null.
typedef PickedFile = ({String name, Uint8List bytes});

/// 파일 전체를 메모리에 올릴 때 허용하는 최대 크기 (128 MiB).
const maxPickedFileBytes = 128 * 1024 * 1024;

const _jpeg = XTypeGroup(
  label: 'JPEG',
  extensions: ['jpg', 'jpeg'],
  mimeTypes: ['image/jpeg'],
  uniformTypeIdentifiers: ['public.jpeg'],
);

const _images = XTypeGroup(
  label: '이미지',
  extensions: ['jpg', 'jpeg', 'png', 'heic', 'webp'],
  mimeTypes: ['image/*'],
  uniformTypeIdentifiers: ['public.image'],
);

/// Android: one photo from the gallery app rather than the file manager
/// (`PhotoChannel.kt` `pickImage`), read up to [length] bytes. Null when
/// the gallery is closed without a pick.
Future<PickedFile?> pickFromGallery(
  int length, {
  MethodChannel channel = photoChannel,
}) async {
  final Map<Object?, Object?>? result;
  try {
    result = await channel.invokeMethod<Map<Object?, Object?>>('pickImage', {
      'length': length,
    });
  } on PlatformException catch (e) {
    throw ImportException('사진을 열지 못했습니다: ${e.message ?? e.code}');
  }
  if (result case {'name': final String name, 'bytes': final Uint8List bytes}) {
    return (name: p.basenameWithoutExtension(name), bytes: bytes);
  }
  return null;
}

/// JPEG 하나를 골라 앞부분만 읽는다.
Future<PickedFile?> pickJpegHead() async {
  if (Platform.isAndroid) return pickFromGallery(jpegHeadBytes);
  final file = await openFile(acceptedTypeGroups: [_jpeg]);
  if (file == null) return null;
  final chunks = await file.openRead(0, jpegHeadBytes).toList();
  return (
    name: p.basenameWithoutExtension(file.name),
    bytes: Uint8List.fromList([for (final chunk in chunks) ...chunk]),
  );
}

/// 이미지 하나를 골라 전부 읽는다.
Future<PickedFile?> pickImage() async {
  if (Platform.isAndroid) {
    // One byte over the limit tells a too-large photo from one that fits.
    final picked = await pickFromGallery(maxPickedFileBytes + 1);
    if (picked != null && picked.bytes.length > maxPickedFileBytes) {
      throw const ImportException('파일이 너무 큽니다 (최대 128MB)');
    }
    return picked;
  }
  final file = await openFile(acceptedTypeGroups: [_images]);
  if (file == null) return null;
  return _readWholeFile(file);
}

/// Reads a file dropped on the screen, like [pickImage]. Not one of the
/// image types [pickImage] offers → [ImportException].
Future<PickedFile> readDroppedImage(DropItem item) async {
  final ext = p.extension(item.name).toLowerCase().replaceFirst('.', '');
  if (!(_images.extensions ?? const []).contains(ext)) {
    throw const ImportException('이미지 파일이 아닙니다 (JPG·PNG·HEIC·WEBP)');
  }
  // macOS sandbox: a file dropped from outside needs its bookmark opened.
  final bookmark = item.extraAppleBookmark;
  final scoped =
      bookmark != null &&
      bookmark.isNotEmpty &&
      await DesktopDrop.instance.startAccessingSecurityScopedResource(
        bookmark: bookmark,
      );
  try {
    return await _readWholeFile(item);
  } on FileSystemException catch (e) {
    throw ImportException('파일을 읽지 못했습니다: ${e.osError?.message ?? e.message}');
  } finally {
    if (scoped) {
      await DesktopDrop.instance.stopAccessingSecurityScopedResource(
        bookmark: bookmark,
      );
    }
  }
}

/// The image on the clipboard, or null when there is none.
Future<PickedFile?> pasteImage() async {
  final Uint8List? bytes;
  try {
    bytes = await Pasteboard.image;
  } on MissingPluginException {
    throw const ImportException('현재 기기에서는 이미지 붙여 넣기를 지원하지 않습니다');
  } on PlatformException catch (e) {
    throw ImportException('클립보드를 읽지 못했습니다: ${e.message ?? e.code}');
  }
  if (bytes == null || bytes.isEmpty) return null;
  if (bytes.length > maxPickedFileBytes) {
    throw const ImportException('파일이 너무 큽니다 (최대 128MB)');
  }
  return (name: '붙여 넣은 이미지', bytes: bytes);
}

const _raf = XTypeGroup(
  label: 'RAF',
  extensions: ['raf'],
  mimeTypes: ['image/x-fuji-raf', 'application/octet-stream'],
  uniformTypeIdentifiers: ['com.fuji.raw-image'],
);

/// 후지 RAW(RAF) 하나를 골라 전부 읽는다.
Future<PickedFile?> pickRaf() async {
  final file = await openFile(acceptedTypeGroups: [_raf]);
  if (file == null) return null;
  return _readWholeFile(file);
}

Future<PickedFile> _readWholeFile(XFile file) async {
  final length = await file.length();
  if (length > maxPickedFileBytes) {
    throw const ImportException('파일이 너무 큽니다 (최대 128MB)');
  }
  return (
    name: p.basenameWithoutExtension(file.name),
    bytes: await file.readAsBytes(),
  );
}
