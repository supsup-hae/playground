import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// The recipe colour dot beside its name. Tapping it opens [RecipeColorPicker]:
/// beside the dot on wide windows, rising from the bottom on phones.
class RecipeColorDot extends StatelessWidget {
  const RecipeColorDot({
    super.key,
    required this.color,
    required this.fallback,
    required this.recipeName,
    required this.onChanged,
    this.preview = const [],
  });

  /// The picked colour (0xRRGGBB), or null for the film's [fallback].
  final int? color;
  final Color fallback;
  final String recipeName;
  final ValueChanged<int?> onChanged;

  /// C1–C7 colours of the sets holding this recipe, with this recipe's slots
  /// as null-for-now markers filled by the picked colour.
  final List<List<Color?> Function(Color)> preview;

  static const dotKey = ValueKey('recipe-color-dot');
  static const size = 20.0;

  Color get shown => color == null ? fallback : Color(0xFF000000 | color!);

  Future<void> _open(BuildContext context) async {
    final wide = MediaQuery.sizeOf(context).width >= AppBreakpoints.split;
    final picker = _LivePicker(
      fill: !wide,
      initial: color,
      fallback: fallback,
      recipeName: recipeName,
      preview: preview,
      onChanged: onChanged,
    );
    if (!wide) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        // Drags in the square and the bar pick colours; they must not
        // drag the sheet away.
        enableDrag: false,
        // Rises above the keyboard while the hex code is typed.
        builder: (context) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(child: picker),
        ),
      );
      return;
    }
    final box = context.findRenderObject()! as RenderBox;
    final at = box.localToGlobal(Offset.zero) & box.size;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '닫기',
      barrierColor: Colors.transparent,
      transitionDuration: AppMotion.of(context, AppMotion.fade),
      pageBuilder: (context, _, _) {
        final screen = MediaQuery.sizeOf(context);
        // Under the dot, so the name beside it stays in view.
        // A short or narrow window keeps the start edge rather than
        // clamping to a bound below its minimum.
        double fit(double at, double room, double size) => at.clamp(
          AppSpacing.lg,
          math.max(AppSpacing.lg, room - size - AppSpacing.lg),
        );
        final left = fit(at.left, screen.width, RecipeColorPicker.width);
        final top = fit(
          at.bottom + AppSpacing.sm,
          screen.height,
          RecipeColorPicker.height,
        );
        return Stack(
          children: [Positioned(left: left, top: top, child: picker)],
        );
      },
      transitionBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '대표 색',
    child: InkResponse(
      key: dotKey,
      onTap: () => _open(context),
      radius: size,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: shown,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.textDim, width: 1.5),
        ),
      ),
    ),
  );
}

/// Keeps the picker's own colour while it is open and passes each change on.
class _LivePicker extends StatefulWidget {
  const _LivePicker({
    required this.fill,
    required this.initial,
    required this.fallback,
    required this.recipeName,
    required this.preview,
    required this.onChanged,
  });

  final bool fill;
  final int? initial;
  final Color fallback;
  final String recipeName;
  final List<List<Color?> Function(Color)> preview;
  final ValueChanged<int?> onChanged;

  @override
  State<_LivePicker> createState() => _LivePickerState();
}

class _LivePickerState extends State<_LivePicker> {
  late int? _color = widget.initial;

  @override
  Widget build(BuildContext context) => RecipeColorPicker(
    fill: widget.fill,
    color: _color,
    fallback: widget.fallback,
    recipeName: widget.recipeName,
    preview: widget.preview,
    onChanged: (color) {
      setState(() => _color = color);
      widget.onChanged(color);
    },
    onClose: () => Navigator.of(context).pop(),
  );
}

/// P1 colour picker plate: saturation and brightness in the square, hue in
/// the bar, the hex code, and 기본값 back to the film's colour. Under it the
/// sets holding the recipe show how the colour reads on their canisters.
class RecipeColorPicker extends StatefulWidget {
  const RecipeColorPicker({
    super.key,
    required this.color,
    required this.fallback,
    required this.recipeName,
    required this.onChanged,
    this.onClose,
    this.preview = const [],
    this.fill = false,
  });

