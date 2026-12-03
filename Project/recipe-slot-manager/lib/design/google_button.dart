import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Google's dark "Sign in with Google" button, built from Google's branding
/// rules (https://developers.google.com/identity/branding-guidelines): the
/// official colour G unchanged on Google's dark fill, stroke and text.
/// These colours are the one exception to the app tokens
/// (`assets/google/README.md`).
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Google's dark theme.
  static const fill = Color(0xFF131314);
  static const stroke = Color(0xFF8E918F);
  static const text = Color(0xFFE3E3E3);

  /// The G as Google sizes it on its 40px button.
  static const logo = 20.0;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(AppControl.touchMin),
      backgroundColor: fill,
      disabledBackgroundColor: fill,
      foregroundColor: text,
      disabledForegroundColor: text.withValues(alpha: .38),
      side: const BorderSide(color: stroke),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      // The app's own font (Google Sans is not bundled), Google's 14/20 medium.
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      // Google: 10px between the G and the text.
      spacing: 10,
      children: [
        Opacity(
          opacity: onPressed == null ? .38 : 1,
          child: Image.asset(
            'assets/google/google_g.png',
            width: logo,
            height: logo,
            excludeFromSemantics: true,
          ),
        ),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}
