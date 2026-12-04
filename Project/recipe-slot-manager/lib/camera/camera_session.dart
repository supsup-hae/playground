import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/camera/fuji_camera.dart';
import 'package:recipe_slot_manager/camera/slot_backup_store.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/ptp/ptp_transport.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';

/// 여러 화면이 함께 쓰는 카메라 연결 상태. 한 번에 작업 하나만 돌리고([busy]),
/// 실패는 로그에 남긴다.
class CameraSession extends ChangeNotifier {
  CameraSession(this.camera, this.backups);

  final FujiCamera camera;
  final SlotBackupStore backups;

  static const busyMessage = '카메라 작업이 끝난 뒤 다시 시도하세요';

  String? _model;
  var _busy = false;
  List<SlotSnapshot>? _lastSlots;

  /// Every raw slot value as last read, kept across reconnects so a value
  /// changed on the camera in between can be told apart.
  List<SlotSnapshot>? _seen;
  ({String model, String reason})? _lost;

  /// The camera this app was connected to and why the link dropped. Null
  /// before the first connection and after connecting again.
  ({String model, String reason})? get lost => _lost;

  String? _connectFailure;

  /// The last transport failure was the user refusing USB access.
  var _refused = false;

  /// Why the last [connect] did not reach a camera. Null once another is
  /// tried, or after [dismissConnectFailure].
  String? get connectFailure => _connectFailure;

  void dismissConnectFailure() {
    if (_connectFailure == null) return;
    _connectFailure = null;
    notifyListeners();
  }

  /// 연결된 카메라 모델 이름. 연결 전에는 null.
  String? get model => _model;

  /// 이 연결에서 마지막으로 읽은 C1–C7. 읽기 전이거나 연결이 끊기면 null.
  List<SlotSnapshot>? get lastSlots => _lastSlots;
  bool get connected => _model != null;
  bool get busy => _busy;
  CameraLog get log => camera.log;

  /// [action] 을 실행한다. 카메라·백업 파일·형식 오류는 `'<label> 실패: …'` 로 로그에 남기고
  /// 그 문구를 돌려준다. 성공하면 null. 카메라에 닿지 못했으면 연결 안 됨으로 돌아가 다시 연결할 수
  /// 있게 한다.
  ///
  /// One job at a time: while another runs, [action] is not started and the
  /// reason is returned, so two jobs never share the PTP session.
  Future<String?> run(String label, Future<void> Function() action) async {
    if (_busy) {
      log.add('$label 실패: $busyMessage');
      return busyMessage;
    }
    _busy = true;
    notifyListeners();
    String? failure;
    try {
      await action();
    } on PtpTransportException catch (e) {
      failure = e.message;
      _refused = e.refused;
      if (_model case final model?) _lost = (model: model, reason: e.message);
      _model = null;
      // 플랫폼 쪽 세션이 열린 채 남으면 다음 연결이 그 세션을 그대로 돌려받는다.
      try {
        await camera.disconnect();
      } on PtpTransportException {
        // 이미 닫혔다.
      }
    } on SlotWriteException catch (e) {
      failure = e.message;
    } on FileSystemException catch (e) {
      failure = '백업 파일 오류: ${e.message}';
    } on FormatException catch (e) {
      failure = '형식 오류: ${e.message}';
    } catch (e) {
      // Anything else (a platform error, a bug) still ends the job as a
      // failure, so the screen says so and C1–C7 are read again.
      failure = '예상하지 못한 오류: $e';
    } finally {
      _busy = false;
      if (failure != null) {
        // 쓰기가 중간에 멈췄을 수 있어 기억한 C1–C7 을 믿지 않는다.
        _lastSlots = null;
        log.add('$label 실패: $failure');
      }
      notifyListeners();
    }
    return failure;
  }

  /// Called when the platform reports the camera was unplugged; re-enables
  /// the connect action.
  void markDisconnected() {
    final model = _model;
    if (model == null) return;
    _lost = (model: model, reason: '카메라 연결이 끊겼습니다');
    _model = null;
    _lastSlots = null;
    log.add('카메라 연결 끊김');
    notifyListeners();
  }

  /// Connects, then reads C1–C7 so every screen has them without another
  /// step. Does nothing while a job runs or a camera is already connected.
  Future<void> connect() => _connect();

  /// [quiet] keeps a failure off the screen ([connectFailure]) and returns
  /// it, for a try that will be repeated. Null when it connected or did not
  /// try (a job was running, or a camera is connected).
  Future<String?> _connect({bool quiet = false}) async {
    if (_busy || connected) return null;
    _connectFailure = null;
    _refused = false;
    final failure = await run('연결', () async {
      _model = await camera.connect();
      _lost = null;
    });
    if (failure != null && !quiet) {
      _connectFailure = failure;
      notifyListeners();
    }
    final before = _seen;
    if (connected) await run('읽기', readSlots);
    if ((before, _lastSlots) case (final before?, final now?)) {
      _logRawChanges(before, now);
    }
    return failure;
  }

  var _attaching = false;

