import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

/// Photos taken close together: a new session starts after [PhotoGroups.gap]
/// without a shot.
class PhotoSession {
  PhotoSession(this.entries);

  final List<PhotoEntry> entries;

  DateTime? get first => entries.last.photo.info?.shotAt;
  DateTime? get last => entries.first.photo.info?.shotAt;

  /// `14:02–14:40`, or one time when it is a single moment.
  String? get span {
    final (a, b) = (first, last);
    if (a == null || b == null) return null;
    final from = formatTime(a), to = formatTime(b);
    return from == to ? from : '$from–$to';
  }
}

/// One shooting day (or the photos with no date).
class PhotoDay {
  PhotoDay(this.label, this.sessions);

  /// `2025-10-12`, or `날짜 없음`.
  final String label;
  final List<PhotoSession> sessions;

  int get count => sessions.fold(0, (sum, s) => sum + s.entries.length);
}

/// One month of [PhotoDay]s.
class PhotoMonth {
  PhotoMonth(this.label, this.days);

  /// `2025-10`, or `날짜 없음`.
  final String label;
  final List<PhotoDay> days;

  int get count => days.fold(0, (sum, d) => sum + d.count);
}

/// Splits entries (newest first) into months, days and sessions.
abstract final class PhotoGroups {
  static const gap = Duration(minutes: 30);
  static const noDate = '날짜 없음';

  static List<PhotoMonth> of(List<PhotoEntry> entries) {
    final days = <String, List<PhotoEntry>>{};
    for (final entry in entries) {
      final shotAt = entry.photo.info?.shotAt;
      (days[shotAt == null ? noDate : formatDate(shotAt)] ??= []).add(entry);
    }
    final months = <String, List<PhotoDay>>{};
    for (final MapEntry(key: label, value: list) in days.entries) {
      final month = label == noDate ? noDate : label.substring(0, 7);
      (months[month] ??= []).add(PhotoDay(label, _sessions(list)));
    }
    return [
      for (final MapEntry(key: label, value: list) in months.entries)
        PhotoMonth(label, list),
    ];
  }

  static List<PhotoSession> _sessions(List<PhotoEntry> day) {
    final sessions = <List<PhotoEntry>>[];
    DateTime? previous;
    for (final entry in day) {
      final shotAt = entry.photo.info?.shotAt;
      final apart =
          previous == null ||
          shotAt == null ||
          previous.difference(shotAt).abs() > gap;
      if (sessions.isEmpty || (apart && shotAt != null)) sessions.add([]);
      sessions.last.add(entry);
      if (shotAt != null) previous = shotAt;
    }
    return [for (final s in sessions) PhotoSession(s)];
  }
}

/// Found photos as thumbnail grids under month, day and session heads.
///
/// A long session shows [foldedRows] rows, its last cell counting the rest;
/// a day folds from its head, and the month head stays on top and jumps to
/// another month.
class PhotoListView extends StatefulWidget {
  const PhotoListView({
    super.key,
    required this.entries,
    required this.thumbnails,
    required this.onOpen,
    this.columns,
    this.picked,
  });

  final List<PhotoEntry> entries;
  final PhotoThumbnails thumbnails;
  final void Function(PhotoEntry entry) onOpen;

  /// Cells per row; by default 3 on a phone and 6 otherwise.
  final int? columns;

  /// The photo shown beside the grid ([PhotoPeek]), outlined in red.
  final PhotoEntry? picked;

  static const pickedKey = ValueKey('photo-picked');

  static const foldedRows = 2;

  /// Fixed heights, so a month's place can be worked out without building it.
  static const monthHeight = 36.0, dayHeight = 44.0, sessionHeight = 28.0;
  static const foldHeight = 36.0;

  static Key monthKey(String label) => ValueKey('photo-month-$label');
  static Key dayKey(String label) => ValueKey('photo-day-$label');
  static Key moreKey(String day, int session) =>
      ValueKey('photo-more-$day-$session');

  @override
  State<PhotoListView> createState() => _PhotoListViewState();
}

class _PhotoListViewState extends State<PhotoListView> {
  final _scroll = ScrollController();
  final _foldedDays = <String>{};

  /// Sessions opened past their folded rows, by [_sessionKey].
  final _openSessions = <String>{};

