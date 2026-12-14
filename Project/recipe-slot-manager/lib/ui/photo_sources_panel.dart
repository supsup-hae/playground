import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';

/// Opens [PhotoSourcesPanel] in a sheet; with [adding] the folder picker
/// opens at once (from an empty screen, where that is the only thing to do).
Future<void> showPhotoSources(
  BuildContext context,
  PhotosSetup setup, {
  bool adding = false,
}) => showAppSheet<void>(
  context: context,
  isScrollControlled: true,
  // A messenger of its own, so notices in the sheet are not hidden behind it.
  builder: (context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.8,
    child: ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: PhotoSourcesPanel(setup: setup, startAdding: adding),
      ),
    ),
  ),
);

/// Adds photo folders, reads new photos and sums up the index; the sheet
/// behind the photos tab's folder button.
class PhotoSourcesPanel extends StatefulWidget {
  const PhotoSourcesPanel({
    super.key,
    required this.setup,
    this.startAdding = false,
  });

  final PhotosSetup setup;

  /// Opens the folder picker as soon as the panel shows (from the empty
  /// photos screen, where adding a folder is the only thing to do).
  final bool startAdding;

  @override
  State<PhotoSourcesPanel> createState() => _PhotoSourcesPanelState();
}

class _PhotoSourcesPanelState extends State<PhotoSourcesPanel> {
  PhotoIndexStore get _store => widget.setup.store;

