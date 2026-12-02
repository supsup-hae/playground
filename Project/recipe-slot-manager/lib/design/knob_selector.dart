import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// One of a fixed set of choices, like a camera mode dial (Figma "Option").
/// The options sit in one dark frame. Horizontal rows each fill the frame's
/// width; [Axis.vertical] stacks full-width rows (the WB mode list). Tap or use
/// the arrow keys to move; changes are reported with [onChanged].
class KnobSelector<T> extends StatefulWidget {
  const KnobSelector({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.showLabel = true,
    this.axis = Axis.horizontal,
    this.equalWidths = false,
    this.grid = false,
    this.enabled = true,
    this.fill = true,
    this.onUnpick,
    this.scroll = false,
    this.rowHeight,
  });

  /// The options' frame. Tests measure it.
  static const frameKey = ValueKey('knob-selector-frame');

  final String label;

  /// (value, shown name) pairs.
  final List<(T, String)> options;

  /// The picked value. Null or a value not in [options] picks nothing.
  final T? value;
  final ValueChanged<T> onChanged;

  /// Called when the picked option is tapped again; it then picks nothing
  /// (a recipe's field goes back to the camera's value). Null keeps it.
  final VoidCallback? onUnpick;

  /// Shows [label] above the frame. Value plates already name the field.
  final bool showLabel;
  final Axis axis;

  /// Every option in a row gets the same width (the Color/B&W toggle).
  final bool equalWidths;

  /// Every option gets the same width in columns that line up from row to
  /// row, as many columns as the widest option allows (film simulations on
  /// a wide window).
  final bool grid;

  /// Rows fill the available width. When false the frame hugs its options
  /// (the photos view switch next to other buttons).
  final bool fill;

  /// When false the options are faint and cannot be picked (FL 1–3 when the
  /// white balance is not fluorescent).
  final bool enabled;

  /// [Axis.vertical] only: the frame takes the height it is given and the
  /// rows scroll inside it, the last edge fading to show there is more (the
  /// WB mode list matched to TONE's height). The picked row is kept in
  /// view.
  final bool scroll;

  /// [Axis.vertical] only: the rows' height instead of the usual (30, or a
  /// full touch target in the phone layout).
  final double? rowHeight;

  @override
  State<KnobSelector<T>> createState() => _KnobSelectorState<T>();
}

class _KnobSelectorState<T> extends State<KnobSelector<T>> {
  final _focus = FocusNode();
  final _scroll = ScrollController();

  double _rowHeight(BuildContext context) =>
      widget.rowHeight ?? AppBreakpoints.tapHeight(context, 30);

  /// Scrolls so the picked row is in view (scroll mode).
  void _keepPickedInView() {
    if (!widget.scroll) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final index = widget.options.indexWhere((o) => o.$1 == widget.value);
      if (index < 0) return;
      final row = _rowHeight(context) + _gap;
      final top = index * row;
      final view = _scroll.position.viewportDimension;
      final at = _scroll.offset;
      final to = top < at
          ? top
          : top + row > at + view
          ? top + row - view
          : null;
      if (to == null) return;
      final target = to.clamp(0.0, _scroll.position.maxScrollExtent);
      if (AppMotion.reduced(context)) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(
          target,
          duration: AppMotion.move,
          curve: AppMotion.ease,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _keepPickedInView();
  }

  @override
  void didUpdateWidget(KnobSelector<T> old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _keepPickedInView();
  }

  static const _gap = 2.0;
  static const _inset = 2.0;

  /// Option text: one step larger in the phone layout, where an option is a
  /// full touch target tall.
  static TextStyle _textStyleOf(BuildContext context) => TextStyle(
    fontSize: AppBreakpoints.isCompact(context) ? 14 : 12,
    fontWeight: FontWeight.w700,
  );

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _select(T value) {
    if (value != widget.value) widget.onChanged(value);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final index = widget.options.indexWhere((o) => o.$1 == widget.value);
    final vertical = widget.axis == Axis.vertical;
    final next = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight when !vertical => index + 1,
      LogicalKeyboardKey.arrowLeft when !vertical => index - 1,
      LogicalKeyboardKey.arrowDown when vertical => index + 1,
      LogicalKeyboardKey.arrowUp when vertical => index - 1,
      _ => null,
    };
    // Past either end the key is left to move focus on.
    if (next == null ||
        !widget.enabled ||
        next < 0 ||
        next >= widget.options.length) {
      return KeyEventResult.ignored;
    }
    _select(widget.options[next].$1);
    return KeyEventResult.handled;
  }

  Widget _option(T value, String name, {required bool vertical}) => _Segment(
    name: name,
    style: _textStyleOf(context),
    selected: value == widget.value,
    enabled: widget.enabled,
    vertical: vertical,
    height: vertical ? _rowHeight(context) : null,
    onTap: () {
      _focus.requestFocus();
      final unpick = widget.onUnpick;
      if (value == widget.value && unpick != null) {
        unpick();
      } else {
        _select(value);
      }
    },
  );

