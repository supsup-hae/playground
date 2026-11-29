import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

// Pieces of the import screen (`design/canvas/ImportScreen.dc.html`).

/// Barlow numbers and codes on the import screen (file names, counts).
const importNumeric = TextStyle(
  fontFamily: AppType.dialFamily,
  fontSize: 14,
  fontWeight: FontWeight.w600,
  letterSpacing: 0.4,
  color: AppColors.textMuted,
);

/// The three "import from" cards. The picked card has a red tint and a red
/// border all round.
class SourceCards extends StatelessWidget {
  const SourceCards({super.key, required this.source, required this.onPick});

  final ImportSource source;
  final ValueChanged<ImportSource> onPick;

  static const _cards = [
    (ImportSource.cameraSlot, AppIcons.camera, '카메라', '사용자 설정'),
    (ImportSource.exif, AppIcons.image, '사진 정보', 'EXIF'),
    (ImportSource.text, AppIcons.textAa, '이미지 텍스트', 'OCR'),
  ];

  /// Narrower than this, the cards stack.
  static const _rowWidth = 660.0;

  @override
  Widget build(BuildContext context) {
    final cards = [
      for (final (value, icon, title, sub) in _cards)
        _SourceCard(
          icon: icon,
          title: title,
          sub: sub,
          on: value == source,
          onTap: () => onPick(value),
        ),
    ];
    return Semantics(
      label: '가져올 곳',
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= _rowWidth
            ? Row(
                spacing: AppSpacing.sm,
                children: [for (final c in cards) Expanded(child: c)],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: cards,
              ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.icon,
    required this.title,
    required this.sub,
    required this.on,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      side: on
          ? const BorderSide(color: AppColors.accent, width: 2)
          : const BorderSide(color: AppColors.line),
    );
    final color = on ? AppColors.onChip : AppColors.text;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: on,
      child: Material(
        color: on ? AppColors.selectedTint : AppColors.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Icon(icon, size: 22, color: color),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.xs,
                    children: [
                      Text(title, style: AppType.label.copyWith(color: color)),
                      Text(sub, style: importNumeric.copyWith(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// C1–C7 read from the camera; pick one to import.
class CameraSlotList extends StatelessWidget {
  const CameraSlotList({
    super.key,
    required this.slots,
    required this.picked,
    required this.onPick,
  });

  final List<SlotSnapshot> slots;
  final int? picked;
  final ValueChanged<SlotSnapshot> onPick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final slot in slots)
            _slotRow(context, slot, on: slot.slot == picked),
        ],
      ),
    );
  }

  Widget _slotRow(BuildContext context, SlotSnapshot slot, {required bool on}) {
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => onPick(slot),
        child: Container(
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 40),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: pickedRow(on: on),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  'C${slot.slot}',
                  style: AppType.dialLabel.copyWith(
                    fontSize: 16,
                    // Red on the red-tinted row is under 4.5:1.
                    color: on ? AppColors.text : AppColors.textMuted,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  slot.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label.copyWith(
                    color: on ? AppColors.onChip : AppColors.text,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  filmOf(decodeSlot(slot)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where a file is picked: the whole framed area is the button (and the
/// drop target), with what it opens and the file formats. On phones it opens
/// the gallery. [extra] sits under the area (pasting, on desktops only).
class FilePickArea extends StatelessWidget {
  const FilePickArea({
    super.key,
    required this.icon,
    required this.pickLabel,
    required this.onPick,
    required this.formats,
    this.extra,
    this.highlight = false,
    this.phoneLabel = '갤러리에서 고르기',
    this.droppable = true,
  });

  /// What the area says on phones, where it opens the gallery.
  final String phoneLabel;

  /// A file can be dropped on it (desktops say so).
  final bool droppable;

  static const areaKey = ValueKey('file-pick-area');

  final IconData icon;
  final String pickLabel;
  final VoidCallback onPick;
  final String formats;
  final Widget? extra;

  /// True while a file is dragged over it.
  final bool highlight;

  /// Phones pick from the gallery; desktops from files or by dropping one.
  static bool get _phone => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final label = _phone ? phoneLabel : pickLabel;
    final area = Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: areaKey,
          onTap: onPick,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fade),
            curve: AppMotion.ease,
            constraints: const BoxConstraints(minHeight: 200),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            decoration: BoxDecoration(
              color: highlight ? AppColors.selectedTint : null,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: highlight ? AppColors.accent : AppColors.lineStrong,
                width: 1.5,
              ),
            ),
            // Inside a drop target, centred is right.
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: AppSpacing.md,
              children: [
                Icon(icon, size: 32, color: AppColors.textMuted),
                Text(
                  _phone || !droppable ? label : '$label · 끌어 놓기',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  formats,
                  style: importNumeric.copyWith(
                    fontSize: 12,
                    color: AppColors.textDim,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: AppSpacing.sm,
        children: [
          SizedBox(width: double.infinity, child: area),
          if (!_phone) ?extra,
        ],
      ),
    );
  }
}

/// The picked JPEG: its embedded thumbnail (if any) and file name.
class PickedPhoto extends StatelessWidget {
  const PickedPhoto({super.key, required this.name, required this.thumbnail});

  final String name;
  final Uint8List? thumbnail;

  @override
  Widget build(BuildContext context) {
    final thumbnail = this.thumbnail;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Semantics(
            container: true,
            label: '고른 사진',
            image: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: AspectRatio(
                aspectRatio: 3 / 2,
                child: thumbnail == null
                    ? const _ImagePlaceholder()
                    : Image.memory(
                        thumbnail,
                        cacheWidth: 960,
                        gaplessPlayback: true,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const _ImagePlaceholder(),
                      ),
              ),
            ),
          ),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: importNumeric.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: AppColors.surfaceRaised,
    child: Center(child: Icon(AppIcons.image, color: AppColors.textDim)),
  );
}

/// The image being read, with a red line sweeping over it.
class OcrReading extends StatefulWidget {
  const OcrReading({super.key, required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  @override
  State<OcrReading> createState() => _OcrReadingState();
}

class _OcrReadingState extends State<OcrReading>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.of(context, AppMotion.fade) == Duration.zero) {
      _sweep
        ..stop()
        ..value = 0.5;
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        spacing: AppSpacing.md,
        children: [
          Semantics(
            container: true,
            label: '이미지 읽는 중',
            image: true,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                width: double.infinity,
                height: ImagePreview.height,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ImagePreview(bytes: widget.bytes),
                    AnimatedBuilder(
                      animation: _sweep,
                      builder: (context, _) => Align(
                        alignment: Alignment(
                          0,
                          Curves.easeInOutCubic.transform(_sweep.value) * 2 - 1,
                        ),
                        child: Container(
                          height: 2,
                          decoration: const BoxDecoration(
                            color: AppColors.accent,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.accent,
                                blurRadius: 12,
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
            ),
          ),
          Text(
            widget.name,
            style: importNumeric.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// The picked image large (R4-B), whole and on a dark well, so the read
/// lines can be checked against it.
class ImagePreview extends StatelessWidget {
  const ImagePreview({super.key, required this.bytes});

  final Uint8List bytes;

  static const height = 360.0;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.recess,
    child: Image.memory(
      bytes,
      // Shown at most a panel wide; do not decode the full photo.
      cacheHeight: (height * 2).toInt(),
      gaplessPlayback: true,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const _ImagePlaceholder(),
    ),
  );
}

/// Recognized lines. Lines that gave a recipe value have a red dot and can be
/// picked; the rest are dimmed and struck through.
class OcrLines extends StatelessWidget {
  const OcrLines({
    super.key,
    required this.lines,
    required this.valued,
    required this.picked,
    required this.onPick,
  });

  final List<String> lines;

  /// Indexes of lines a value was read from.
  final Set<int> valued;
  final int? picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, line) in lines.indexed)
            _line(context, i, line, hasValue: valued.contains(i)),
        ],
      ),
    );
  }

  Widget _line(
    BuildContext context,
    int i,
    String text, {
    required bool hasValue,
  }) {
    final on = picked == i;
    final row = Container(
      constraints: BoxConstraints(
        minHeight: hasValue ? AppBreakpoints.tapHeight(context, 30) : 30,
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: pickedRow(on: on),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: hasValue ? AppColors.accent : AppColors.lineStrong,
              shape: BoxShape.circle,
            ),
            child: const SizedBox.square(dimension: 6),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: on
                    ? AppColors.onChip
                    : hasValue
                    ? AppColors.text
                    : AppColors.textDim,
                decoration: hasValue ? null : TextDecoration.lineThrough,
                decorationColor: AppColors.lineStrong,
              ),
            ),
          ),
        ],
      ),
    );
    if (!hasValue) return row;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      hint: '값 있음',
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => onPick(i),
        child: row,
      ),
    );
  }
}

/// A short notice inside the origin panel (camera not connected, file not
/// readable, nothing found).
class OriginNotice extends StatelessWidget {
  const OriginNotice(this.text, {super.key, this.action});

  final String text;

  /// A button that fixes what the notice says, such as connecting.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          const Icon(AppIcons.warningCircle, size: 18, color: AppColors.accent),
          Expanded(
            // Read out when it appears, without moving focus.
            child: Semantics(
              liveRegion: true,
              child: Text(text, style: const TextStyle(color: AppColors.text)),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
