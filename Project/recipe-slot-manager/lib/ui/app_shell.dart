import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/ble/ble_link.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/notch_nav_bar.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/ui/loadout_list_page.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';
import 'package:recipe_slot_manager/ui/photos_page.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/recipe_list_page.dart';
import 'package:recipe_slot_manager/ui/slots_page.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';

/// Screens. The wide dock shows all of them, the phone bar only [onPhone] ones.
/// A cell shows [short] (and [fill] while picked); screen readers and hover
/// use [label].
const _destinations = [
  (
    icon: AppIcons.filmStrip,
    fill: AppIcons.filmStripFill,
    label: '레시피',
    short: '레시피',
    onPhone: true,
  ),
  (
    icon: AppIcons.stack,
    fill: AppIcons.stackFill,
    label: '세트',
    short: '세트',
    onPhone: true,
  ),
  (
    icon: AppIcons.camera,
    fill: AppIcons.cameraFill,
    label: '카메라 (사용자 설정 C1–C7)',
    short: '카메라',
    onPhone: true,
  ),
  (
    icon: AppIcons.images,
    fill: AppIcons.imagesFill,
    label: '사진',
    short: '사진',
    onPhone: true,
  ),
];

/// 넓은 창에서 목적지로 가는 단축키(맥은 ⌘, 그 밖은 Ctrl + 숫자).
const _digitKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
];

/// 사진 탭의 [_destinations] 번호.
const _photosIndex = 3;

/// 휴대폰 막대에 보이는 목적지의 [_destinations] 번호.
final _phoneIndexes = [
  for (var i = 0; i < _destinations.length; i++)
    if (_destinations[i].onPhone) i,
];

final _allIndexes = [for (var i = 0; i < _destinations.length; i++) i];

