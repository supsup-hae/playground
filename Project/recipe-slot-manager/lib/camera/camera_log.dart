import 'package:flutter/foundation.dart';

/// The work log (camera, photo index, sync). The log panel at the bottom
/// shows it; outside release builds each line also goes to the console
/// (`flutter run`, `adb logcat`) with the [tag] in front.
class CameraLog extends ChangeNotifier {
  CameraLog({this.maxEntries = 500});

  /// 메모리에 남겨 둘 최대 줄 수.
  final int maxEntries;
  final _entries = <(DateTime, String)>[];

  List<(DateTime, String)> get entries => List.unmodifiable(_entries);

  void add(String message) {
    if (_entries.length >= maxEntries) {
      _entries.removeRange(0, _entries.length - maxEntries + 1);
    }
    final now = DateTime.now();
    _entries.add((now, message));
    // Lines can hold places, so release builds keep them in the app only.
    if (!kReleaseMode) debugPrint('$tag ${stamp(now)} $message');
    notifyListeners();
  }

  /// In front of each console line, to find them: `adb logcat | grep RSM`.
  static const tag = 'RSM';

  /// `14:02:07.123`.
  static String stamp(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.'
        '${t.millisecond.toString().padLeft(3, '0')}';
  }

  /// Every kept line, oldest first, as `2026-11-29 14:02:07.123  message`,
  /// to paste into a bug report.
  String get text => [
    for (final (t, message) in _entries)
      '${t.year}-${t.month.toString().padLeft(2, '0')}-'
          '${t.day.toString().padLeft(2, '0')} ${stamp(t)}  $message',
  ].join('\n');
}
