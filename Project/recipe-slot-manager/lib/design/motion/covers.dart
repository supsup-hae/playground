import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

// Covers: things that come up over the screen for a moment (a confirm, a
// menu, a sheet) and leave the screen under them where it was. They come in
// over [AppMotion.coverIn] and leave in the quicker [AppMotion.coverOut].

/// Shows a dialog the way the rest of the app moves. In a wide window it
/// grows a little into place in the middle; on a phone it rises from the
/// bottom edge, near the thumb, and can be pulled down to close (it then
/// returns null, like a tap outside). Use this instead of [showDialog].
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final phone = AppBreakpoints.isCompact(context);
  return Navigator.of(context).push(
    _CoverRoute<T>(
      reduced: AppMotion.reduced(context),
      phone: phone,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      pageBuilder: (context, _, _) => SafeArea(
        child: phone
            ? _BottomSheetDialog(builder: builder)
            : Builder(builder: builder),
      ),
    ),
  );
}

/// A bottom sheet that comes and goes in the cover lengths.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  sheetAnimationStyle: coverAnimation(context),
  builder: builder,
);

/// For a [PopupMenuButton]'s `popUpAnimationStyle`: the menu unfolds from
/// the corner of the button that opened it in the cover lengths.
AnimationStyle coverAnimation(BuildContext context) => AnimationStyle(
  duration: AppMotion.change(context, AppMotion.coverIn),
  reverseDuration: AppMotion.coverOut,
  curve: AppMotion.ease,
);

class _CoverRoute<T> extends RawDialogRoute<T> {
  _CoverRoute({
    required this.reduced,
    required this.phone,
    required super.pageBuilder,
    required super.barrierLabel,
  }) : super(
         barrierDismissible: true,
         barrierColor: const Color(0x80000000),
         transitionDuration: reduced ? AppMotion.fade : AppMotion.coverIn,
         transitionBuilder: (context, animation, _, child) =>
             _coverTransition(animation, child, reduced: reduced, phone: phone),
       );

  final bool reduced;
  final bool phone;

  @override
  Duration get reverseTransitionDuration => AppMotion.coverOut;
}

/// Phones rise from below and go back down; wide windows grow a little in
/// the middle and leave by fading. With reduce motion it is a plain
/// dissolve.
Widget _coverTransition(
  Animation<double> animation,
  Widget child, {
  required bool reduced,
  required bool phone,
}) {
  final eased = CurvedAnimation(parent: animation, curve: AppMotion.ease);
  if (reduced || (!phone && animation.status == AnimationStatus.reverse)) {
    return FadeTransition(opacity: animation, child: child);
  }
  return FadeTransition(
    opacity: eased,
    child: phone
        ? SlideTransition(
            position: Tween(
              begin: const Offset(0, _riseFrom),
              end: Offset.zero,
            ).animate(eased),
            child: child,
          )
        : ScaleTransition(
            scale: Tween(begin: AppMotion.dialogScale, end: 1.0).animate(eased),
            child: child,
          ),
  );
}

/// How far below its place (a share of the screen) a phone dialog starts.
const _riseFrom = 0.25;

/// A dialog moved to the bottom edge, which follows a finger pulling it
/// down and closes past [_closeAt] or on a quick flick.
class _BottomSheetDialog extends StatefulWidget {
  const _BottomSheetDialog({required this.builder});

  final WidgetBuilder builder;

  static const _closeAt = 80.0;
  static const _flick = 700.0;

  @override
  State<_BottomSheetDialog> createState() => _BottomSheetDialogState();
}

class _BottomSheetDialogState extends State<_BottomSheetDialog> {
  var _pulled = 0.0;

  void _end(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (_pulled > _BottomSheetDialog._closeAt ||
        speed > _BottomSheetDialog._flick) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _pulled = 0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (d) =>
          setState(() => _pulled = (_pulled + d.delta.dy).clamp(0, 600)),
      onVerticalDragEnd: _end,
      // A pull the system took over springs back like one let go.
      onVerticalDragCancel: () => setState(() => _pulled = 0),
      child: AnimatedSlide(
        // Follows the finger at once; springs back on the ease when let go.
        duration: _pulled == 0
            ? AppMotion.of(context, AppMotion.move)
            : Duration.zero,
        curve: AppMotion.ease,
        offset: Offset(0, _pulled / MediaQuery.sizeOf(context).height),
        child: Theme(
          data: theme.copyWith(
            // Edge to edge like a sheet, whatever the title's length.
            dialogTheme: theme.dialogTheme.copyWith(
              alignment: Alignment.bottomCenter,
              insetPadding: const EdgeInsets.all(AppSpacing.sm),
              constraints: BoxConstraints(
                minWidth: MediaQuery.sizeOf(context).width - 2 * AppSpacing.sm,
              ),
            ),
          ),
          child: Builder(builder: widget.builder),
        ),
      ),
    );
  }
}
