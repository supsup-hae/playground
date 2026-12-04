import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/drive_reader.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';

/// Asks for Drive if needed, then lets the person walk My Drive and choose a
/// folder. Null when closed or Drive was not allowed.
Future<PhotoSource?> pickDriveFolder(
  BuildContext context,
  DriveClient drive,
) async {
  if (!await drive.allowed && !await drive.allow()) {
    throw const PhotoSourceException('Google 드라이브 접근이 허용되지 않았습니다');
  }
  if (!context.mounted) return null;
  return showAppSheet<PhotoSource>(
    context: context,
    isScrollControlled: true,
    builder: (context) => DriveFolderSheet(drive: drive),
  );
}

/// My Drive as folders: a path on top, the folders in the one shown, and a
/// button to choose it.
class DriveFolderSheet extends StatefulWidget {
  const DriveFolderSheet({super.key, required this.drive});

  final DriveClient drive;

  static const chooseKey = ValueKey('drive-choose');

  @override
  State<DriveFolderSheet> createState() => _DriveFolderSheetState();
}

class _DriveFolderSheetState extends State<DriveFolderSheet> {
  /// From My Drive down to the folder shown.
  final _path = <DriveFolder>[(id: 'root', name: '내 드라이브')];
  late Future<List<DriveFolder>> _folders = widget.drive.folders('root');

  void _open(int depth, [DriveFolder? into]) => setState(() {
    _path.removeRange(depth + 1, _path.length);
    if (into != null) _path.add(into);
    _folders = widget.drive.folders(_path.last.id);
  });

  void _choose() {
    final at = _path.last;
    Navigator.of(context).pop(
      PhotoSource(
        id: newRecipeId(),
        kind: PhotoSourceKind.drive,
        name: at.name,
        location: at.id,
        shownPath: DrivePath.join([for (final f in _path.skip(1)) f.name]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.7;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Text('Google 드라이브 폴더', style: AppType.screenTitle),
            ),
            SizedBox(
              height: AppControl.touchMin,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                children: [
                  for (final (i, f) in _path.indexed) ...[
                    if (i > 0)
                      const Icon(
                        AppIcons.caretRight,
                        size: 12,
                        color: AppColors.textMuted,
                      ),
                    TextButton(
                      onPressed: i == _path.length - 1 ? null : () => _open(i),
                      child: Text(f.name),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<DriveFolder>>(
                future: _folders,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    final error = snapshot.error;
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: ErrorLine(
                          error is PhotoSourceException
                              ? error.message
                              : '드라이브를 읽지 못했습니다',
                          onRetry: () => _open(_path.length - 1),
                        ),
                      ),
                    );
                  }
                  final folders = snapshot.data;
                  if (folders == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (folders.isEmpty) {
                    return const EmptyArea(
                      child: EmptyState(
                        '하위 폴더 없음',
                        icon: AppIcons.folderSimple,
                      ),
                    );
                  }
                  return ListView(
                    children: [
                      for (final f in folders)
                        ListTile(
                          leading: const Icon(AppIcons.folderSimple),
                          title: Text(f.name, overflow: TextOverflow.ellipsis),
                          trailing: const Icon(AppIcons.caretRight, size: 14),
                          onTap: () => _open(_path.length - 1, f),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: FilledButton(
                key: DriveFolderSheet.chooseKey,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppControl.touchMin),
                ),
                onPressed: _path.length > 1 ? _choose : null,
                child: Text(
                  _path.length > 1 ? '${_path.last.name} 고르기' : '폴더를 여세요',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