/// 위쪽 카메라 연결 막대, 아래쪽 작업 로그, 하단 노치 막대([NotchNavBar])로 된 앱의 바깥 틀.
///
/// 휴대폰 배치([AppBreakpoints])에서는 폭을 채운 막대와 접힌 로그를 쓰고, 그 밖에는 가운데
/// 독 막대, 펼친 로그, ⌘/Ctrl+숫자 단축키를 쓴다.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.session,
    required this.library,
    required this.photos,
    this.placeLogger,
    this.bluetooth,
    this.headerActions = const [],
    this.initialIndex = 0,
    this.landFromBoot = false,
    this.bootAt = DialSpinLoader.introEnd,
  });

  /// The start screen's mark is still in the middle: it flies into the
  /// camera bar's mark and the screens come out from behind it (motion K1).
  final bool landFromBoot;

  /// How far the start screen's dial had played ([DialSpinLoader.intro]):
  /// the landing picks it up there, so nothing jumps.
  final Duration bootAt;

  final CameraSession session;
  final LibraryStore library;
  final PhotosSetup photos;

  /// 세트를 카메라에 저장한 뒤 위치와 세트를 기록한다.
  final PlaceLogger? placeLogger;

  /// Bluetooth backup reading on the camera tab (Android only).
  final BleLink? bluetooth;

  /// 연결 버튼 앞에 놓을 버튼 (동기화 등).
  final List<Widget> headerActions;
  final int initialIndex;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with TickerProviderStateMixin {
  /// How wide the camera bar's ends are when they share a row with the
  /// tab's head ([BarInset]); measured, the first guesses keep the head
  /// from jumping much.
  final _barLeft = ValueNotifier(260.0);

  /// The camera's name while a Bluetooth backup read holds the link.
  final _bluetoothCamera = ValueNotifier<String?>(null);
  final _barRight = ValueNotifier(120.0);

  late var _index = widget.initialIndex;

  /// Motion K1: the start mark landing in the camera bar.
  late final _land =
      AnimationController(vsync: this, duration: _BootLanding.length)
        ..addStatusListener((status) {
          if (status.isCompleted) setState(() => _landing = false);
        });
  late var _landing = widget.landFromBoot;
  final _markKey = GlobalKey();
  Rect? _markRect;

  /// The start dial's mark, drawn again where it was ([_BootLanding]).
  final _bootMarkKey = GlobalKey();
  Rect? _bootRect;

  @override
  void initState() {
    super.initState();
    if (!_landing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Rect? rectOf(GlobalKey key) {
        final box = key.currentContext?.findRenderObject() as RenderBox?;
        return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      }

      final mark = rectOf(_markKey);
      final boot = rectOf(_bootMarkKey);
      if (mark == null || boot == null || AppMotion.reduced(context)) {
        setState(() => _landing = false);
        return;
      }
      setState(() {
        _markRect = mark;
        _bootRect = boot;
      });
      _land.forward();
    });
  }

  /// The tab change in progress: the screen being left swings out while
  /// the picked one swings in ([ScreenTurn]).
  late final _turn = AnimationController(vsync: this, value: 1)
    ..addStatusListener((status) {
      if (status.isCompleted && _leaving != null) {
        setState(() => _leaving = null);
      }
    });
  int? _leaving;
  var _toward = 1;

  @override
  void dispose() {
    _bluetoothCamera.dispose();
    _turn.dispose();
    _land.dispose();
    _barLeft.dispose();
    _barRight.dispose();
    super.dispose();
  }

  /// Phones: whether the log line was asked for by tapping the camera state.
  var _logShown = false;

  /// Each tab's page, made once ([build]).
  final _pages = <int, Widget>{};

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    _pages.clear();
  }

  /// Tabs opened so far, in the order they were first opened.
  late final _opened = <int>{widget.initialIndex};

  /// Tab → what that screen has ready to save, shown on the shutter.
  final _shutters = <int, ShutterSlot>{};

  ShutterSlot _shutterOf(int index) =>
      _shutters.putIfAbsent(index, ShutterSlot.new);

  void _select(int index) {
    if (index == _index) return;
    // A tick in the hand on phones; desktops ignore it.
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _leaving = _index;
      _toward = index > _index ? 1 : -1;
      _index = index;
      _opened.add(index);
    });
    // With reduce motion the turn is a short dissolve (ScreenTurn).
    _turn
      ..duration = AppMotion.change(context, AppMotion.tabTurn)
      ..forward(from: 0);
  }

  /// 사진 탭으로 가서 [recipeId] 레시피로 찍은 사진만 보인다.
  void _showRecipePhotos(String recipeId) {
    widget.photos.filter.value = PhotoFilter(recipes: {recipeId});
    _select(_photosIndex);
  }

  @override
  Widget build(BuildContext context) {
    final compact = AppBreakpoints.isCompact(context);
    // 휴대폰 아래 탭에 없는 화면을 보던 중 창이 좁아지면 첫 탭을 보인다. 넓어지면 돌아간다.
    final shown = compact && !_phoneIndexes.contains(_index) ? 0 : _index;
    // Built once per tab: a new page widget would rebuild that whole tab,
    // hidden ones included, on every tab change.
    Widget pageOf(int index) => _pages.putIfAbsent(
      index,
      () => switch (index) {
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
          places: widget.photos.places,
          photos: widget.photos,
        ),
        2 => SlotsPage(
          session: widget.session,
          library: widget.library,
          placeLogger: widget.placeLogger,
          bluetooth: widget.bluetooth,
          bluetoothCamera: _bluetoothCamera,
        ),
        _ => PhotosPage(
          setup: widget.photos,
          library: widget.library,
          session: widget.session,
        ),
      },
    );
    // Wide windows: the camera bar and the tab's head share one row
    // (A1-1). The bar keeps its two ends over the body; the head sits
    // between them.
    final window = MediaQuery.sizeOf(context).width;
    final oneRow = !compact && window >= AppBreakpoints.wide;
    final bodyLeft = (window - math.min(window, AppBreakpoints.maxBody)) / 2;
    CameraBar bar(CameraBarPart part) => CameraBar(
      session: widget.session,
      actions: widget.headerActions,
      showMark: true,
      markKey: _markKey,
      hideMark: _landing,
      part: part,
      bluetooth: _bluetoothCamera,
      onStateTap: compact ? () => setState(() => _logShown = !_logShown) : null,
    );
    Widget end(CameraBarPart part, ValueNotifier<double> width) => SizedBox(
      height: BarInset.rowHeight,
      child: Center(
        widthFactor: 1,
        child: _WidthReport(width: width, child: bar(part)),
      ),
    );
    final body = Expanded(
      key: const ValueKey('shell-body'),
      // Screens already opened stay alive behind the one shown, so edits
      // not saved yet survive a trip to another tab.
      child: ListenableBuilder(
        listenable: Listenable.merge([_barLeft, _barRight]),
        // Always in the tree: wrapping only in one-row mode would rebuild
        // every tab, losing its state, when the window crossed the width.
        builder: (context, child) => BarInset(
          on: oneRow,
          left: math.max(AppSpacing.lg, _barLeft.value - bodyLeft),
          right: math.max(AppSpacing.lg, _barRight.value - bodyLeft),
          child: child!,
        ),
        child: MaxBodyWidth(
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final index in {..._opened, shown})
                Offstage(
                  key: ValueKey('tab-$index'),
                  offstage: index != shown && index != _leaving,
                  // A hidden screen must not keep the keyboard.
                  child: ExcludeFocus(
                    excluding: index != shown,
                    child: TickerMode(
                      enabled: index == shown,
                      child: IgnorePointer(
                        ignoring: index != shown,
                        child: ScreenTurn(
                          // At rest (1) for every screen but the two turning.
                          turn: index == shown || index == _leaving
                              ? _turn
                              : kAlwaysCompleteAnimation,
                          toward: _toward,
                          entering: index != _leaving,
                          child: ShutterScope(
                            slot: _shutterOf(index),
                            child: pageOf(index),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              // Over the end of the screen in front, not a band of its own.
              // On a phone the bar below gives way to it, so it keeps
              // clear of the gesture bar itself.
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: compact
                        ? MediaQuery.viewPaddingOf(context).bottom
                        : 0,
                  ),
                  child: ShutterBar(slot: _shutterOf(shown)),
                ),
              ),
              ConnectingVeil(session: widget.session),
            ],
          ),
        ),
      ),
    );
    final content = Stack(
      children: [
        Column(
          children: [
            if (!oneRow) ...[bar(CameraBarPart.all), const Divider(height: 1)],
            body,
            LogPanel(log: widget.session.log, quiet: compact && !_logShown),
          ],
        ),
        if (oneRow) ...[
          const Positioned(
            left: 0,
            right: 0,
            top: BarInset.rowHeight,
            child: Divider(height: 1),
          ),
          Positioned(left: 0, top: 0, child: end(CameraBarPart.left, _barLeft)),
          Positioned(
            right: 0,
            top: 0,
            child: end(CameraBarPart.right, _barRight),
          ),
        ],
      ],
    );
    final visible = compact ? _phoneIndexes : _allIndexes;
    final mac = defaultTargetPlatform == TargetPlatform.macOS;

    // 배치가 바뀌어도 화면 상태가 남도록 본문은 늘 같은 자리(같은 키)에 둔다.
    final scaffold = Scaffold(
      // 아래 여백(제스처 막대)은 하단 막대가 홈 색으로 채운다.
      body: SafeArea(
        bottom: false,
        child: KeyedSubtree(
          key: const ValueKey('shell-content'),
          child: content,
        ),
      ),
      // Phones: while the screen in front has something to save, the bar
      // folds away and the shutter block takes the bottom. The edit is
      // left by saving or by going back.
      bottomNavigationBar: ListenableBuilder(
        listenable: _shutterOf(shown),
        builder: (context, bar) => AnimatedSize(
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.ease,
          alignment: Alignment.topCenter,
          child: compact && _shutterOf(shown).offer != null
              ? const SizedBox(width: double.infinity)
              : bar,
        ),
        // R2: an amber dot on 사진 while a folder kept in the account can be
        // connected here.
        child: ListenableBuilder(
          listenable: widget.photos.store,
          builder: (context, _) {
            final device = widget.photos.device;
            final waiting =
                device != null &&
                groupAccountSources(
                  widget.photos.store.accountSources,
                  widget.photos.store.sources,
                  device,
                ).reconnect.isNotEmpty;
            return NotchNavBar(
              dock: !compact,
              selected: visible.indexOf(shown),
              onSelected: (i) => _select(visible[i]),
              shortcutLabel: compact
                  ? null
                  : (i) => '${mac ? '⌘' : 'Ctrl+'}${i + 1}',
              items: [
                for (final i in visible)
                  NotchNavItem(
                    icon: _destinations[i].icon,
                    selectedIcon: _destinations[i].fill,
                    label: _destinations[i].short,
                    tooltip: _destinations[i].label,
                    notice: i == _photosIndex && waiting
                        ? '다시 연결할 폴더 있음'
                        : null,
                  ),
              ],
            );
          },
        ),
      ),
    );
    // Keep the wrapper across layout changes to preserve widget state, only
    // enabling keyboard bindings on wide layouts.
    return CallbackShortcuts(
      bindings: {
        if (!compact)
          for (final i in visible)
            SingleActivator(_digitKeys[i], meta: mac, control: !mac): () =>
                _select(i),
      },
      // Exclude the shortcut listener node from Tab traversal.
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: !_landing
            ? scaffold
            : Stack(
                children: [
                  scaffold,
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _BootLanding(
                        progress: _land,
                        bootAt: widget.bootAt,
                        bootMarkKey: _bootMarkKey,
                        source: _bootRect,
                        target: _markRect,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Motion K1 (board `BootLogo`): the start screen's mark flies into the
/// camera bar's mark ([target]) on [AppMotion.swing], getting smaller; under
/// 32px it becomes the one-dot mark by itself ([BrandMarkPlate.forSize]).
///
/// The start screen is drawn again where it was, from [bootAt] on, so the
/// hand-over shows no jump: its ticks and C1–C7 fade out while the mark
/// leaves, the dots still to light come on during the flight, and the
/// screen's dark fades away behind it as it lands.
class _BootLanding extends StatelessWidget {
  const _BootLanding({
    required this.progress,
    required this.bootAt,
    required this.bootMarkKey,
    required this.source,
    required this.target,
  });

  final Animation<double> progress;
  final Duration bootAt;
  final GlobalKey bootMarkKey;

  /// Where the start dial's mark is and where the camera bar's mark is;
  /// null until measured, after the first frame.
  final Rect? source;
  final Rect? target;

  static const _fly = 440, _fade = 300, _fadeFrom = 340;
  static const length = Duration(milliseconds: _fadeFrom + _fade);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: progress,
    builder: (context, _) {
      final ms = progress.value * length.inMilliseconds;
      final fly = AppMotion.swing.transform((ms / _fly).clamp(0.0, 1.0));
      final fade = AppMotion.ease.transform(
        ((ms - _fadeFrom) / _fade).clamp(0.0, 1.0),
      );
      // Ticks and labels leave in the first moment of the flight.
      final rest =
          1 -
          AppMotion.ease.transform(
            (ms / AppMotion.fade.inMilliseconds).clamp(0.0, 1.0),
          );
      final from = source, to = target;
      final flying = from != null && to != null && progress.value > 0;
      // The dots still to come light up over the flight, the last one
      // settling as the mark lands.
      final bootMs = bootAt.inMilliseconds.toDouble();
      final endMs = DialSpinLoader.introEnd.inMilliseconds.toDouble();
      final dotMs = bootMs >= endMs
          ? endMs
          : bootMs + (endMs - bootMs) * progress.value;
      return Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.background.withValues(alpha: 1 - fade),
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: rest,
              // The start screen already said it was opening.
              child: ExcludeSemantics(
                child: Center(
                  child: DialSpinLoader.intro(
                    startAt: bootAt,
                    markKey: bootMarkKey,
                    showMark: !flying,
                  ),
                ),
              ),
            ),
          ),
          if (flying) _mark(from, to, fly, dotMs),
        ],
      );
    },
  );

  Widget _mark(Rect from, Rect to, double fly, double dotMs) {
    final centre = Offset.lerp(from.center, to.center, fly)!;
    final size = from.width + (to.width - from.width) * fly;
    return Positioned(
      left: centre.dx - size / 2,
      top: centre.dy - size / 2,
      child: BrandMark(
        size: size,
        dots: [for (var s = 1; s <= 7; s++) DialSpinLoader.introDot(s, dotMs)],
      ),
    );
  }
}

