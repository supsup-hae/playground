import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Neighbours in one list laid side by side like frames on a film: the
/// strip follows a finger and, when let go, winds the rest of the way to the
/// nearest frame; past the first or last it gives a little and comes back.
/// The page around it (its head) stays still. Buttons step with [advance].
class FilmStrip extends StatelessWidget {
  const FilmStrip({
    super.key,
    required this.controller,
    required this.count,
    required this.itemBuilder,
    this.onChanged,
    this.followFinger = true,
  });

  final FilmController controller;
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int>? onChanged;

  /// False where the frames hold something that takes sideways drags itself
  /// (a map that pans): then only [advance] moves the strip.
  final bool followFinger;

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: controller,
      itemCount: count,
      onPageChanged: onChanged,
      physics: followFinger ? null : const NeverScrollableScrollPhysics(),
      itemBuilder: itemBuilder,
    );
  }
}

/// Drives a [FilmStrip].
class FilmController extends PageController {
  FilmController({super.initialPage});

  /// Winds [by] frames on (−1 back) in [AppMotion.advance]; with reduce
  /// motion it is there at once. Past either end nothing happens.
  Future<void> advance(BuildContext context, int by, int count) async {
    if (!hasClients) return;
    // A second press while winding counts from where the first is going.
    final from = _target ?? (page ?? initialPage.toDouble()).round();
    final to = from + by;
    if (to < 0 || to >= count) return;
    if (AppMotion.reduced(context)) return jumpToPage(to);
    _target = to;
    try {
      await animateToPage(
        to,
        duration: AppMotion.advance,
        curve: AppMotion.ease,
      );
    } finally {
      if (_target == to) _target = null;
    }
  }

  /// The frame a running [advance] is winding to.
  int? _target;
}