  static double _measure(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Packs the options into rows that fit [width], then widens each row's
  /// options by the same amount so the row fills the frame.
  Widget _rows(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    // Measure in the font the options are drawn in.
    final style = DefaultTextStyle.of(context).style
        .merge(_textStyleOf(context));
    final basis = [
      for (final (_, name) in widget.options)
        _measure(name, style, scaler) + AppSpacing.md * 2 + 1,
    ];
    if (widget.grid) return _grid(basis, width);
    final rows = <List<int>>[[]];
    var used = 0.0;
    for (var i = 0; i < basis.length; i++) {
      final need = basis[i] + (rows.last.isEmpty ? 0 : _gap);
      if (rows.last.isNotEmpty && used + need > width) {
        rows.add([]);
        used = 0;
      }
      used += rows.last.isEmpty ? basis[i] : basis[i] + _gap;
      rows.last.add(i);
    }
    return Column(
      spacing: _gap,
      children: [for (final row in rows) _row(row, basis, width)],
    );
  }

  Widget _grid(List<double> basis, double width) {
    final widest = basis.fold(0.0, math.max);
    final columns = math.max(
      1,
      math.min(basis.length, ((width + _gap) / (widest + _gap)).floor()),
    );
    final cell = (width - _gap * (columns - 1)) / columns;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _gap,
      children: [
        for (var start = 0; start < basis.length; start += columns)
          Row(
            spacing: _gap,
            children: [
              for (
                var i = start;
                i < math.min(start + columns, basis.length);
                i++
              )
                SizedBox(
                  width: cell,
                  child: _option(
                    widget.options[i].$1,
                    widget.options[i].$2,
                    vertical: false,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _row(List<int> row, List<double> basis, double width) {
    final gaps = _gap * (row.length - 1);
    final room = width - gaps;
    final extra = widget.fill
        ? (room - row.fold(0.0, (sum, i) => sum + basis[i])) / row.length
        : 0.0;
    return Row(
      mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
      spacing: _gap,
      children: [
        for (final i in row)
          SizedBox(
            width: widget.equalWidths ? room / row.length : basis[i] + extra,
            child: _option(
              widget.options[i].$1,
              widget.options[i].$2,
              vertical: false,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.axis == Axis.vertical;
    return Column(
      crossAxisAlignment: widget.fill
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      mainAxisSize: widget.scroll ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (widget.showLabel) ...[
          Text(widget.label.toUpperCase(), style: AppType.label),
          const SizedBox(height: AppSpacing.xs),
        ],
        _expandIfScrolling(
          Focus(
            focusNode: _focus,
            includeSemantics: false,
            onKeyEvent: _onKey,
            // Names the group for screen readers, also when the label is hidden.
            child: Semantics(
              container: true,
              label: widget.label,
              child: Container(
                key: KnobSelector.frameKey,
                padding: const EdgeInsets.all(_inset),
                decoration: AppDecor.well,
                child: vertical
                    ? _verticalList()
                    : LayoutBuilder(
                        builder: (context, constraints) =>
                            _rows(context, constraints.maxWidth),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _expandIfScrolling(Widget frame) =>
      widget.scroll ? Expanded(child: frame) : frame;

  Widget _verticalList() {
    final rows = Column(
      spacing: _gap,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (value, name) in widget.options)
          _option(value, name, vertical: true),
      ],
    );
    if (!widget.scroll) return rows;
    // The last 24px fade out, so a cut-off row reads as "more below".
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Colors.black, Colors.black, Colors.transparent],
        stops: [0, ((bounds.height - 24) / bounds.height).clamp(0.0, 1.0), 1],
      ).createShader(bounds),
      child: SingleChildScrollView(controller: _scroll, child: rows),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.name,
    required this.style,
    required this.selected,
    required this.enabled,
    required this.vertical,
    required this.onTap,
    this.height,
  });

  /// Overrides the row height (vertical lists).
  final double? height;

  final String name;
  final TextStyle style;
  final bool selected;
  final bool enabled;
  final bool vertical;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (selected) {
      color = AppColors.onChip;
    } else if (enabled) {
      color = AppColors.textMuted;
    } else {
      color = AppColors.faint;
    }
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: selected,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        // The chip fades in on the picked option and out of the old one.
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fade),
          curve: AppMotion.ease,
          height:
              height ?? AppBreakpoints.tapHeight(context, vertical ? 30 : 34),
          alignment: vertical ? Alignment.centerLeft : Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          // The picked option is a dark red chip with white text (6:1).
          decoration: BoxDecoration(
            color: selected
                ? AppColors.chip
                : AppColors.chip.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: AnimatedDefaultTextStyle(
            duration: AppMotion.of(context, AppMotion.fade),
            curve: AppMotion.ease,
            style: DefaultTextStyle.of(context).style
                .merge(style)
                .copyWith(color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: Text(name),
          ),
        ),
      ),
    );
  }
}