/// The top bar: a state dot, the camera, a note (connecting, or why the
/// link dropped), then [actions] (sync) and the connect button. Six states
/// with the sync bar: no camera, connecting, connected and synced, syncing,
/// signed out, lost (`design/canvas/SystemScreens.dc.html`).
/// [showMark] puts the brand mark first.
/// Which part of the [CameraBar] to draw: all of it on its own row, or one
/// of its ends when it shares the row with a tab's head ([BarInset]).
enum CameraBarPart { all, left, right }

class CameraBar extends StatelessWidget {
  const CameraBar({
    super.key,
    required this.session,
    this.actions = const [],
    this.showMark = false,
    this.markKey,
    this.hideMark = false,
    this.onStateTap,
    this.part = CameraBarPart.all,
    this.bluetooth,
  });

  final CameraBarPart part;

  /// The camera's name while a Bluetooth backup read holds the link: the
  /// dot breathes and the note says "블루투스", never "연결됨" (that means
  /// the USB connection slots can be written over).
  final ValueListenable<String?>? bluetooth;

  /// The camera's name gives way past this in the shared row.
  static const maxNameWidth = 160.0;

  /// On the brand mark, so the start mark can land on it (motion K1).
  final Key? markKey;

  /// While the start mark is flying in, the bar's own mark waits unseen.
  final bool hideMark;

