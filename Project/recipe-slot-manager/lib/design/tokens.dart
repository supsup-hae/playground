import 'package:flutter/widgets.dart';

/// 카메라 바디풍 검정 테마의 색. 바탕 회색은 글자 회색·실버 상판과 같은 따뜻한 계열이다.
/// 강조색(인덱스 빨강)은 고른 것의 점·막대에만 쓰고, 누르는 것은 실버 상판색([plate])으로 보인다.
/// 값의 출처는 `design/README.md` 의 디자인 값, 브랜드 기준은 `assets/brand/README.md`.
abstract final class AppColors {
  /// 화면 아래 홈(하단 막대), 슬롯 홈처럼 바탕보다 한 단 깊은 곳.
  static const recess = Color(0xFF0B0A09);
  static const background = Color(0xFF131210);

  /// The dim over the screen behind a popup.
  static const scrim = Color(0x80000000);
  static const surface = Color(0xFF1A1917);
  static const surfaceRaised = Color(0xFF201F1D);

  /// 카드 안 줄 사이 구분선.
  static const divider = Color(0xFF262523);
  static const line = Color(0xFF2F2D2B);
  static const lineStrong = Color(0xFF3B3936);
  static const text = Color(0xFFEDEDEB);
  static const textMuted = Color(0xFF9C9A96);

  /// 빈 슬롯 이름, 필름 이름처럼 한 단 흐린 글자. 면 위에서도 4.5:1 을 넘는다.
  static const textDim = Color(0xFF8A8781);

  /// 빈 슬롯의 테두리처럼 자리만 보이는 선, 꺼진 선택지. 글자에는 쓰지 않는다.
  static const faint = Color(0xFF5E5C59);

  /// 다이얼 로딩의 눈금 고리. 글자보다 한 단 흐리게 마크 둘레만 보인다.
  static const dialTick = Color(0xFF6E6B66);

  /// 실버 상판. 주 버튼, 세트 카드 머리, 바뀌는 슬롯 배지의 바탕.
  static const plate = Color(0xFFE6E3DD);

  /// 실버 판 머리(묶음 이름 판, 저장 팝업 위판)의 위·아래 끝 색. 위에서 아래로 흐른다.
  static const plateHighlight = Color(0xFFF1EFEA);
  static const plateShade = Color(0xFFDCD9D2);
  static const plateText = Color(0xFF131210);
  static const plateMuted = Color(0xFF5C5954);

  /// 앱 화면용 빨강. 어두운 바탕·면 위에서 4.5:1 이 되도록 [brandRed] 보다 밝고,
  /// 무채색과 어울리도록 채도는 80% 아래(78%)다.
  static const accent = Color(0xFFE85A47);

  /// 고른 작은 칩의 바탕(흰 글자). 넓은 면을 고르면 [selectedTint] 와 [accent] 막대를 쓴다.
  static const chip = Color(0xFFB8331F);

  /// 고른 줄·카드의 빨간빛 바탕.
  static const selectedTint = Color(0xFF3B1E1A);

  /// 경고·실패. 강조색이 빨강이므로 색상과 밝기 모두 강조색과 다른 앰버를 쓴다.
  static const danger = Color(0xFFF2A93B);
  static const success = Color(0xFF3FB27F);

  /// 아이콘·로고·인쇄용 브랜드 빨강. 작은 글자에는 쓰지 않는다.
  static const brandRed = Color(0xFFD7282F);

  /// 아이콘의 실버 상판.
  static const silver = Color(0xFFCFCBC4);

  /// Text and icons on [chip].
  static const onChip = Color(0xFFFFFFFF);

  /// Keyboard focus ring.
  static const focus = Color(0xFF9C9A96);
}

/// Shared decorations, so a frame or plate looks the same everywhere.
abstract final class AppDecor {
  /// A framed panel: cards, plates and the list-and-editor frame.
  static const panel = BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
    border: Border.fromBorderSide(BorderSide(color: AppColors.line)),
  );

  /// A sunken well: option groups and inline fields.
  static const well = BoxDecoration(
    color: AppColors.background,
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
    border: Border.fromBorderSide(BorderSide(color: AppColors.line)),
  );

  /// The deep shadow under a raised popup (the save popup, the colour
  /// picker).
  static const popupShadow = BoxShadow(
    color: Color(0xA6000000),
    blurRadius: 64,
    offset: Offset(0, 24),
  );

  /// The silver plate head, lighter at the top.
  static const plate = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.plateHighlight, AppColors.plateShade],
  );
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

/// 휴대폰 배치로 바꾸는 기준. 폭이 [compactWidth] 보다 좁거나 높이가 [compactHeight] 보다 낮으면
/// 아래 탭, 접힌 로그, 위아래로 쌓는 비교를 쓴다.
abstract final class AppBreakpoints {
  static const compactWidth = 600.0;
  static const compactHeight = 500.0;

  /// 휴대폰 폭에서 누르는 칸의 최소 높이(`design/README.md` 의 누르기).
  static const phoneTap = AppControl.touchMin;

  /// Phone layout: narrow, or short like a phone held sideways. The shell
  /// switches layout on the same rule.
  static bool isCompact(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width < compactWidth || size.height < compactHeight;
  }

  /// Height of a tap target: [wide] on large windows, at least [phoneTap] in
  /// the phone layout.
  static double tapHeight(BuildContext context, double wide) =>
      isCompact(context) && wide < phoneTap ? phoneTap : wide;

  /// An icon button's square: 40 on large windows, [phoneTap] on phones.
  static Size iconTap(BuildContext context) =>
      Size.square(tapHeight(context, iconSide));

  static const iconSide = 40.0;

