import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/place.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';

/// Loadout save records in one silver plate per month, newest first. Each
/// row: when, loadout, city, and which of C1–C7 held a recipe. Tap a row for
/// the full record. [entries] are newest first.
class PlaceLogListView extends StatelessWidget {
  const PlaceLogListView({super.key, required this.entries});

  final List<PlaceLogEntry> entries;

  @override
  Widget build(BuildContext context) {
    final months = <String, List<PlaceLogEntry>>{};
    for (final entry in entries) {
      final t = entry.log.localTime;
      (months['${t.year}. ${padTwo(t.month)}'] ??= []).add(entry);
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        for (final MapEntry(key: month, value: group) in months.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: PlateCard(
              title: month,
              trailing: Text(
                '${group.length}',
                style: PlateCard.titleStyle.copyWith(
                  color: AppColors.plateMuted,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final entry in group) _row(context, entry)],
              ),
            ),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, PlaceLogEntry entry) {
    final (:log, :place) = entry;
    final city = place?.cityLabel ?? '';
    final filled = [for (final s in log.slots) s != null];
    return InkWell(
      onTap: () => showPlaceLog(context, entry),
      child: Container(
        constraints: BoxConstraints(
          minHeight: AppBreakpoints.tapHeight(context, 44),
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            // Fixed width; larger text shrinks to fit instead of wrapping.
            SizedBox(
              width: 92,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMonthDayTime(log.localTime),
                  style: const TextStyle(
                    fontFamily: AppType.dialFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 7,
              child: Text(
                log.loadoutName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label,
              ),
            ),
            Expanded(
              flex: 5,
              child: Text(
                log.location == null || city.isEmpty
                    ? (log.location == null ? '위치 없음' : '')
                    : city,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            _SlotDots(filled),
          ],
        ),
      ),
    );
  }
}

/// C1–C7 in a dark groove: lit dots for slots that held a recipe.
class _SlotDots extends StatelessWidget {
  const _SlotDots(this.filled);

  final List<bool> filled;

  @override
  Widget build(BuildContext context) {
    final count = filled.where((f) => f).length;
    return Semantics(
      label: '$count개 슬롯',
      excludeSemantics: true,
      child: Container(
        height: 12,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: const BoxDecoration(
          color: AppColors.recess,
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.pill)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            for (final on in filled)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? AppColors.accent : AppColors.lineStrong,
                ),
                child: const SizedBox.square(dimension: 4),
              ),
          ],
        ),
      ),
    );
  }
}

/// The full record in a sheet. The map and the log list use it.
void showPlaceLog(BuildContext context, PlaceLogEntry entry) =>
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
          child: PlaceLogTile(entry: entry),
        ),
      ),
    );

/// 기록 하나: 시각·세트 이름, 장소(없으면 좌표나 위치 없는 이유), 넣은 레시피 이름.
class PlaceLogTile extends StatelessWidget {
  const PlaceLogTile({super.key, required this.entry});

  final PlaceLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final (:log, :place) = entry;
    final location = log.location;
    final accuracy = log.accuracy;
    final where = location == null
        ? '위치 없음 (${log.missingReason ?? '이유 모름'})'
        : [
            switch (place) {
              final place? when !place.isEmpty => place.parts.join(' '),
              _ => formatGeoPoint(location),
            },
            if (accuracy != null) '(약 ${accuracy.round()} m)',
          ].join(' ');
    final slots = [
      for (var i = 0; i < log.slots.length; i++)
        if (log.slots[i] case final name?) 'C${i + 1} $name',
    ].join(' · ');
    return ListTile(
      leading: const Icon(AppIcons.stack),
      title: Text('${formatTime(log.localTime)} · ${log.loadoutName}'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(where),
          if (slots.isNotEmpty)
            Text(slots, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