  /// Phones: tapping the state shows or hides the log line.
  final VoidCallback? onStateTap;

  final CameraSession session;
  final List<Widget> actions;
  final bool showMark;

  static const dotKey = ValueKey('camera-state-dot');
  static const connectKey = ValueKey('camera-connect');

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([session, ?bluetooth]),
      builder: (context, _) {
        final connecting = session.busy && !session.connected;
        final lost = session.connected || connecting ? null : session.lost;
        final viaBluetooth = session.connected || connecting
            ? null
            : bluetooth?.value;
        final (state, color) = switch ((session.connected, connecting, lost)) {
          (true, _, _) => ('연결됨', AppColors.success),
          (_, true, _) => ('연결 중', AppColors.text),
          _ when viaBluetooth != null => ('블루투스', AppColors.text),
          (_, _, _?) => ('연결 끊김', AppColors.accent),
          _ => ('카메라 없음', AppColors.faint),
        };
        final camera = viaBluetooth ?? session.model ?? lost?.model;
        final note = connecting ? '연결 중' : lost?.reason ?? '';
        final mark = [
          if (showMark) ...[
            Opacity(
              opacity: hideMark ? 0 : 1,
              child: BrandMark(key: markKey, size: 28),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
        ];
        // The dot keeps its own size; the tap area around it is a full
        // touch target. Merged, the dot reads as one node: the state, and on
        // phones a button that shows the log.
        final dot = MergeSemantics(
          child: Semantics(
            button: onStateTap != null,
            hint: onStateTap == null ? null : '작업 기록 보기',
            child: InkResponse(
              onTap: onStateTap,
              radius: AppBreakpoints.phoneTap / 2,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: onStateTap == null ? 0 : AppBreakpoints.phoneTap,
                  minHeight: onStateTap == null ? 0 : AppBreakpoints.phoneTap,
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: _StateDot(
                    key: dotKey,
                    label: state,
                    color: color,
                    pulse: connecting || viaBluetooth != null,
                    log: session.log,
                  ),
                ),
              ),
            ),
          ),
        );
        // The camera's name rolls in when it connects or drops.
        final label = Text(
          camera ?? '카메라 없음',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: camera == null ? null : AppType.dialFamily,
            fontSize: camera == null ? 14 : 16,
            fontWeight: FontWeight.w700,
            color: camera == null ? AppColors.textMuted : AppColors.text,
          ),
        );
        final name = RollSwitcher(
          alignment: Alignment.centerLeft,
          child: viaBluetooth == null
              ? KeyedSubtree(key: ValueKey(camera), child: label)
              : Row(
                  key: ValueKey(('bluetooth', camera)),
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: [
                    Flexible(child: label),
                    const Text(
                      '블루투스',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
        );
        final buttons = Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            if (session.busy && session.connected) const BrandSpinner(),
            ...actions,
            // The connection as an icon control: what it shows is the
            // state, a press connects.
            if (!session.connected)
              StateIcon(
                key: CameraBar.connectKey,
                icon: switch ((connecting, lost)) {
                  (true, _) => AppIcons.aperture,
                  (_, _?) => AppIcons.linkBreak,
                  _ => AppIcons.plugs,
                },
                color: lost == null || connecting
                    ? AppColors.text
                    : AppColors.accent,
                busy: connecting,
                label: switch ((connecting, lost)) {
                  (true, _) => '연결 중',
                  (_, _?) => '다시 연결',
                  _ => '연결',
                },
                onPressed: connecting ? null : session.connect,
              ),
          ],
        );
        const edge = EdgeInsets.symmetric(horizontal: AppSpacing.lg);
        switch (part) {
          case CameraBarPart.left:
            // Sharing the row with a tab's head: the note gives way (the log
            // line still says why a connection dropped), a line parts the
            // camera from the head.
            return Padding(
              padding: edge,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...mark,
                  dot,
                  const SizedBox(width: AppSpacing.md),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: maxNameWidth),
                    child: name,
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  const SizedBox(
                    width: 1,
                    height: 24,
                    child: ColoredBox(color: AppColors.line),
                  ),
                ],
              ),
            );
          case CameraBarPart.right:
            return Padding(padding: edge, child: buttons);
          case CameraBarPart.all:
            break;
        }
        return Padding(
          padding: edge.copyWith(top: AppSpacing.sm, bottom: AppSpacing.sm),
          child: Row(
            children: [
              ...mark,
              dot,
              const SizedBox(width: AppSpacing.md),
              // More room than the note, so "카메라 없음" is not cut short
              // on a phone.
              // With Bluetooth the name carries its tag, so it takes the
              // room the lone connect button does not need.
              Flexible(flex: viaBluetooth == null ? 3 : 6, child: name),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              // With large text the buttons scroll sideways instead of
              // overflowing.
              Flexible(
                flex: viaBluetooth == null ? 6 : 3,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: buttons,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The camera state as a dot; it pulses while connecting and blinks once
/// when a job fails (the failure line then comes up in the log).
class _StateDot extends StatefulWidget {
  const _StateDot({
    super.key,
    required this.label,
    required this.color,
    required this.pulse,
    required this.log,
  });

  final String label;
  final Color color;
  final bool pulse;
  final CameraLog log;

  @override
  State<_StateDot> createState() => _StateDotState();
}

class _StateDotState extends State<_StateDot>
    with SingleTickerProviderStateMixin {
  late final _blink = AnimationController(
    vsync: this,
    duration: AppMotion.slide,
    value: 1,
  );

  /// The latest log entry already seen, so only a new failure blinks.
  late (DateTime, String)? _seen = widget.log.entries.lastOrNull;

  @override
  void initState() {
    super.initState();
    widget.log.addListener(_onLog);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(_StateDot old) {
    super.didUpdateWidget(old);
    if (old.log != widget.log) {
      old.log.removeListener(_onLog);
      widget.log.addListener(_onLog);
    }
    _follow();
  }

  void _onLog() {
    final latest = widget.log.entries.lastOrNull;
    if (latest == null || latest == _seen) return;
    _seen = latest;
    final failed = LogLine(time: latest.$1, message: latest.$2).failed;
    if (!failed) return;
    // After the frame: a failed connect is logged while the dot still
    // pulses, and stops pulsing in that frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.pulse || AppMotion.reduced(context)) return;
      // One blink, not a shake: down and back.
      _blink
        ..value = 1
        ..animateTo(0, duration: AppMotion.fade, curve: AppMotion.ease).then(
          (_) => mounted ? _blink.animateTo(1, duration: AppMotion.fade) : null,
        );
    });
  }

  void _follow() {
    final still = AppMotion.of(context, AppMotion.fade) == Duration.zero;
    if (widget.pulse && !still) {
      if (!_blink.isAnimating) _blink.repeat(reverse: true);
    } else {
      _blink
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    widget.log.removeListener(_onLog);
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: widget.label,
      child: FadeTransition(
        opacity: Tween(begin: 0.3, end: 1.0).animate(_blink),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
          child: const SizedBox.square(dimension: 8),
        ),
      ),
    );
  }
}

/// Covers the screens with the waiting dial while the camera is being
/// reached, on every tab, then says so if it was not reached (Figma 55:2).
/// A failed attempt ends in milliseconds, so the dial stays for [_hold] to
/// be seen at all. While the dial shows, taps pass through.
class ConnectingVeil extends StatefulWidget {
  const ConnectingVeil({super.key, required this.session});

  final CameraSession session;

  static const dialKey = ValueKey('connecting-veil');
  static const failedKey = ValueKey('connect-failed');

  @override
  State<ConnectingVeil> createState() => _ConnectingVeilState();
}

class _ConnectingVeilState extends State<ConnectingVeil>
    with SingleTickerProviderStateMixin {
  static const _hold = Duration(milliseconds: 900);

  /// Runs once per attempt; the dial stays until it and the attempt end.
  late final _held = AnimationController(vsync: this, duration: _hold)
    ..addStatusListener((_) => setState(() {}));
  var _connecting = false;

  CameraSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _session.addListener(_follow);
  }

  @override
  void didUpdateWidget(ConnectingVeil old) {
    super.didUpdateWidget(old);
    if (old.session == _session) return;
    old.session.removeListener(_follow);
    _session.addListener(_follow);
  }

  void _follow() {
    final connecting = _session.busy && !_session.connected;
    if (connecting &&
        !_connecting &&
        AppMotion.of(context, AppMotion.fade) != Duration.zero) {
      _held.forward(from: 0);
    }
    // Also when only the failure changed.
    setState(() => _connecting = connecting);
  }

  @override
  void dispose() {
    _session.removeListener(_follow);
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Once connected the screens show their own reading state.
    final dial = _connecting || (_held.isAnimating && !_session.connected);
    final failure = dial ? null : _session.connectFailure;
    return IgnorePointer(
      ignoring: failure == null,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fade),
        child: switch ((dial, failure)) {
          (true, _) => const _Veil(
            key: ConnectingVeil.dialKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.lg,
              children: [
                DialSpinLoader.waiting(size: 120),
                Text(
                  '카메라 연결 중',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          (_, final reason?) => GestureDetector(
            key: ConnectingVeil.failedKey,
            // A tap beside the card closes it.
            behavior: HitTestBehavior.opaque,
            onTap: _session.dismissConnectFailure,
            child: _Veil(
              // The card grows into focus and shakes once: a refusal.
              child: Arrive(
                shake: true,
                child: _ConnectFailed(
                  reason: reason,
                  onClose: _session.dismissConnectFailure,
                  onRetry: _session.connect,
                ),
              ),
            ),
          ),
          _ => const SizedBox.expand(),
        },
      ),
    );
  }
}

/// The dimmed layer over the screens, with [child] in the middle.
class _Veil extends StatelessWidget {
  const _Veil({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: ColoredBox(
      color: AppColors.background.withValues(alpha: 0.92),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: child,
        ),
      ),
    ),
  );
}

/// "연결 실패": why, and the way to try again.
class _ConnectFailed extends StatelessWidget {
  const _ConnectFailed({
    required this.reason,
    required this.onClose,
    required this.onRetry,
  });

  final String reason;
  final VoidCallback onClose;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      // Taps on the card itself do not close it.
      child: GestureDetector(
        onTap: () {},
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: AppDecor.panel,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              const Icon(AppIcons.plugs, size: 28, color: AppColors.accent),
              const Text(
                '연결 실패',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              Text(reason, style: const TextStyle(color: AppColors.textMuted)),
              ActionRow(
                children: [
                  OutlinedButton(onPressed: onClose, child: const Text('닫기')),
                  FilledButton(onPressed: onRetry, child: const Text('다시 연결')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reports its child's laid-out width to [width] after the frame.
class _WidthReport extends SingleChildRenderObjectWidget {
  const _WidthReport({required this.width, super.child});

  final ValueNotifier<double> width;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWidthReport(width);

  @override
  void updateRenderObject(BuildContext context, _RenderWidthReport render) =>
      render.width = width;
}

class _RenderWidthReport extends RenderProxyBox {
  _RenderWidthReport(this.width);

  ValueNotifier<double> width;

  @override
  void performLayout() {
    super.performLayout();
    final measured = size.width;
    if (measured == width.value) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      width.value = measured;
    });
  }
}
