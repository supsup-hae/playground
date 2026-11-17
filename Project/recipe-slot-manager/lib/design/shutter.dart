import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Something a screen has ready to save, offered on the shutter above the
/// bottom bar.
@immutable
class SaveOffer {
  const SaveOffer({required this.label, this.onSave, this.busy = false});

  /// What pressing saves (`C3에 저장`).
  final String label;

  /// Null while it cannot be saved right now.
  final VoidCallback? onSave;

  /// The save is running.
  final bool busy;

  bool _looksLike(SaveOffer? other) =>
      other != null &&
      other.label == label &&
      other.busy == busy &&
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
class ShutterBar extends StatelessWidget {
  const ShutterBar({super.key, required this.slot});

  final ShutterSlot slot;

  static const buttonKey = ValueKey('shutter-button');
  static const height = 104.0;

  /// Extra room for the end of a scroll under a [ShutterScope].
  static double insetOf(BuildContext context) =>
      ShutterScope.maybeOf(context) == null ? 0 : height;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: slot,
      builder: (context, _) {
        final offer = slot.offer;
        return AnimatedSize(
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.ease,
          alignment: Alignment.topCenter,
          child: offer == null
              ? const SizedBox(width: double.infinity)
              : _Strip(slot: slot, offer: offer),
        );
      },
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({required this.slot, required this.offer});

  final ShutterSlot slot;
  final SaveOffer offer;

  @override
  Widget build(BuildContext context) {
    final enabled = offer.onSave != null;
    final button = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: enabled ? AppColors.text : AppColors.faint,
          width: 1.5,
        ),
      ),
      child: offer.busy
          ? const BrandSpinner(size: 24, label: '저장 중')
          : AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fade),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: enabled ? AppColors.accent : AppColors.line,
                boxShadow: [
                  if (enabled)
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.5),
                      blurRadius: 14,
                    ),
                ],
              ),
            ),
    );
    final label = offer.busy ? '저장 중' : offer.label;
    return SizedBox(
      height: ShutterBar.height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // A block fixed at the bottom: clear at its top, solid by the
          // button's label, so the screen fades out under it with no edge.
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00131210),
                      Color(0xCC131210),
                      AppColors.background,
                    ],
                    stops: [0, 0.45, 1],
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
              child: InkWell(
                key: ShutterBar.buttonKey,
                // Read on press: an offer that looks the same does not
                // rebuild this strip, so the one it was built with may be
                // stale.
                onTap: enabled ? () => slot.offer?.onSave?.call() : null,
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
                      PressScale(child: button),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: enabled ? AppColors.text : AppColors.textMuted,
                        ),
                      ),
                    ],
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

/// A pushed page with its own shutter: [body] offers saves through a
/// [SaveOfferer], and the strip stays at the bottom while the page scrolls.
class ShutterPage extends StatefulWidget {
  const ShutterPage({super.key, required this.body});

  final Widget body;

  @override
  State<ShutterPage> createState() => _ShutterPageState();
}

class _ShutterPageState extends State<ShutterPage> {
  // Not disposed: a SaveOfferer below clears its offer a frame after the
  // page is gone, and the slot holds nothing that needs releasing.
  final _slot = ShutterSlot();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: ShutterScope(slot: _slot, child: widget.body),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(top: false, child: ShutterBar(slot: _slot)),
          ),
        ],
      ),
    );
  }
}
