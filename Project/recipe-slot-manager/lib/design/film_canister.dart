import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';

/// A recipe's colour on a film canister: the one picked for it (P1), else
/// its film simulation's (design/README "필름 색"). Null for an empty slot.
Color? filmColor(Recipe? recipe) {
  if (recipe == null) return null;
  if (recipe.color case final c?) return Color(0xFF000000 | c);
  return filmDefaultColor(recipe.values);
}

/// The film simulation's colour for [values], before any picked colour.
Color filmDefaultColor(Map<String, double> values) {
  final code = values['filmSimulation']?.toInt();
  return _filmColors[code] ?? FilmCanister.unknownFilm;
}

/// Film simulation code → colour. Black and white films are greys.
const _filmColors = <int, Color>{
  0x01: Color(0xFF3F6FA8), // PROVIA/STANDARD
  0x02: Color(0xFFC8553D), // Velvia/VIVID
  0x03: Color(0xFFB85C7A), // ASTIA/SOFT
  0x0B: Color(0xFF7A8C8E), // CLASSIC CHROME
  0x14: Color(0xFF5C8F6E), // REALA ACE
  0x04: Color(0xFFC98F6B), // PRO Neg. Hi
  0x05: Color(0xFFB9A58A), // PRO Neg. Std
  0x11: Color(0xFF8C9A4B), // CLASSIC Neg.
  0x13: Color(0xFFD98A3A), // NOSTALGIC Neg.
  0x10: Color(0xFF3E8A8A), // ETERNA/CINEMA
  0x12: Color(0xFF6E7780), // ETERNA BLEACH BYPASS
  0x0C: Color(0xFFB4B4B4), // ACROS
  0x0D: Color(0xFFB4B4B4),
  0x0E: Color(0xFFB4B4B4),
  0x0F: Color(0xFFB4B4B4),
  0x06: Color(0xFF8A8A8A), // MONOCHROME
  0x07: Color(0xFF8A8A8A),
  0x08: Color(0xFF8A8A8A),
  0x09: Color(0xFF8A8A8A),
  0x0A: Color(0xFFA07850), // SEPIA
};

/// A loadout drawn as a flat film canister (FilmStudio S1 · T1 · C1): silver
/// caps, a dark body, the filled-slot count and C1–C7 as seven cells in their
/// recipes' colours. Picking it lights the cap lamp and the red edge (A2).
class FilmCanister extends StatefulWidget {
  const FilmCanister({
    super.key,
    required this.colors,
    this.selected = false,
    this.width = 120,
    this.showCount = true,
  }) : assert(colors.length == 7);

  /// C1–C7; null is an empty slot.
  final List<Color?> colors;
  final bool selected;
  final double width;

  /// The big filled-slot count. Off for the small canister in a phone row.
  final bool showCount;

  /// A recipe without a film simulation.
  static const unknownFilm = Color(0xFF8F8B85);

  /// Height for [width].
  static double heightFor(double width) => width * 1.4;

  /// Lamp pop and glow (A2): the lamp is on by 160ms of it.
  static const lightUp = Duration(milliseconds: 320);

  @override
  State<FilmCanister> createState() => _FilmCanisterState();
}

class _FilmCanisterState extends State<FilmCanister>
    with SingleTickerProviderStateMixin {
  late final _on = AnimationController(
    vsync: this,
    duration: FilmCanister.lightUp,
    value: widget.selected ? 1 : 0,
  );

  @override
  void didUpdateWidget(FilmCanister old) {
    super.didUpdateWidget(old);
    if (widget.selected == old.selected) return;
    if (widget.selected && !AppMotion.reduced(context)) {
      _on.forward(from: 0);
    } else {
      // Going off is quieter than coming on: at once.
      _on.value = widget.selected ? 1 : 0;
    }
  }

  @override
  void dispose() {
    _on.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filled = widget.colors.where((c) => c != null).length;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _on,
        builder: (context, _) => CustomPaint(
          size: Size(widget.width, FilmCanister.heightFor(widget.width)),
          painter: _CanisterPainter(
            colors: widget.colors,
            count: widget.showCount ? filled : null,
            on: _on.value,
          ),
        ),
      ),
    );
  }
}

class _CanisterPainter extends CustomPainter {
  _CanisterPainter({
    required this.colors,
    required this.count,
    required this.on,
  });

  final List<Color?> colors;
  final int? count;

  /// 0 off … 1 picked, through the light-up.
  final double on;

  static const _cellGap = 1.2;
  static const _cellWidth = (60 - _cellGap * 6) / 7;