  /// Connects to a camera that was just plugged in (or found at launch). A
  /// camera answers only a moment after it appears on USB, so the first try
  /// waits [settle]; a failed try is repeated once after [retryAfter].
  /// Several attach reports at once start one connection; a refused USB
  /// permission is not asked again.
  Future<void> connectAfterAttach({
    Duration settle = const Duration(seconds: 1),
    Duration retryAfter = const Duration(seconds: 2),
  }) async {
    if (_attaching || connected) return;
    _attaching = true;
    try {
      await Future<void>.delayed(settle);
      // The first failure stays off the screen while a retry is coming.
      final first = await _connect(quiet: true);
      if (connected || first == null) return;
      if (_refused) {
        // Asking again two seconds after a "no" would only annoy.
        _connectFailure = first;
        notifyListeners();
        return;
      }
      await Future<void>.delayed(retryAfter);
      if (connected || _busy) return;
      log.add('연결 다시 시도');
      await connect();
    } finally {
      _attaching = false;
    }
  }

  /// Most lines one reconnect adds to the log.
  static const _rawChangeLimit = 20;

  /// Logs each raw slot value that differs from the last read, shown or not
  /// by the app. Setting one menu item on the camera and reconnecting shows
  /// which property and code it is.
  void _logRawChanges(List<SlotSnapshot> before, List<SlotSnapshot> now) {
    String hex(Uint8List? bytes) => bytes == null
        ? '없음'
        : bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final lines = <String>[];
    for (final slot in now) {
      final old = before.where((s) => s.slot == slot.slot).firstOrNull;
      if (old == null) continue;
      for (final code in {
        ...old.props.keys,
        ...slot.props.keys,
      }.toList()..sort()) {
        final a = hex(old.props[code]);
        final b = hex(slot.props[code]);
        if (a != b) {
          lines.add(
            'C${slot.slot} 0x${code.toRadixString(16).toUpperCase()} 값 바뀜: $a → $b',
          );
        }
      }
    }
    lines.take(_rawChangeLimit).forEach(log.add);
    if (lines.length > _rawChangeLimit) {
      log.add('값 바뀜 ${lines.length - _rawChangeLimit}개 더 있음');
    }
  }

  /// 카메라에서 C1–C7 을 읽고 [lastSlots] 로 기억한다.
  Future<List<SlotSnapshot>> readSlots() async {
    final slots = await camera.readAllSlots();
    _lastSlots = List.unmodifiable(slots);
    _seen = _lastSlots;
    return slots;
  }

  /// 카메라에서 7슬롯을 새로 읽어 백업으로 남기고, 읽은 값을 돌려준다.
  /// 쓰기·복원 직전에 부른다. Throws [SlotWriteException] without saving
  /// when a name or value could not be read, since writing over it could not
  /// be undone.
  Future<List<SlotSnapshot>> backupFromCamera({String? reason}) async {
    final slots = await readSlots();
    if (camera.unread.isNotEmpty) {
      throw SlotWriteException('백업할 설정값을 읽지 못했습니다: ${_bySlot(camera.unread)}');
    }
    final file = await backups.save(_model ?? 'unknown', slots, reason: reason);
    log.add('백업 저장: ${file.uri.pathSegments.last}');
    return slots;
  }

  /// 카메라가 거부한 속성을 로그에 남긴다. 다시 읽기가 실패해도 남도록 쓴 직후에 부른다.
  void logWriteWarnings(List<SlotWriteResult> results) {
    for (final result in results) {
      for (final warning in result.warnings) {
        log.add('C${result.slot} $warning');
      }
    }
  }

  /// Logs each value read back in [after] unlike what [results] wrote, and
  /// returns the reason for a failure popup naming every field the camera
  /// refused or did not keep. Null when every value took. Every save and
  /// restore checks its write this way.
  String? checkWrite(List<SlotWriteResult> results, List<SlotSnapshot> after) {
    final bySlot = {for (final slot in after) slot.slot: slot};
    final failed = <({int slot, int code})>[];
    for (final result in results) {
      final mismatches = switch (bySlot[result.slot]) {
        final read? => result.mismatchesIn(read),
        null => const <int>[],
      };
      for (final code in mismatches) {
        log.add('C${result.slot} ${propLabel(code)}: 저장 확인 불일치');
      }
      for (final code in [...result.rejected, ...mismatches]) {
        failed.add((slot: result.slot, code: code));
      }
    }
    return failed.isEmpty ? null : '일부 설정값을 저장하지 못했습니다: ${_bySlot(failed)}';
  }

  /// `C2 이름, 하이라이트 · C3 이름`, slots in the order first met.
  static String _bySlot(List<({int slot, int code})> pairs) {
    final fields = <int, List<String>>{};
    for (final (:slot, :code) in pairs) {
      fields.putIfAbsent(slot, () => []).add(_fieldName(code));
    }
    return [
      for (final MapEntry(:key, :value) in fields.entries)
        'C$key ${value.join(', ')}',
    ].join(' · ');
  }

  static String _fieldName(int code) => code == FujiProp.presetName
      ? '이름'
      : recipeFields.where((f) => f.prop == code).firstOrNull?.label ??
            propLabel(code);
}
