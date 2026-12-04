import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Something a screen has ready to save, offered on the shutter above the
/// bottom bar.
@immutable
class SaveOffer {
  const SaveOffer({
    required this.label,
    this.onSave,
    this.busy = false,
    this.saved,
  });

  /// What pressing saves (`C3에 저장`).
  final String label;

  /// Null while it cannot be saved right now.
  final VoidCallback? onSave;

  /// The save is running.
  final bool busy;

  /// What was saved, shown under the full shutter once the save is done
  /// (`C3 · Night`). `저장함` when null.
  final String? saved;

  bool _looksLike(SaveOffer? other) =>
      other != null &&
      other.label == label &&
      other.busy == busy &&
      other.saved == saved &&
      (other.onSave == null) == (onSave == null);
}

/// Holds one screen's [SaveOffer]. The shell shows the one of the screen in
/// front.
class ShutterSlot extends ChangeNotifier {
  SaveOffer? _offer;

  SaveOffer? get offer => _offer;

  set offer(SaveOffer? value) {
    final same = value == null ? _offer == null : value._looksLike(_offer);
    // The callback is always replaced, so it never goes stale.
    _offer = value;
    if (!same) notifyListeners();
  }

  /// The save running now failed: its offer goes without showing as saved.
  void fail() {
    _failed = true;
    offer = null;
    _failed = false;
  }

  var _failed = false;
}

/// Gives the screens below it a [ShutterSlot] to offer saves on.
class ShutterScope extends InheritedWidget {
  const ShutterScope({super.key, required this.slot, required super.child});

  final ShutterSlot slot;

  static ShutterSlot? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ShutterScope>()?.slot;

  @override
  bool updateShouldNotify(ShutterScope old) => old.slot != slot;
}

/// Offers [offer] on the nearest [ShutterScope] while it is on screen. Does
/// nothing without one (a pushed page, a test).
class SaveOfferer extends StatefulWidget {
  const SaveOfferer({super.key, required this.offer, required this.child});

  final SaveOffer? offer;
  final Widget child;

  @override
  State<SaveOfferer> createState() => _SaveOffererState();
}

class _SaveOffererState extends State<SaveOfferer> {
  ShutterSlot? _slot;

  /// The offer this one last put on the slot.
  SaveOffer? _mine;

  // Set after the frame: the bar listening may be mid-build.
  void _offer() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _slot?.offer = _mine = widget.offer;
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _slot = ShutterScope.maybeOf(context);
    _offer();
  }

  @override
  void didUpdateWidget(SaveOfferer old) {
    super.didUpdateWidget(old);
    _offer();
  }

  @override
  void dispose() {
    final slot = _slot;
    final mine = _mine;
    // A screen that took its place in the same frame keeps its own offer.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (slot != null && identical(slot.offer, mine)) slot.offer = null;
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The shutter block fixed at the bottom of a screen while [slot] has
/// something to save: a record button with what it saves written under it,
/// on a block that is clear at the top and solid at the bottom, so the
/// screen fades out under it. Taps beside the button reach the screen.
/// Screens keep [insetOf] of room at the end of their scroll so nothing
/// stays under it.
///
/// While a save runs only the grey ring stays and the red fills in from the
/// centre again and again. When the offer goes away right after a save (it
/// was saved), the block stays full for [savedHold] with [SaveOffer.saved]
/// written under it, then folds away.
class ShutterBar extends StatefulWidget {
  const ShutterBar({super.key, required this.slot});

  final ShutterSlot slot;

  static const buttonKey = ValueKey('shutter-button');
  static const coreKey = ValueKey('shutter-core');
  static const height = 104.0;

  /// One fill of the red while saving, and how long the saved value stays.
  static const fillPeriod = Duration(milliseconds: 900);
  static const savedHold = fillPeriod;

  /// Extra room for the end of a scroll under a [ShutterScope].
  static double insetOf(BuildContext context) =>
      ShutterScope.maybeOf(context) == null ? 0 : height;

  @override
  State<ShutterBar> createState() => _ShutterBarState();
}

class _ShutterBarState extends State<ShutterBar> {
  SaveOffer? _last;

  /// The offer just saved, shown full until [_holdTimer] ends.
  SaveOffer? _saved;
  Timer? _holdTimer;

  @override
  void initState() {
    super.initState();
    _last = widget.slot.offer;
    widget.slot.addListener(_changed);
  }

  @override
  void didUpdateWidget(ShutterBar old) {
    super.didUpdateWidget(old);
    if (old.slot == widget.slot) return;
    old.slot.removeListener(_changed);
    widget.slot.addListener(_changed);
    _last = widget.slot.offer;
  }

  @override
  void dispose() {
    widget.slot.removeListener(_changed);
    _holdTimer?.cancel();
    super.dispose();
  }

  void _changed() {
    final offer = widget.slot.offer;
    // A busy offer that is withdrawn was saved, unless the save failed; one
    // that stays was refused.
    if (offer == null && (_last?.busy ?? false) && !widget.slot._failed) {
      _saved = _last;
      _holdTimer?.cancel();
      _holdTimer = Timer(ShutterBar.savedHold, () {
        if (mounted) setState(() => _saved = null);
      });
    } else if (offer != null) {
      _holdTimer?.cancel();
      _saved = null;
    }
    _last = offer;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.slot.offer;
    final shown = offer ?? _saved;
    final phase = offer == null
        ? _Phase.saved
        : offer.busy
        ? _Phase.saving
        : _Phase.ready;
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.move),
      curve: AppMotion.ease,
      alignment: Alignment.topCenter,
      child: shown == null
          ? const SizedBox(width: double.infinity)
          : _Strip(slot: widget.slot, offer: shown, phase: phase),
    );
  }
}

