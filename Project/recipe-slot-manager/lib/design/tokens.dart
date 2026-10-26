import 'package:flutter/widgets.dart';

/// 카메라 바디풍 중립 검정 테마의 색. 강조색(인덱스 빨강)은 지금 고른 슬롯 점과 다이얼
/// 인덱스에만 쓰고, 누르는 것·고른 것은 실버 상판색([plate])으로 보인다.
/// 브랜드 기준은 `assets/brand/README.md`.
abstract final class AppColors {
  static const background = Color(0xFF121212);
  static const surface = Color(0xFF1A1A1A);
  static const surfaceRaised = Color(0xFF242424);
  static const line = Color(0xFF2E2E2E);
  static const text = Color(0xFFEDEDEB);
  static const textMuted = Color(0xFF9C9A96);

  /// 빈 슬롯의 테두리처럼 자리만 보이는 선.
  static const faint = Color(0xFF5E5C59);

  /// 실버 상판. 주 버튼, 세트 카드 머리, 바뀌는 슬롯 배지의 바탕.
  static const plate = Color(0xFFE6E3DD);
  static const plateText = Color(0xFF141414);
  static const plateMuted = Color(0xFF5C5954);

  /// 앱 화면용 빨강. 어두운 바탕·면 위에서 4.5:1 이 되도록 [brandRed] 보다 밝다.
  static const accent = Color(0xFFEA4A35);

  /// 경고·실패. 강조색이 빨강이므로 색상과 밝기 모두 강조색과 다른 앰버를 쓴다.
  static const danger = Color(0xFFF2A93B);
  static const success = Color(0xFF3FB27F);

  /// 아이콘·로고·인쇄용 브랜드 빨강. 작은 글자에는 쓰지 않는다.
  static const brandRed = Color(0xFFD7282F);

  /// 아이콘의 실버 상판.
  static const silver = Color(0xFFCFCBC4);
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
}

abstract final class AppRadius {
  static const sm = 4.0;
  static const md = 8.0;
  static const pill = 999.0;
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
    fontSize: 17,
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

  /// 카메라 메뉴처럼 작고 자간이 넓은 항목 이름.
  static const label = TextStyle(
    fontSize: 11,
    letterSpacing: 0.8,
    fontWeight: FontWeight.w600,
    color: AppColors.textMuted,
  );
}