  /// A session by its earliest photo, so new photos coming in (newest first)
  /// do not move the open state to another session.
  static String _sessionKey(String day, PhotoSession s) {
    final earliest = s.entries.last.photo;
    return '$day|${earliest.sourceId}/${earliest.file.id}';
  }

  bool _isOpen(String day, PhotoSession s) =>
      _openSessions.contains(_sessionKey(day, s));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int _columns(BuildContext context) =>
      widget.columns ??
      (MediaQuery.sizeOf(context).width < AppBreakpoints.compactWidth ? 3 : 6);

  bool _isPicked(PhotoEntry entry) => switch (widget.picked) {
    final picked? =>
      picked.photo.sourceId == entry.photo.sourceId &&
          picked.photo.file.id == entry.photo.file.id,
    null => false,
  };

  double _cell(double width, int columns) =>
      (width - 2 * AppSpacing.lg - (columns - 1) * AppSpacing.xs) / columns;

  /// How many cells a session shows, and whether its last one counts the
  /// rest.
  (int, bool) _shown(String day, int index, PhotoSession s, int columns) {
    final cap = PhotoListView.foldedRows * columns;
    if (s.entries.length <= cap || _isOpen(day, s)) {
      return (s.entries.length, false);
    }
    return (cap, true);
  }

  bool _foldable(PhotoSession s, int columns) =>
      s.entries.length > PhotoListView.foldedRows * columns;

  double _gridHeight(int count, double cell, int columns) {
    if (count == 0) return 0;
    final rows = (count / columns).ceil();
    return rows * cell + (rows - 1) * AppSpacing.xs;
  }

  double _dayExtent(PhotoDay day, double cell, int columns) {
    var extent = PhotoListView.dayHeight + AppSpacing.sm;
    if (_foldedDays.contains(day.label)) return extent;
    final heads = day.sessions.length > 1;
    for (final (i, s) in day.sessions.indexed) {
      final (count, _) = _shown(day.label, i, s, columns);
      extent +=
          (heads ? PhotoListView.sessionHeight : 0) +
          _gridHeight(count, cell, columns) +
          AppSpacing.sm;
      if (_foldable(s, columns) && _isOpen(day.label, s)) {
        extent += PhotoListView.foldHeight;
      }
    }
    return extent;
  }

  double _monthExtent(PhotoMonth month, double cell, int columns) =>
      PhotoListView.monthHeight +
      month.days.fold(0.0, (sum, d) => sum + _dayExtent(d, cell, columns));

  void _jump(List<PhotoMonth> months, int to, double cell, int columns) {
    var offset = 0.0;
    for (final m in months.take(to)) {
      offset += _monthExtent(m, cell, columns);
    }
    final end = _scroll.position.maxScrollExtent;
    _scroll.animateTo(
      math.min(offset, end),
      duration: AppMotion.of(context, AppMotion.slide),
      curve: AppMotion.drawer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final months = PhotoGroups.of(widget.entries);
    final columns = _columns(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = _cell(constraints.maxWidth, columns);
        return CustomScrollView(
          controller: _scroll,
          slivers: [
            for (final (m, month) in months.indexed)
              SliverMainAxisGroup(
                slivers: [
                  PinnedHeaderSliver(
                    child: _MonthHead(
                      key: PhotoListView.monthKey(month.label),
                      month: month,
                      months: months,
                      onJump: (to) => _jump(months, to, cell, columns),
                      current: m,
                    ),
                  ),
                  for (final day in month.days) ..._day(day, columns),
                ],
              ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),
          ],
        );
      },
    );
  }

