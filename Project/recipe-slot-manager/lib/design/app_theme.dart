import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// The keyboard focus ring.
const focusRing = BorderSide(
  color: AppColors.focus,
  width: AppControl.focusWidth,
);

/// [rest] normally, [focusRing] while the button has keyboard focus. Taps do
/// not focus a button, so only the keyboard brings the ring.
WidgetStateBorderSide _sideWithFocus(BorderSide? rest) =>
    WidgetStateBorderSide.resolveWith(
      (states) => states.contains(WidgetState.focused) ? focusRing : rest,
    );

/// [color] brightened as a mouse over a button shows it
/// ([AppControl.hoverBrightness]; each channel is multiplied, as CSS
/// `brightness()` does).
Color hoverBright(Color color) {
  double up(double channel) =>
      (channel * AppControl.hoverBrightness).clamp(0.0, 1.0);
  return Color.from(
    alpha: color.a,
    red: up(color.r),
    green: up(color.g),
    blue: up(color.b),
  );
}

/// [rest] brightened while a mouse is over the button; null otherwise, so
/// the button's own colour shows.
WidgetStateProperty<Color?> hoverColor(Color rest) =>
    WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.hovered) &&
              !states.contains(WidgetState.disabled)
          ? hoverBright(rest)
          : null,
    );

/// [rest] at rest and disabled-faded by Material otherwise, brightened under
/// a mouse.
WidgetStateProperty<Color?> _orHover(Color rest) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? null
          : states.contains(WidgetState.hovered)
          ? hoverBright(rest)
          : rest,
    );

/// No veil under a mouse (the colours brighten instead); the focus fill
/// stays.
final noHoverVeil = WidgetStateProperty.resolveWith<Color?>(
  (states) => states.contains(WidgetState.hovered) ? Colors.transparent : null,
);

/// Draws [focusRing] around [child] while it, or something in it, has
/// keyboard focus. For pressable rows and cells that are not buttons.
class FocusRing extends StatefulWidget {
  const FocusRing({super.key, this.radius = AppRadius.md, required this.child});

  final double radius;
  final Widget child;

  @override
  State<FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<FocusRing> {
  var _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: _focused
          ? BoxDecoration(
              border: const Border.fromBorderSide(focusRing),
              borderRadius: BorderRadius.circular(widget.radius),
            )
          : const BoxDecoration(),
      child: widget.child,
    ),
  );
}

/// 앱 전체 테마. 색과 모서리는 [AppColors]·[AppRadius] 에서만 가져온다.
/// The app theme. [phone] raises every button to the touch minimum (44)
/// instead of the screen button height (40). Use [appThemeBuilder] to pick
/// it by window size.
///
/// The same theme object comes back each time, so rebuilding the app does
/// not start a theme change animation.
ThemeData buildAppTheme({bool phone = false}) =>
    _themes[phone] ??= _buildTheme(phone: phone);

final _themes = <bool, ThemeData>{};

ThemeData _buildTheme({required bool phone}) {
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
  // Material's minimum width, with the app's button height.
  final buttonMin = Size(
    64,
    phone ? AppControl.touchMin : AppControl.buttonHeight,
  );
  return ThemeData(
    useMaterial3: true,
    // Desktop defaults to compact, which takes 8px off every button that
    // sets its own minimum height.
    visualDensity: VisualDensity.standard,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.background,
    // Pushed screens come forward like a pull of focus, the same on the
    // Mac and the phone.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const FocusPullTransitionsBuilder(),
      },
    ),
    // A press dims and gives instead of rippling.
    splashFactory: NoSplash.splashFactory,
    // A faint fill under the focus ring.
    focusColor: AppColors.focus.withValues(alpha: 0.12),
    dividerColor: AppColors.line,
    appBarTheme: const AppBarTheme(
      // Room for AppBarBack: the page padding and an icon button.
      leadingWidth: AppSpacing.lg + AppBreakpoints.phoneTap,
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      elevation: 0,
      titleTextStyle: AppType.screenTitle,
    ),
    // Menus look like the other covers: a raised plate with a line.
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surfaceRaised,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    // The same card as the save popup: raised, round, deep shadow, narrow.
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surfaceRaised,
      elevation: 24,
      shadowColor: Colors.black,
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 320),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      modalBackgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
    ),
    // Material's default is the light inverse surface; keep it dark.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceRaised,
      contentTextStyle: const TextStyle(color: AppColors.text),
      actionTextColor: AppColors.accent,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.lineStrong),
      ),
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
      style:
          FilledButton.styleFrom(
            minimumSize: buttonMin,
            shape: shape,
            backgroundBuilder: pressGive,
            foregroundBuilder: pressGiveForeground,
          ).copyWith(
            side: _sideWithFocus(null),
            backgroundColor: hoverColor(AppColors.plate),
            overlayColor: noHoverVeil,
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: buttonMin,
            shape: shape,
            foregroundColor: AppColors.text,
            backgroundBuilder: pressGive,
            foregroundBuilder: pressGiveForeground,
          ).copyWith(
            side: _sideWithFocus(const BorderSide(color: AppColors.line)),
            foregroundColor: _orHover(AppColors.text),
            overlayColor: noHoverVeil,
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style:
          TextButton.styleFrom(
            minimumSize: buttonMin,
            // Material's vertical 8 would make a one-line text button 36 tall.
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            backgroundBuilder: pressGive,
            foregroundBuilder: pressGiveForeground,
          ).copyWith(
            side: _sideWithFocus(null),
            foregroundColor: hoverColor(AppColors.plate),
            overlayColor: noHoverVeil,
          ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        backgroundBuilder: pressGive,
        foregroundBuilder: pressGiveForeground,
        side: _sideWithFocus(null),
        foregroundColor: hoverColor(AppColors.textMuted),
        overlayColor: noHoverVeil,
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

final _phoneTheme = buildAppTheme(phone: true);

/// For `MaterialApp.builder`: in the phone layout, buttons take the phone
/// theme so every one is a full touch target. Dialogs and menus follow,
/// as they sit under the builder.
Widget appThemeBuilder(BuildContext context, Widget? child) {
  final body = child ?? const SizedBox.shrink();
  if (!AppBreakpoints.isCompact(context)) return body;
  return Theme(data: _phoneTheme, child: body);
}