  /// Takes the full width (a phone's bottom sheet) instead of [width].
  final bool fill;
  final int? color;
  final Color fallback;
  final String recipeName;
  final ValueChanged<int?> onChanged;
  final VoidCallback? onClose;
  final List<List<Color?> Function(Color)> preview;

  static const width = 320.0;
  static const height = 420.0;
  static const squareKey = ValueKey('color-square');
  static const hueKey = ValueKey('color-hue');
  static const hexKey = ValueKey('color-hex');

  @override
  State<RecipeColorPicker> createState() => _RecipeColorPickerState();
}

class _RecipeColorPickerState extends State<RecipeColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(_shown);
  late final _hex = TextEditingController(text: _hexOf(_shown));

  Color get _shown => widget.color == null
      ? widget.fallback
      : Color(0xFF000000 | widget.color!);

  static String _hexOf(Color c) =>
      (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void didUpdateWidget(RecipeColorPicker old) {
    super.didUpdateWidget(old);
    if (old.color == widget.color) return;
    final hex = _hexOf(_shown);
    // Dragging keeps the hue even where the colour is grey or black.
    if (_hexOf(_hsv.toColor()) != hex) _hsv = HSVColor.fromColor(_shown);
    if (_hex.text.toUpperCase() != hex) _hex.text = hex;
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  static String _svText(HSVColor c) =>
      '진하기 ${(c.saturation * 100).round()} · 밝기 ${(c.value * 100).round()}';

  HSVColor get _brighter => _hsv.withValue((_hsv.value + 0.05).clamp(0.0, 1.0));
  HSVColor get _darker => _hsv.withValue((_hsv.value - 0.05).clamp(0.0, 1.0));
  HSVColor get _hueUp => _hsv.withHue((_hsv.hue + 10) % 360);
  HSVColor get _hueDown => _hsv.withHue((_hsv.hue + 350) % 360);

  void _set(HSVColor hsv) {
    setState(() => _hsv = hsv);
    widget.onChanged(hsv.toColor().toARGB32() & 0xFFFFFF);
  }

  void _square(Offset at, Size size) => _set(
    _hsv
        .withSaturation((at.dx / size.width).clamp(0.0, 1.0))
        .withValue((1 - at.dy / size.height).clamp(0.0, 1.0)),
  );

  void _hue(Offset at, Size size) =>
      _set(_hsv.withHue((at.dx / size.width).clamp(0.0, 1.0) * 360));

  @override
  Widget build(BuildContext context) {
    final pure = HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor();
    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: widget.fill ? double.infinity : RecipeColorPicker.width,
        clipBehavior: Clip.antiAlias,
        // Figma effect style Shadow/Popup, as on the save popup.
        decoration: AppDecor.panel.copyWith(
          color: AppColors.surfaceRaised,
          boxShadow: const [
            BoxShadow(
              color: Color(0xA6000000),
              blurRadius: 64,
              offset: Offset(0, 24),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: PlateCard.headHeight,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: const BoxDecoration(gradient: AppDecor.plate),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '대표 색 · ${widget.recipeName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppType.dialFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: AppColors.plateText,
                      ),
                    ),
                  ),
                  if (widget.onClose case final close?)
                    AppIconButton(
                      look: IconButtonLook.plate,
                      label: '닫기',
                      onPressed: close,
                      icon: const Icon(AppIcons.x, size: 16),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [
                  _Pad(
                    key: RecipeColorPicker.squareKey,
                    height: 160,
                    label: '진하기·밝기',
                    value: _svText(_hsv),
                    increasedValue: _svText(_brighter),
                    decreasedValue: _svText(_darker),
                    onIncrease: () => _set(_brighter),
                    onDecrease: () => _set(_darker),
                    onAt: _square,
                    thumb: Alignment(
                      _hsv.saturation * 2 - 1,
                      (1 - _hsv.value) * 2 - 1,
                    ),
                    thumbColor: _hsv.toColor(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [Colors.white, pure]),
                      ),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _Pad(
                    key: RecipeColorPicker.hueKey,
                    height: 12,
                    label: '색조',
                    value: '${_hsv.hue.round()}°',
                    increasedValue: '${_hueUp.hue.round()}°',
                    decreasedValue: '${_hueDown.hue.round()}°',
                    onIncrease: () => _set(_hueUp),
                    onDecrease: () => _set(_hueDown),
                    onAt: _hue,
                    thumb: Alignment(_hsv.hue / 180 - 1, 0),
                    thumbColor: pure,
                    radius: AppRadius.pill,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFFF0000),
                            Color(0xFFFFFF00),
                            Color(0xFF00FF00),
                            Color(0xFF00FFFF),
                            Color(0xFF0000FF),
                            Color(0xFFFF00FF),
                            Color(0xFFFF0000),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: _shown,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.textDim),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          key: RecipeColorPicker.hexKey,
                          controller: _hex,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp('[0-9A-Fa-f]'),
                            ),
                          ],
                          style: const TextStyle(
                            fontFamily: AppType.dialFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            counterText: '',
                            prefixText: '# ',
                          ),
                          onChanged: (text) {
                            if (text.length != 6) return;
                            final value = int.parse(text, radix: 16);
                            setState(
                              () => _hsv = HSVColor.fromColor(
                                Color(0xFF000000 | value),
                              ),
                            );
                            widget.onChanged(value);
                          },
                        ),
                      ),
                      OutlinedButton(
                        onPressed: widget.color == null
                            ? null
                            : () {
                                setState(
                                  () => _hsv = HSVColor.fromColor(
                                    widget.fallback,
                                  ),
                                );
                                widget.onChanged(null);
                              },
                        child: const Text('기본값'),
                      ),
                    ],
                  ),
                  if (widget.preview.isNotEmpty)
                    Row(
                      spacing: AppSpacing.sm,
                      children: [
                        const Text(
                          '이 색이 든 세트',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        for (final colors in widget.preview.take(5))
                          FilmCanister(
                            colors: colors(_shown),
                            width: 34,
                            showCount: false,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A gradient area picked by tap or drag, with a ringed thumb. Arrow keys
/// and screen readers step it through [onIncrease] and [onDecrease].
class _Pad extends StatelessWidget {
  const _Pad({
    super.key,
    required this.height,
    required this.label,
    required this.value,
    required this.increasedValue,
    required this.decreasedValue,
    required this.onIncrease,
    required this.onDecrease,
    required this.onAt,
    required this.thumb,
    required this.thumbColor,
    required this.child,
    this.radius = AppRadius.md,
  });

  final double height;
  final String label;
  final String value;
  final String increasedValue;
  final String decreasedValue;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final void Function(Offset at, Size size) onAt;
  final Alignment thumb;
  final Color thumbColor;
  final Widget child;
  final double radius;

  static const _thumb = 16.0;

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: label,
    value: value,
    increasedValue: increasedValue,
    decreasedValue: decreasedValue,
    onIncrease: onIncrease,
    onDecrease: onDecrease,
    child: Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        switch (event.logicalKey) {
          case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp:
            onIncrease();
          case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown:
            onDecrease();
          default:
            return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, height);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => onAt(d.localPosition, size),
            onPanUpdate: (d) => onAt(d.localPosition, size),
            child: SizedBox(
              height: height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: child,
                    ),
                  ),
                  Positioned(
                    left: (thumb.x + 1) / 2 * size.width - _thumb / 2,
                    top: (thumb.y + 1) / 2 * height - _thumb / 2,
                    child: IgnorePointer(
                      child: Container(
                        width: _thumb,
                        height: _thumb,
                        decoration: BoxDecoration(
                          color: thumbColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.accent, width: 2),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.plateHighlight,
                              spreadRadius: 1,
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
        },
      ),
    ),
  );
}