  List<Widget> _day(PhotoDay day, int columns) {
    final folded = _foldedDays.contains(day.label);
    final heads = day.sessions.length > 1;
    return [
      SliverToBoxAdapter(
        child: _DayHead(
          key: PhotoListView.dayKey(day.label),
          day: day,
          folded: folded,
          onTap: () => setState(
            () => folded
                ? _foldedDays.remove(day.label)
                : _foldedDays.add(day.label),
          ),
        ),
      ),
      if (!folded)
        for (final (i, session) in day.sessions.indexed) ...[
          if (heads)
            SliverToBoxAdapter(
              child: SizedBox(
                height: PhotoListView.sessionHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      [?session.span, '${session.entries.length}장'].join(' · '),
                      style: AppType.numeric.copyWith(
                        fontSize: 12,
                        color: AppColors.textDim,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          _grid(day.label, i, session, columns),
          if (_foldable(session, columns) && _isOpen(day.label, session))
            SliverToBoxAdapter(
              child: SizedBox(
                height: PhotoListView.foldHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(
                        () => _openSessions.remove(
                          _sessionKey(day.label, session),
                        ),
                      ),
                      icon: const RotatedBox(
                        quarterTurns: 2,
                        child: Icon(AppIcons.caretDown, size: 14),
                      ),
                      label: const Text('접기'),
                    ),
                  ),
                ),
              ),
            ),
        ],
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),
    ];
  }

  Widget _grid(String day, int index, PhotoSession session, int columns) {
    final (count, more) = _shown(day, index, session, columns);
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: AppSpacing.xs,
          crossAxisSpacing: AppSpacing.xs,
        ),
        itemCount: count,
        itemBuilder: (context, i) {
          final entry = session.entries[i];
          Widget thumb = PhotoHero(
            photo: entry.photo,
            child: PhotoThumbnail(
              photo: entry.photo,
              thumbnails: widget.thumbnails,
              onTap: () => widget.onOpen(entry),
            ),
          );
          if (_isPicked(entry)) {
            thumb = Stack(
              key: PhotoListView.pickedKey,
              fit: StackFit.expand,
              children: [
                thumb,
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.fromBorderSide(
                        BorderSide(color: AppColors.accent, width: 3),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          // The photo itself carries over to its page (PhotoHero), so the
          // page does not also grow out of the cell.
          if (!more || i < count - 1) return thumb;
          final rest = session.entries.length - count + 1;
          return _MoreCell(
            key: PhotoListView.moreKey(day, index),
            rest: rest,
            onTap: () =>
                setState(() => _openSessions.add(_sessionKey(day, session))),
            child: thumb,
          );
        },
      ),
    );
  }
}

/// The month on top while its photos scroll by; with more than one month it
/// opens a list of months to jump to.
class _MonthHead extends StatelessWidget {
  const _MonthHead({
    super.key,
    required this.month,
    required this.months,
    required this.onJump,
    required this.current,
  });

  final PhotoMonth month;
  final List<PhotoMonth> months;
  final ValueChanged<int> onJump;
  final int current;

  String _title(PhotoMonth m) => '${m.label} · ${m.count}장';

  @override
  Widget build(BuildContext context) {
    final text = Text(
      _title(month),
      style: AppType.label.copyWith(color: AppColors.text),
    );
    return ColoredBox(
      color: AppColors.background,
      child: SizedBox(
        height: PhotoListView.monthHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            child: months.length < 2
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    child: text,
                  )
                : MenuAnchor(
                    menuChildren: [
                      for (final (i, m) in months.indexed)
                        MenuItemButton(
                          onPressed: i == current ? null : () => onJump(i),
                          child: Text(_title(m)),
                        ),
                    ],
                    builder: (context, menu, _) => TextButton(
                      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.text,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: AppSpacing.xs,
                        children: [
                          text,
                          const Icon(AppIcons.caretDown, size: 14),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Date, cities and count; a tap folds the day.
class _DayHead extends StatelessWidget {
  const _DayHead({
    super.key,
    required this.day,
    required this.folded,
    required this.onTap,
  });

  final PhotoDay day;
  final bool folded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cities = {
      for (final s in day.sessions)
        for (final e in s.entries)
          if (e.place?.cityLabel case final city? when city.isNotEmpty) city,
    };
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: PhotoListView.dayHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              AnimatedRotation(
                turns: folded ? -0.25 : 0,
                duration: AppMotion.of(context, AppMotion.move),
                curve: AppMotion.ease,
                child: const Icon(
                  AppIcons.caretDown,
                  size: 14,
                  color: AppColors.textMuted,
                ),
              ),
              Expanded(
                child: Text(
                  [day.label, ...cities].join(' · '),
                  style: AppType.label,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${day.count}장',
                style: AppType.numeric.copyWith(
                  fontSize: 12,
                  color: AppColors.textDim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The last cell of a folded session: the photo under a count of the rest.
class _MoreCell extends StatelessWidget {
  const _MoreCell({
    super.key,
    required this.rest,
    required this.onTap,
    required this.child,
  });

  final int rest;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '사진 $rest장 더 보기',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(child: child),
          const ColoredBox(color: AppColors.scrim),
          Center(
            child: Text(
              '+$rest',
              style: AppType.numeric.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
