import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// One developed result shown large.
typedef RawZoomResult = ({String recipe, String film, Uint8List jpeg});

/// RAW results full screen: switch between A and B, zoom in steps with the
/// buttons or freely by pinch and scroll (`design/canvas/RawScreen.dc.html`).
class RawZoomPage extends StatefulWidget {
  const RawZoomPage({super.key, required this.results, required this.shown});

  /// Results by key ('a', 'b'); only keys that have one.
  final Map<String, RawZoomResult> results;

  /// The key shown first.
  final String shown;

  /// Decode width for the full image.
  static const decodeWidth = 4096;

  /// Zoom steps of the buttons, as in the design.
  static const steps = [1.0, 1.5, 2.0, 3.0, 4.0, 8.0];

  @override
  State<RawZoomPage> createState() => _RawZoomPageState();
}

class _RawZoomPageState extends State<RawZoomPage> {
  late var _key = widget.shown;
  final _view = TransformationController();
  var _viewport = Size.zero;

  @override
  void initState() {
    super.initState();
    // The percent label and buttons follow _view through a ListenableBuilder.
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  double get _scale => _view.value.getMaxScaleOnAxis();

  /// Zooms to [scale] around the middle of the view.
  void _zoomTo(double scale) {
    final c = _viewport.center(Offset.zero);
    _view.value = Matrix4.identity()
      ..translateByDouble(c.dx * (1 - scale), c.dy * (1 - scale), 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _step(int direction) {
    final scale = _scale;
    final next = direction > 0
        ? RawZoomPage.steps.where((s) => s > scale + 0.01).firstOrNull
        : RawZoomPage.steps.reversed.where((s) => s < scale - 0.01).firstOrNull;
    if (next != null) _zoomTo(next);
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.results[_key]!;
    return Scaffold(
      backgroundColor: AppColors.recess,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _tabs(),
                  Text(result.recipe, style: AppType.label),
                  Text(
                    result.film,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                  _zoomButtons(),
                  IconButton.filled(
                    tooltip: '닫기',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.plate,
                      foregroundColor: AppColors.plateText,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const MotionIcon(AppIcons.x),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _viewport = constraints.biggest;
                  return InteractiveViewer(
                    transformationController: _view,
                    maxScale: RawZoomPage.steps.last,
                    child: Center(
                      child: Semantics(
                        image: true,
                        label: '결과 ${_key.toUpperCase()} 크게 보기',
                        child: Image.memory(
                          result.jpeg,
                          cacheWidth: RawZoomPage.decodeWidth,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const Text(
                            '이미지를 열 수 없습니다',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A and B; the shown one is a filled red chip.
  Widget _tabs() => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.xs,
    children: [
      for (final key in widget.results.keys)
        Semantics(
          selected: key == _key,
          button: true,
          child: TextButton(
            onPressed: () => setState(() {
              _key = key;
              _view.value = Matrix4.identity();
            }),
            style: TextButton.styleFrom(
              minimumSize: Size(
                AppControl.touchMin,
                AppBreakpoints.tapHeight(context, AppControl.desktopHeight),
              ),
              backgroundColor: key == _key ? AppColors.chip : null,
              foregroundColor: key == _key
                  ? AppColors.onChip
                  : AppColors.textMuted,
              textStyle: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(key.toUpperCase()),
          ),
        ),
    ],
  );

  Widget _zoomButtons() => ListenableBuilder(
    listenable: _view,
    builder: (context, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: '작게',
          onPressed: _scale > RawZoomPage.steps.first + 0.01
              ? () => _step(-1)
              : null,
          icon: const Text('−'),
        ),
        Semantics(
          label: '확대 ${(_scale * 100).round()}%',
          excludeSemantics: true,
          child: SizedBox(
            width: 56,
            child: Text(
              '${(_scale * 100).round()}%',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        IconButton.outlined(
          tooltip: '크게',
          onPressed: _scale < RawZoomPage.steps.last - 0.01
              ? () => _step(1)
              : null,
          icon: const MotionIcon(AppIcons.plus, size: 18),
        ),
      ],
    ),
  );
}
