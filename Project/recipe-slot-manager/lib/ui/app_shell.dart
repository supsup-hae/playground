import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/raw_developer.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/ui/design_gallery_page.dart';
import 'package:recipe_slot_manager/ui/loadout_list_page.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';
import 'package:recipe_slot_manager/ui/photos_page.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/raw_preview_page.dart';
import 'package:recipe_slot_manager/ui/recipe_list_page.dart';
import 'package:recipe_slot_manager/ui/slots_page.dart';

/// 화면 목적지. 넓은 창의 레일은 전부, 휴대폰 아래 탭은 [onPhone] 인 것만 보인다.
const _destinations = [
  (icon: AppIcons.filmStrip, label: '레시피', onPhone: true),
  (icon: AppIcons.stack, label: '세트', onPhone: true),
  (icon: AppIcons.camera, label: '사용자 설정', onPhone: true),
  (icon: AppIcons.aperture, label: 'RAW 미리보기', onPhone: true),
  (icon: AppIcons.images, label: '사진', onPhone: true),
  // 개발용 화면이라 휴대폰 아래 탭(5개)에서는 뺀다.
  (icon: AppIcons.palette, label: '디자인', onPhone: false),
];

/// 사진 탭의 [_destinations] 번호.
const _photosIndex = 4;

/// 휴대폰 아래 탭에 보이는 목적지의 [_destinations] 번호.
final _phoneIndexes = [
  for (var i = 0; i < _destinations.length; i++)
    if (_destinations[i].onPhone) i,
];

/// 위쪽 카메라 연결 막대, 아래쪽 작업 로그, 화면 탐색으로 된 앱의 바깥 틀.
///
/// 휴대폰 배치([AppBreakpoints])에서는 아래 탭과 접힌 로그를 쓰고, 그 밖에는 왼쪽 레일과 펼친
/// 로그를 쓴다.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.session,
    required this.library,
    required this.photos,
    this.placeLogger,
    this.headerActions = const [],
    this.initialIndex = 0,
  });

  final CameraSession session;
  final LibraryStore library;
  final PhotosSetup photos;

  /// 세트를 카메라에 저장한 뒤 위치와 세트를 기록한다.
  final PlaceLogger? placeLogger;

  /// 연결 버튼 앞에 놓을 버튼 (동기화 등).
  final List<Widget> headerActions;
  final int initialIndex;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late var _index = widget.initialIndex;

  /// 보낸 RAF 를 화면을 오가도 기억하도록 셸이 들고 있는다.
  late final _developer = RawDeveloper(widget.session.camera);

  void _select(int index) => setState(() => _index = index);

  /// 사진 탭으로 가서 [recipeId] 레시피로 찍은 사진만 보인다.
  void _showRecipePhotos(String recipeId) {
    widget.photos.filter.value = PhotoFilter(recipes: {recipeId});
    _select(_photosIndex);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final compact =
        size.width < AppBreakpoints.compactWidth ||
        size.height < AppBreakpoints.compactHeight;
    // 휴대폰 아래 탭에 없는 화면을 보던 중 창이 좁아지면 첫 탭을 보인다. 넓어지면 돌아간다.
    final shown = compact && !_phoneIndexes.contains(_index) ? 0 : _index;
    final page = switch (shown) {
      0 => RecipeListPage(
        library: widget.library,
        session: widget.session,
        photos: widget.photos,
        onShowPhotos: _showRecipePhotos,
      ),
      1 => LoadoutListPage(
        library: widget.library,
        session: widget.session,
        placeLogger: widget.placeLogger,
      ),
      2 => SlotsPage(session: widget.session),
      3 => RawPreviewPage(
        session: widget.session,
        library: widget.library,
        developer: _developer,
      ),
      _photosIndex => PhotosPage(setup: widget.photos, library: widget.library),
      _ => const DesignGalleryPage(),
    };
    final content = Column(
      children: [
        CameraBar(
          session: widget.session,
          actions: widget.headerActions,
          showMark: compact,
        ),
        const Divider(height: 1),
        Expanded(child: page),
        LogPanel(log: widget.session.log, compact: compact),
      ],
    );

    // 배치가 바뀌어도 화면 상태가 남도록 본문은 늘 같은 자리(같은 키)에 둔다.
    return Scaffold(
      // 아래 탭일 때 아래 여백(제스처 막대)은 NavigationBar 가 맡는다.
      body: SafeArea(
        bottom: !compact,
        child: Row(
          children: [
            if (!compact) ...[
              NavigationRail(
                leading: const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  child: BrandMark(size: 40),
                ),
                selectedIndex: _index,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: _select,
                destinations: [
                  for (final (:icon, :label, onPhone: _) in _destinations)
                    NavigationRailDestination(
                      icon: Icon(icon),
                      label: Text(label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(key: const ValueKey('shell-content'), child: content),
          ],
        ),
      ),
      bottomNavigationBar: compact
          ? NavigationBar(
              selectedIndex: _phoneIndexes.indexOf(shown),
              onDestinationSelected: (i) => _select(_phoneIndexes[i]),
              destinations: [
                for (final i in _phoneIndexes)
                  NavigationDestination(
                    icon: Icon(_destinations[i].icon),
                    label: _destinations[i].label,
                  ),
              ],
            )
          : null,
    );
  }
}

/// 카메라 모델과 연결 버튼. 작업 중이면 진행 표시를 보인다.
/// [showMark] 면 맨 앞에 브랜드 마크를 둔다(레일이 없는 휴대폰 배치).
class CameraBar extends StatelessWidget {
  const CameraBar({
    super.key,
    required this.session,
    this.actions = const [],
    this.showMark = false,
  });

  final CameraSession session;
  final List<Widget> actions;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            if (showMark) ...[
              const BrandMark(size: 28),
              const SizedBox(width: AppSpacing.md),
            ],
            Icon(
              AppIcons.camera,
              color: session.connected ? AppColors.text : AppColors.textMuted,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                session.model ?? '카메라 연결 안 됨',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            // 글꼴이 커서 버튼이 다 들어가지 않으면 가로로 밀어 볼 수 있게 한다.
            Flexible(
              flex: 3,
              child: Align(
                alignment: Alignment.centerRight,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (session.busy)
                        const Padding(
                          padding: EdgeInsets.only(right: AppSpacing.md),
                          child: SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ...actions,
                      const SizedBox(width: AppSpacing.sm),
                      FilledButton(
                        onPressed: session.connected || session.busy
                            ? null
                            : session.connect,
                        child: const Text('연결'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