  /// Filled cells get a light edge so dark recipe colours still stand out
  /// from the body (3:1 or more, FilmColors board).
  static const _cellEdge = AppColors.textDim;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 100 × 140 grid, the FilmStudio board's viewBox.
    canvas.scale(size.width / 100);
    final fill = Paint();
    RRect round(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

    canvas.drawRRect(round(40, 2, 20, 9, 2), fill..color = AppColors.textMuted);
    canvas.drawRRect(
      round(10, 10, 80, 11, 3.5),
      fill..color = AppColors.plateShade,
    );
    const body = Rect.fromLTWH(14, 21, 72, 102);
    canvas.drawRect(body, fill..color = AppColors.line);
    canvas.drawRect(
      const Rect.fromLTWH(86, 44, 4, 56),
      fill..color = AppColors.background,
    );
    canvas.drawRRect(round(90, 52, 7, 20, 2), fill..color = AppColors.faint);
    canvas.drawRRect(
      round(10, 123, 80, 11, 3.5),
      fill..color = AppColors.plateShade,
    );

    if (count case final n?) _paintCount(canvas, n);

    final stroke = Paint()..style = PaintingStyle.stroke;
    // Without the count (a small canister) the cells fill the body so their
    // colours still read.
    final (top, tall) = count == null ? (56.0, 40.0) : (90.0, 12.0);
    for (var k = 0; k < 7; k++) {
      final cell = round(
        20 + k * (_cellWidth + _cellGap),
        top,
        _cellWidth,
        tall,
        1,
      );
      if (colors[k] case final color?) {
        canvas.drawRRect(cell, fill..color = color);
        canvas.drawRRect(
          cell,
          stroke
            ..color = _cellEdge
            ..strokeWidth = 0.8,
        );
      } else {
        canvas.drawRRect(
          cell.deflate(0.5),
          stroke
            ..color = AppColors.faint
            ..strokeWidth = 1,
        );
      }
    }

    if (on <= 0) return;
    // Red edge by 120ms, lamp by 160ms, then the glow fades out (A2).
    final edge = (on / 0.375).clamp(0.0, 1.0);
    canvas.drawRect(
      body,
      stroke
        ..color = AppColors.accent.withValues(alpha: edge)
        ..strokeWidth = 2,
    );
    // The lamp pops a little past its size and settles (the dot pop curve);
    // the glow brightens for the first third, then spreads and fades.
    final lit = (on / 0.5).clamp(0.0, 1.0);
    final pop = AppMotion.spring.transform(lit);
    final glow = on < 0.35 ? on / 0.35 : 1 - (on - 0.35) / 0.65;
    // Small canisters (a phone row) would shrink both below a pixel or two:
    // keep the lamp 2px and the glow about 9px on screen at least.
    final unit = size.width / 100;
    final lampR = math.max(2.4, 2 / unit);
    final glowR = math.max(10.4, 9 / unit);
    const lampAt = Offset(78, 15.5);
    if (on < 1) {
      canvas.drawCircle(
        lampAt,
        glowR * (0.3 + 0.7 * AppMotion.ease.transform(on)),
        fill..color = AppColors.accent.withValues(alpha: 0.55 * glow),
      );
    }
    canvas.drawCircle(
      lampAt,
      lampR * (0.6 + 0.4 * pop),
      fill..color = AppColors.accent.withValues(alpha: lit),
    );
  }

  void _paintCount(Canvas canvas, int n) {
    final text = TextPainter(
      text: TextSpan(
        style: const TextStyle(
          fontFamily: AppType.dialFamily,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        children: [
          TextSpan(text: '$n', style: const TextStyle(fontSize: 34)),
          const TextSpan(
            text: '/7',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    text.paint(canvas, Offset(22, 74 - baseline));
    text.dispose();
  }

  @override
  bool shouldRepaint(_CanisterPainter old) =>
      old.on != on || old.count != count || !_sameColors(old.colors, colors);

  static bool _sameColors(List<Color?> a, List<Color?> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Focus on one item among many (A4): the picked one comes forward a little,
/// the others step back, fade and go soft. With [fadeOnly] (rows of text,
/// which should stay sharp and aligned) the others only fade. 300ms; with
/// reduce motion only the fade, at once.
class FocusDim extends StatelessWidget {
  const FocusDim({
    super.key,
    required this.state,
    this.fadeOnly = false,
    required this.child,
  });

  final FocusDimState state;

  final bool fadeOnly;
  final Widget child;

  static const duration = AppMotion.move;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final target = switch (state) {
      FocusDimState.none => 0.0,
      FocusDimState.focused => -1.0,
      FocusDimState.dimmed => 1.0,
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(end: target),
      duration: reduced ? Duration.zero : duration,
      curve: AppMotion.ease,
      child: child,
      builder: (context, t, child) {
        // t < 0 comes forward, t > 0 steps back.
        final back = t.clamp(0.0, 1.0);
        Widget out = Opacity(opacity: 1 - 0.55 * back, child: child);
        if (reduced || fadeOnly) return out;
        out = Transform.scale(scale: 1 - 0.03 * t, child: out);
        if (back > 0.01) {
          out = ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 2 * back, sigmaY: 2 * back),
            child: out,
          );
        }
        return out;
      },
    );
  }
}

enum FocusDimState { none, focused, dimmed }