enum _Phase { ready, saving, saved }

class _Strip extends StatefulWidget {
  const _Strip({required this.slot, required this.offer, required this.phase});

  final ShutterSlot slot;
  final SaveOffer offer;
  final _Phase phase;

  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  var _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    final enabled = phase == _Phase.ready && widget.offer.onSave != null;
    final label = switch (phase) {
      _Phase.ready => widget.offer.label,
      _Phase.saving => '저장 중',
      _Phase.saved => widget.offer.saved ?? '저장 완료',
    };
    return SizedBox(
      height: ShutterBar.height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // A block fixed at the bottom: clear at its top, solid by the
          // button's label, so the screen fades out under it with no edge.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Solid from just above the label, so nothing under it
                    // shows through.
                    colors: [
                      AppColors.background.withValues(alpha: 0),
                      AppColors.background.withValues(alpha: 0.8),
                      AppColors.background,
                    ],
                    stops: const [0, 0.2, 0.35],
                  ),
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Semantics(
              button: true,
              enabled: enabled,
              label: label,
              liveRegion: true,
              excludeSemantics: true,
              child: Listener(
                onPointerDown: (_) => _press(true),
                onPointerUp: (_) => _press(false),
                onPointerCancel: (_) => _press(false),
                child: InkWell(
                  key: ShutterBar.buttonKey,
                  // Read on press: an offer that looks the same does not
                  // rebuild this strip, so the one it was built with may be
                  // stale.
                  onTap: enabled
                      ? () => widget.slot.offer?.onSave?.call()
                      : null,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.xs,
                    ),
                    // The shutter, with what it saves written under it.
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.xs,
                      children: [
                        _Shutter(
                          phase: phase,
                          enabled: enabled,
                          halfPressed: enabled && _down,
                        ),
                        // Keeps the tap area as narrow as the label:
                        // the switcher alone fills the width.
                        IntrinsicWidth(
                          child: RollSwitcher(
                            alignment: Alignment.center,
                            child: Text(
                              label,
                              key: ValueKey(label),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: enabled || phase == _Phase.saved
                                    ? AppColors.text
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The record button: a ring with a red core. Half-pressed the core sinks
/// to [halfScale]; saving, the ring turns grey and the core fills in from
/// the centre on a loop; saved, it stays full.
class _Shutter extends StatefulWidget {
  const _Shutter({
    required this.phase,
    required this.enabled,
    required this.halfPressed,
  });

  static const halfScale = 0.8;
  static const fillFrom = 0.12;

  final _Phase phase;
  final bool enabled;
  final bool halfPressed;

  @override
  State<_Shutter> createState() => _ShutterState();
}

class _ShutterState extends State<_Shutter>
    with SingleTickerProviderStateMixin {
  late final _fill = AnimationController(
    vsync: this,
    duration: ShutterBar.fillPeriod,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Shutter old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final still = AppMotion.of(context, ShutterBar.fillPeriod) == Duration.zero;
    if (widget.phase == _Phase.saving && !still) {
      if (!_fill.isAnimating) _fill.repeat();
    } else {
      _fill.stop();
      _fill.value = 1;
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase;
    final lit = widget.enabled || phase != _Phase.ready;
    final ring = phase == _Phase.saving
        ? AppColors.textMuted
        : lit
        ? AppColors.text
        : AppColors.faint;
    final core = Container(
      key: ShutterBar.coreKey,
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit ? AppColors.accent : AppColors.line,
        boxShadow: [
          if (lit)
            BoxShadow(
              color: AppColors.accent.withValues(alpha: 0.5),
              blurRadius: 14,
            ),
        ],
      ),
    );
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 1.5),
      ),
      child: phase == _Phase.saving
          ? ScaleTransition(
              scale: _fill.drive(
                Tween(
                  begin: _Shutter.fillFrom,
                  end: 1.0,
                ).chain(CurveTween(curve: AppMotion.ease)),
              ),
              child: core,
            )
          : AnimatedScale(
              scale: widget.halfPressed ? _Shutter.halfScale : 1,
              duration: AppMotion.of(
                context,
                widget.halfPressed ? AppMotion.press : AppMotion.release,
              ),
              curve: AppMotion.ease,
              child: core,
            ),
    );
  }
}

/// A pushed page with its own shutter: [body] offers saves through a
/// [SaveOfferer], and the strip stays at the bottom while the page scrolls.
class ShutterPage extends StatefulWidget {
  const ShutterPage({super.key, required this.body, this.footer});

  final Widget body;

  /// Under the shutter, never covered by it (the work log).
  final Widget? footer;

  @override
  State<ShutterPage> createState() => _ShutterPageState();
}

class _ShutterPageState extends State<ShutterPage> {
  // Not disposed: a SaveOfferer below clears its offer a frame after the
  // page is gone, and the slot holds nothing that needs releasing.
  final _slot = ShutterSlot();

  @override
  Widget build(BuildContext context) {
    final footer = widget.footer;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ShutterScope(slot: _slot, child: widget.body),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    bottom: footer == null,
                    child: ShutterBar(slot: _slot),
                  ),
                ),
              ],
            ),
          ),
          if (footer != null) SafeArea(top: false, child: footer),
        ],
      ),
    );
  }
}
