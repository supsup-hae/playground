import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

// Covers: things that come up over the screen for a moment (a confirm, a
// menu, a sheet) and leave the screen under them where it was. They come in
// over [AppMotion.coverIn] and leave in the quicker [AppMotion.coverOut].

/// Shows a dialog the way the rest of the app moves: on every screen it is
/// a card in the middle, like the save popup ([SavePopup]), that grows in a
/// little from 0.9 and fades away. Use this instead of [showDialog].
/// [barrierDismissible] false keeps it open until it closes itself.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return Navigator.of(context).push(
    _CoverRoute<T>(
      reduced: AppMotion.reduced(context),
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      pageBuilder: (context, _, _) =>
          SafeArea(child: Builder(builder: builder)),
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
    required super.pageBuilder,
    required super.barrierLabel,
    required super.barrierDismissible,
  }) : super(
         barrierColor: AppColors.scrim,
         transitionDuration: reduced ? AppMotion.fade : AppMotion.coverIn,
         transitionBuilder: (context, animation, _, child) =>
             _coverTransition(animation, child, reduced: reduced),
       );

  final bool reduced;

  @override
  Duration get reverseTransitionDuration => AppMotion.coverOut;
}

/// Grows a little into place in the middle and leaves by fading. With
/// reduce motion it is a plain dissolve.
Widget _coverTransition(
  Animation<double> animation,
  Widget child, {
  required bool reduced,
}) {
  if (reduced || animation.status == AnimationStatus.reverse) {
    return FadeTransition(opacity: animation, child: child);
  }
  return FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: AppMotion.ease),
    child: ScaleTransition(
      scale: Tween(
        begin: AppMotion.dialogScale,
        end: 1.0,
      ).animate(CurvedAnimation(parent: animation, curve: AppMotion.spring)),
      child: child,
    ),
  );
}
