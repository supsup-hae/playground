import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 앱 전체 테마. 색과 모서리는 [AppColors]·[AppRadius] 에서만 가져온다.
ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.plate,
    onPrimary: AppColors.plateText,
    secondary: AppColors.plate,
    onSecondary: AppColors.plateText,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    surfaceContainerHighest: AppColors.surfaceRaised,
    onSurfaceVariant: AppColors.textMuted,
    outline: AppColors.line,
    outlineVariant: AppColors.line,
    error: AppColors.danger,
    onError: AppColors.background,
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    // Pushed screens slide in from the right and can be swiped back, the
    // same on the Mac and the phone.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const CupertinoPageTransitionsBuilder(),
      },
    ),
    // A press dims and gives instead of rippling.
    splashFactory: NoSplash.splashFactory,
    dividerColor: AppColors.line,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.divider),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        backgroundBuilder: pressGive,
        foregroundBuilder: pressGiveForeground,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        foregroundColor: AppColors.text,
        side: const BorderSide(color: AppColors.line),
        backgroundBuilder: pressGive,
        foregroundBuilder: pressGiveForeground,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        backgroundBuilder: pressGive,
        foregroundBuilder: pressGiveForeground,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: const ButtonStyle(
        backgroundBuilder: pressGive,
        foregroundBuilder: pressGiveForeground,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.line),
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AppColors.background,
      indicatorColor: AppColors.surfaceRaised,
      selectedIconTheme: IconThemeData(color: AppColors.text),
      unselectedIconTheme: IconThemeData(color: AppColors.textMuted),
      selectedLabelTextStyle: TextStyle(
        color: AppColors.text,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(color: AppColors.textMuted),
    ),
  );
}
