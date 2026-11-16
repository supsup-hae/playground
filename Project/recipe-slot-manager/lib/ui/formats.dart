import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';

/// `2025-10-12`.
String formatDate(DateTime t) =>
    '${t.year}-${padTwo(t.month)}-${padTwo(t.day)}';

/// `15:26`.
String formatTime(DateTime t) => '${padTwo(t.hour)}:${padTwo(t.minute)}';

/// `10. 12  15:26`. Loadout cards and recipe versions use it.
String formatMonthDayTime(DateTime t) =>
    '${padTwo(t.month)}. ${padTwo(t.day)}  ${formatTime(t)}';

/// `2025-10-12 15:26`.
String formatDateTime(DateTime t) => '${formatDate(t)} ${formatTime(t)}';

/// `2025-10-12 15:26 (+09:00)`. 시간대를 모르면 붙이지 않고, 시각이 없으면 null.
String? formatShotAt(PhotoInfo info) {
  final t = info.shotAt;
  if (t == null) return null;
  final offset = switch (info.utcOffset) {
    final o? => ' (${formatUtcOffset(o)})',
    null => '',
  };
  return '${formatDateTime(t)}$offset';
}

/// File size for people: `512 B`, `1.0 KB`, `28.5 MB`.
String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var size = bytes.toDouble();
  var unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit++;
  }
  return unit == 0 ? '$bytes B' : '${size.toStringAsFixed(1)} ${units[unit]}';
}