  /// Width steps past the phone layout (WideOptions board): two panes side
  /// by side from [split], wide arrangements (plates, the empty camera tab)
  /// from [wide], and a side column for photos and versions from
  /// [sideColumn].
  static const split = 840.0;
  static const wide = 1200.0;
  static const sideColumn = 1600.0;

  /// The screen body stops growing here; wider windows centre it (decided
  /// 2026-12-03). The camera bar and log line still span the window.
  static const maxBody = 1920.0;

  /// The window is wide enough for a side column ([sideColumn]).
  static bool hasSideColumn(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= sideColumn;
}

/// 모서리. 안에 든 모양은 바깥 반경에서 간격을 뺀 값을 쓴다(카드 [lg] 안 4px 띄운 줄은 [md]).
abstract final class AppRadius {
  static const sm = 4.0;
  static const md = 8.0;
  static const lg = 12.0;
  static const xl = 16.0;
  static const pill = 999.0;
}

/// Control sizes (Figma `control/*`).
abstract final class AppControl {
  /// Small controls on large windows (segment chips, dial caps).
  static const desktopHeight = 32.0;

  /// Screen buttons (filled, outlined, text) on large windows; phones use
  /// [touchMin].
  static const buttonHeight = 40.0;
  static const touchMin = 44.0;
  static const inputHeight = 40.0;
  static const focusWidth = 2.0;

  /// A mouse over a button brightens it by this much, in place of a veil.
  static const hoverBrightness = 1.15;
}

/// Motion. Position and size decelerate on [ease]; [spring] overshoots and is
/// kept for rare moments (a dot popping, the save popup), never for things
/// pressed tens of times a day. In-screen moves stay at [move] or under;
/// [slide] is for whole-screen changes. [AppMotion.of] gives zero when the
/// system asks for less motion.
abstract final class AppMotion {
  static const ease = Cubic(0.22, 1, 0.36, 1);
  static const spring = Cubic(0.34, 1.56, 0.64, 1);

  /// Moving across the screen from one place to another (the start mark
  /// landing in the camera bar): slow out, fast across, slow in.
  static const swing = Cubic(0.77, 0, 0.175, 1);

  /// A long glide that keeps slowing to a stop (film winding in).
  static const drawer = Cubic(0.32, 0.72, 0, 1);
  static const fade = Duration(milliseconds: 200);
  static const move = Duration(milliseconds: 300);
  static const slide = Duration(milliseconds: 440);

  /// A press giving way under the finger, and how far it gives.
  static const press = Duration(milliseconds: 120);
  static const pressScale = 0.98;

  /// Letting go: back on [ease] with no overshoot.
  static const release = Duration(milliseconds: 200);

  /// One beat of the record lamp: a slot dot while the camera writes that
  /// slot dims to [lampLow] and back, never fully off (decided A3,
  /// 2026-12-03). Blinking means only "the camera is working".
  static const lamp = Duration(milliseconds: 900);
  static const lampLow = 0.35;

  /// The beat between items that appear one after another, and how far
  /// each rises as it comes in.
  static const stagger = Duration(milliseconds: 40);
  static const rise = 12.0;

  /// When the n-th item of a group starts to appear ([Reveal]): the gaps
  /// shrink, so the group arrives as one wave rather than a metronome
  /// (choreograph rule 3). Items past the last one start with it.
  static const waveMs = [0, 30, 55, 75, 90, 100, 105];

  /// How far an item of a group rises as it appears.
  static const waveRise = 8.0;

  /// Where a dialog starts growing from.
  static const dialogScale = 0.9;

  /// Where a card arriving in place starts growing from ([Arrive]): closer
  /// to full size than a dialog, as it does not come over the screen.
  static const arriveScale = 0.96;

  // Roles (design/canvas/MotionSystem.dc.html): three lengths only, and
  // closing is quicker than opening.

  /// Opening a page.
  static const open = slide;

  /// Turning to another tab: done tens of times a day, so quicker than a
  /// page (2026-12-01 audit).
  static const tabTurn = move;

  /// Going back from a page.
  static const close = move;

  /// A menu or a confirm coming up over the screen, and going away.
  static const coverIn = move;
  static const coverOut = fade;

  /// Stepping to the neighbour in the same list (the next photo).
  static const advance = move;

  /// Whether the reduce-motion setting is on.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [reduced] for code without a [BuildContext] (a route's durations).
  static bool get systemReduced => WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .disableAnimations;

  /// 움직임 줄이기(접근성)가 켜져 있으면 [Duration.zero].
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  /// A screen change: with reduce motion it stays as a short dissolve
  /// rather than none, so the change is still seen.
  static Duration change(BuildContext context, Duration d) =>
      reduced(context) ? fade : d;
}

abstract final class AppType {
  /// 눈금·값처럼 숫자가 바뀌어도 폭이 흔들리지 않아야 하는 글자.
  static const numeric = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
    color: AppColors.text,
  );

  /// 다이얼 각인 글꼴(Barlow Condensed). 다이얼 이름·눈금·값에 쓴다.
  static const dialFamily = 'BarlowCondensed';

  /// 다이얼 이름 (HIGHLIGHT).
  static const dialLabel = TextStyle(
    fontFamily: dialFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.6,
    color: AppColors.text,
  );

  /// 다이얼 아래 큰 값 (−1.5).
  static const dialValue = TextStyle(
    fontFamily: dialFamily,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    color: AppColors.text,
  );

  /// Screen name at the top left (Figma "Screen Title", Text/Title 20).
  static const screenTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );

  /// 카메라 메뉴처럼 작고 자간이 넓은 항목 이름.
  static const label = TextStyle(
    fontSize: 12,
    letterSpacing: 0.8,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
  );
}