  @override
  void initState() {
    super.initState();
    if (widget.startAdding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _add();
      });
    }
  }

  void _tell(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  static const deviceChoiceKey = ValueKey('add-device-folder');
  static const driveChoiceKey = ValueKey('add-drive-folder');

  Future<void> _add() async {
    final addDrive = widget.setup.addDrive;
    var drive = false;
    if (addDrive != null) {
      final choice = await showAppSheet<bool>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                key: deviceChoiceKey,
                leading: const Icon(AppIcons.deviceMobile),
                title: const Text('이 기기 폴더'),
                onTap: () => Navigator.pop(context, false),
              ),
              ListTile(
                key: driveChoiceKey,
                leading: const Icon(AppIcons.cloud),
                title: const Text('Google 드라이브 폴더'),
                onTap: () => Navigator.pop(context, true),
              ),
            ],
          ),
        ),
      );
      if (choice == null || !mounted) return;
      drive = choice;
    }
    await _keep(
      () => drive ? addDrive!(context) : widget.setup.addSource(context),
    );
  }

  /// Adds the source [pick] gives, unless it is there already, and reads it.
  /// The source added, or null.
  Future<PhotoSource?> _keep(Future<PhotoSource?> Function() pick) async {
    final PhotoSource? source;
    try {
      source = await pick();
    } on PhotoSourceException catch (e) {
      _tell(e.message);
      return null;
    }
    if (source == null || !mounted) return null;
    final same = _store.sources.where((s) => s.kind == source!.kind);
    if (same.any((s) => s.location == source!.location)) {
      _tell('이미 추가한 폴더입니다');
      return null;
    }
    if (source.kind != PhotoSourceKind.drive &&
        same.any((s) => _overlaps(s.location, source!.location))) {
      _tell('이미 추가한 폴더와 겹칩니다');
      return null;
    }
    await _store.saveSource(source);
    unawaited(_indexAll());
    return source;
  }

  Future<void> _reconnect(AccountSource row) async {
    final reconnect = widget.setup.reconnect;
    final device = widget.setup.device;
    if (reconnect == null) return;
    final added = await _keep(() => reconnect(context, row));
    // A folder from before a reinstall comes back under a new record; the old
    // one goes so it is not offered again.
    if (added != null &&
        device != null &&
        !row.isDrive &&
        AccountSource.idOf(added, device) != row.id) {
      await _store.retireAccountRecord(row.id);
    }
  }

  Future<void> _remove(PhotoSource source) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${source.name} 폴더 제외'),
        content: const Text('목록과 색인에서만 제외하며 실제 사진 파일은 삭제하지 않습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('제외'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _store.removeSource(source.id);
  }

  Future<void> _indexAll() async {
    final failures = await widget.setup.indexer.indexAll();
    if (mounted && failures.isNotEmpty) _tell(failures.join('\n'));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_store, widget.setup.indexer]),
      builder: (context, _) {
        final sources = _store.sources;
        final device = widget.setup.device;
        final groups = device == null
            ? null
            : groupAccountSources(_store.accountSources, sources, device);
        final summary = _store.summary;
        final redacted = _store.sources.any(
          (s) => _store.photosOf(s.id).any((p) => p.locationRedacted),
        );
        final progress = widget.setup.indexer.progress;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            PlateCard(
              title: '사진 폴더',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (sources.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Text(
                        '사진 폴더를 추가하세요',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  for (final source in sources)
                    _sourceTile(source, progress == null),
                  if (groups != null && groups.reconnect.isNotEmpty) ...[
                    _groupHead('다시 연결'),
                    for (final row in groups.reconnect)
                      _accountTile(row, reconnect: progress == null),
                  ],
                  if (groups != null && groups.otherDevices.isNotEmpty) ...[
                    _groupHead('다른 기기'),
                    for (final row in groups.otherDevices) _accountTile(row),
                  ],
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: AppColors.divider)),
                    ),
                    child: Row(
                      spacing: AppSpacing.sm,
                      children: [
                        if (progress == null) ...[
                          AppIconButton(
                            look: IconButtonLook.outline,
                            label: '폴더 추가',
                            onPressed: _add,
                            icon: const MotionIcon(AppIcons.plus),
                          ),
                          const Spacer(),
                        ] else
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: AppSpacing.xs,
                              children: [
                                Text(
                                  '${progress.name}   ${progress.done} / '
                                  '${progress.total}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: AppType.dialFamily,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                LinearProgressIndicator(
                                  value: progress.total == 0
                                      ? null
                                      : progress.done / progress.total,
                                ),
                              ],
                            ),
                          ),
                        StateIcon(
                          icon: AppIcons.arrowsClockwise,
                          label: progress == null ? '새 사진 읽기' : '읽는 중',
                          busy: progress != null,
                          onPressed: sources.isNotEmpty && progress == null
                              ? _indexAll
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (redacted) ...[
              const SizedBox(height: AppSpacing.md),
              _locationNotice(),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text(
              '사진 ${summary.total}장 · 위치 정보 ${summary.withLocation}장 · '
              '읽기 실패 ${summary.failed}장',
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final MapEntry(key: code, value: count)
                    in summary.byFilmSimulation.entries)
                  Chip(
                    label: Text(
                      '${fieldById['filmSimulation']!.display(code.toDouble())} $count',
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _sourceTile(PhotoSource source, bool enabled) {
    final count = _store.photosOf(source.id).length;
    final kind = switch (source.kind) {
      PhotoSourceKind.folder when source.isDrive => 'Google 드라이브(Mac 폴더)',
      PhotoSourceKind.folder => '폴더',
      PhotoSourceKind.mediaFolder => '휴대폰 폴더',
      PhotoSourceKind.drive => 'Google 드라이브',
    };
    final indexedAt = source.indexedAt?.toLocal();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        source.isDrive
            ? AppIcons.cloud
            : source.kind == PhotoSourceKind.folder
            ? AppIcons.folderSimple
            : AppIcons.deviceMobile,
      ),
      title: Text(source.name, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        indexedAt == null
            ? '$kind · 아직 읽지 않음'
            : '$kind · $count장 · ${formatDateTime(indexedAt)} 읽음',
        overflow: TextOverflow.ellipsis,
      ),
      trailing: AppIconButton(
        label: '목록에서 제외',
        onPressed: enabled ? () => _remove(source) : null,
        icon: const MotionIcon(AppIcons.x),
      ),
    );
  }

  static const reconnectKey = ValueKey('source-reconnect');

  Widget _groupHead(String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
    child: Text(title, style: AppType.label),
  );

  /// A folder kept in the account: Drive folders and this device's folders
  /// from before can be connected again; other devices' are only shown.
  Widget _accountTile(AccountSource row, {bool? reconnect}) {
    final where = row.isDrive
        ? ['내 드라이브', ...DrivePath.split(row.drivePath!)].join(' › ')
        : '${row.deviceName} · ${row.path ?? ''}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        row.isDrive
            ? AppIcons.cloud
            : row.platform == 'android'
            ? AppIcons.deviceMobile
            : AppIcons.folderSimple,
        color: AppColors.textMuted,
      ),
      title: Text(row.name, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        reconnect == null ? '$where · ${row.count}장' : where,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: reconnect == null || widget.setup.reconnect == null
          ? null
          : TextButton(
              key: reconnectKey,
              onPressed: reconnect ? () => _reconnect(row) : null,
              child: const Text('다시 연결'),
            ),
    );
  }

  Widget _locationNotice() {
    final allow = widget.setup.allowLocation;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              '사진 위치 접근이 허용되지 않아 위치를 읽을 수 없습니다. '
              '허용한 뒤 "새 사진 읽기"를 다시 누르세요.',
            ),
          ),
          if (allow != null)
            TextButton(onPressed: allow, child: const Text('허용')),
        ],
      ),
    );
  }

  /// 한 폴더가 다른 폴더 안에 있으면 같은 사진을 두 번 색인하므로 겹친다고 본다.
  static bool _overlaps(String a, String b) {
    // 휴대폰 폴더의 빈 경로는 내부 저장소 전체다.
    if (a.isEmpty || b.isEmpty) return true;
    String folder(String path) => path.endsWith('/') ? path : '$path/';
    return folder(a).startsWith(folder(b)) || folder(b).startsWith(folder(a));
  }
}
