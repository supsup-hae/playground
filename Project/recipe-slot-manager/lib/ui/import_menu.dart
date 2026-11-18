import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/file_pick.dart' as pick;
import 'package:recipe_slot_manager/import/text_recognizer.dart' as ocr;
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/ui/import_page.dart';

/// Outside services import uses (file pick, clipboard, text recognition).
/// Tests replace them with fakes.
class ImportTools {
  const ImportTools({
    this.pickJpeg = pick.pickJpegHead,
    this.pickImage = pick.pickImage,
    this.pasteImage = pick.pasteImage,
    this.recognizeText = ocr.recognizeText,
  });

  final Future<pick.PickedFile?> Function() pickJpeg;
  final Future<pick.PickedFile?> Function() pickImage;
  final Future<pick.PickedFile?> Function() pasteImage;
  final Future<List<String>> Function(Uint8List image) recognizeText;
}

/// The recipe list's import button, in its head. Opens [ImportPage].
class ImportMenu extends StatelessWidget {
  const ImportMenu({
    super.key,
    required this.library,
    required this.session,
    this.tools = const ImportTools(),
  });

  final LibraryStore library;
  final CameraSession session;
  final ImportTools tools;

  @override
  Widget build(BuildContext context) {
    // A screen-wide action: an icon at the right of the list's head.
    return IconButton(
      style: IconButton.styleFrom(minimumSize: AppBreakpoints.iconTap(context)),
      tooltip: '가져오기',
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ImportPage(library: library, session: session, tools: tools),
        ),
      ),
      icon: const MotionIcon(AppIcons.downloadSimple),
    );
  }
}
