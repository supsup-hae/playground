import 'package:flutter/foundation.dart';

/// 카메라 작업 기록. 화면 하단 로그 패널이 듣고 그대로 보여 준다.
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
    _entries.add((DateTime.now(), message));
    notifyListeners();
  }
}
