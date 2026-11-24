import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Turning between tabs, the turn of a dial: the screen swings along a wide
/// arc whose centre is far below it, as if it sat on the rim of a large
/// dial, and fades as it goes. Transform and opacity only.
///
/// [turn] runs 0→1. [toward] is +1 when the new screen lies to the right (a
/// later tab) and −1 to the left. With [entering] the child is the screen
/// coming in; otherwise the one going out. With reduce motion it only
/// dissolves.
///
/// The screen's head does not turn: wrap it in [StillChrome] and it stays
/// where it is while its words change in place.
class ScreenTurn extends StatefulWidget {
  const ScreenTurn({
    super.key,
    required this.turn,
    required this.toward,
    required this.entering,
    required this.child,
  });

  final Animation<double> turn;
  final int toward;
  final bool entering;
  final Widget child;

  /// How far a screen swings, and how far below the screen the centre of
  /// that dial is.
  static const sweep = 5 * math.pi / 180;
  static const pivot = 1600.0;

  @override
  State<ScreenTurn> createState() => _ScreenTurnState();
}

class _ScreenTurnState extends State<ScreenTurn> {
  /// The screen as laid out, before it is turned. [StillChrome] measures
  /// from it.
  final _anchor = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final frame = _TurnFrame(
      turn: widget.turn,
      toward: widget.toward,
      entering: widget.entering,
      still: AppMotion.reduced(context),
      anchor: _anchor,
    );
    return _TurnScope(
      frame: frame,
      child: AnimatedBuilder(
        animation: widget.turn,
        child: KeyedSubtree(key: _anchor, child: widget.child),
        builder: (context, child) => Opacity(
          opacity: frame.opacity,
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..translateByDouble(0, ScreenTurn.pivot, 0, 1)
              ..rotateZ(frame.angle)
              ..translateByDouble(0, -ScreenTurn.pivot, 0, 1),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Where a turning screen is at the moment.
@immutable
class _TurnFrame {
  const _TurnFrame({
    required this.turn,
    required this.toward,
    required this.entering,
    required this.still,
    required this.anchor,
  });

  final Animation<double> turn;
  final int toward;
  final bool entering;
  final bool still;
  final GlobalKey anchor;

  double get _t => AppMotion.ease.transform(turn.value.clamp(0.0, 1.0));

  /// The one going out is gone by the half turn; the one coming in is fully
  /// there by then, so the two never read as a double image. With reduce
  /// motion the two simply dissolve.
  double get opacity {
    if (still) {
      final t = turn.value.clamp(0.0, 1.0);
      return entering ? t : 1 - t;
    }
    final t = _t;
    return entering ? (t * 2).clamp(0.0, 1.0) : (1 - t * 2).clamp(0.0, 1.0);
  }

  double get angle =>
      still ? 0 : toward * ScreenTurn.sweep * (entering ? 1 - _t : -_t);

  /// The new head's words come up into place, like [RollSwitcher].
  double get rise => entering && !still ? AppMotion.rise * (1 - _t) : 0;
}

class _TurnScope extends InheritedWidget {
  const _TurnScope({required this.frame, required super.child});

  final _TurnFrame frame;

  static _TurnFrame? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TurnScope>()?.frame;

  @override
  bool updateShouldNotify(_TurnScope old) =>
      old.frame.turn != frame.turn ||
      old.frame.toward != frame.toward ||
      old.frame.entering != frame.entering ||
      old.frame.still != frame.still;
}

/// A screen's head (title, actions): it stays where it is while the screen
/// under it turns ([ScreenTurn]), and only fades, so the words change in
/// place. Outside a turn it is just [child].
class StillChrome extends SingleChildRenderObjectWidget {
  const StillChrome({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderStillChrome(_TurnScope.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderStillChrome).frame = _TurnScope.maybeOf(context);
}

/// Paints its child turned back by the screen's angle about the same
/// centre, so the two turns cancel out.
class _RenderStillChrome extends RenderProxyBox {
  _RenderStillChrome(this._frame);

  _TurnFrame? _frame;
  set frame(_TurnFrame? value) {
    if (attached) _frame?.turn.removeListener(markNeedsPaint);
    _frame = value;
    if (attached) _frame?.turn.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _frame?.turn.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _frame?.turn.removeListener(markNeedsPaint);
    super.detach();
  }

  Matrix4? _counterTurn() {
    final frame = _frame;
    if (frame == null || (frame.angle == 0 && frame.rise == 0)) return null;
    final anchor = frame.anchor.currentContext?.findRenderObject();
    if (anchor is! RenderBox || !anchor.attached || !anchor.hasSize) {
      return null;
    }
    // The dial's centre, in this box's own coordinates before the turn.
    final at = localToGlobal(Offset.zero, ancestor: anchor);
    final centre =
        Offset(anchor.size.width / 2, anchor.size.height + ScreenTurn.pivot) -
        at;
    return Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..rotateZ(-frame.angle)
      ..translateByDouble(-centre.dx, -centre.dy + frame.rise, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final counter = _counterTurn();
    if (counter == null) {
      layer = null;
      context.paintChild(child, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      counter,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer is TransformLayer ? layer! as TransformLayer : null,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_counterTurn() case final counter?) transform.multiply(counter);
  }

  // The size check must see the point turned back too, or a press near the
  // edge of a still head misses during a turn.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final counter = _counterTurn();
    if (counter == null) return super.hitTest(result, position: position);
    return result.addWithPaintTransform(
      transform: counter,
      position: position,
      hitTest: (result, position) {
        if (!size.contains(position)) return false;
        if (!hitTestChildren(result, position: position)) return false;
        result.add(BoxHitTestEntry(this, position));
        return true;
      },
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    // [hitTest] has already turned [position] back.
    return super.hitTestChildren(result, position: position);
  }
}
