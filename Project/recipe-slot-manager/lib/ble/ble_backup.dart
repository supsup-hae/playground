import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/ble/ble_link.dart';
import 'package:recipe_slot_manager/ble/file_transfer.dart';
import 'package:recipe_slot_manager/ble/fuji_gatt.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';

/// Where [BleBackupReader] is, for the progress line.
enum BleStep { searching, connecting, pairing, registering, waiting, receiving }

/// Why reading the backup over Bluetooth stopped. [code]: `denied`,
/// `disabled`, `unsupported`, `notFound`, `notSecure`, `notPaired`, `busy`,
/// `noAnswer`, `protocol`, `exists`, `cancelled`.
class BleBackupError implements Exception {
  const BleBackupError(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'BleBackupError($code): $message';
}

class BleBackupResult {
  const BleBackupResult({
    required this.file,
    required this.model,
    required this.size,
    required this.wireSize,
  });

  final File file;
  final String model;

  /// Bytes of the unpacked settings file.
  final int size;

  /// Bytes the camera sent (packed).
  final int wireSize;
}

/// The newest settings file [BleBackupReader] kept in [directory], or null.
Future<File?> latestBleBackup(Directory directory) async {
  if (!await directory.exists()) return null;
  File? newest;
  DateTime? newestAt;
  await for (final entry in directory.list()) {
    if (entry is! File) continue;
    final name = p.basename(entry.path);
    if (!name.startsWith('camera-') || !name.endsWith('.dat')) continue;
    final at = await entry.lastModified();
    if (newestAt == null || at.isAfter(newestAt)) {
      newest = entry;
      newestAt = at;
    }
  }
  return newest;
}

/// How long each wait lasts. Tests shorten them.
class BleTimings {
  const BleTimings({
    this.scan = const Duration(seconds: 6),
    this.pairRetry = const Duration(seconds: 2),
    this.pairRetries = 30,
    this.settle = const Duration(seconds: 2),
    this.request = const Duration(seconds: 10),
    this.state = const Duration(seconds: 20),
    this.close = const Duration(seconds: 3),
    this.retry = const Duration(milliseconds: 700),
  });

  const BleTimings.instant()
    : scan = Duration.zero,
      pairRetry = Duration.zero,
      pairRetries = 3,
      settle = Duration.zero,
      request = const Duration(milliseconds: 50),
      state = const Duration(milliseconds: 50),
      close = const Duration(milliseconds: 10),
      retry = Duration.zero;

  final Duration scan;

  /// While the 6-digit code is compared, encrypted reads fail; keep the link
  /// and read again (fujikit §3.5).
  final Duration pairRetry;
  final int pairRetries;

  /// After registering, before asking for the backup (fujikit §3.4 step 7).
  final Duration settle;
  final Duration request;
  final Duration state;
  final Duration close;
  final Duration retry;
}

/// Reads the camera's settings file over Bluetooth (phase 7a, read only)
/// and keeps it in [directory] as `camera-<model>-<UTC time>.dat`.
///
/// The flow follows maam00/fujikit `FUJIFILM-PROTOCOL.md` §3.5–3.6 and
/// daveroz/Fuji_Remote (both MIT): secure pairing only, the status echo,
/// the client name, the registration subscriptions, then the backup
/// request and the chunked download. Nothing here writes camera settings.
class BleBackupReader {
  BleBackupReader(
    this.link, {
    required this.directory,
    CameraLog? log,
    DateTime Function()? clock,
    this.timings = const BleTimings(),
  }) : log = log ?? CameraLog(),
       _clock = clock ?? DateTime.now;

  final BleLink link;

  /// The backups folder (the one `SlotBackupStore` uses).
  final Directory directory;
  final CameraLog log;
  final BleTimings timings;
  final DateTime Function() _clock;

  File get _cameras => File(p.join(directory.path, 'ble-cameras.json'));

  var _cancelled = false;
  BleStep? _at;

  /// Stops the running [read] at its next step; it then throws
  /// `cancelled`. Before the transfer the link is closed at once; during it
  /// the reader first tells the camera to drop the file, so the camera does
  /// not stay busy for the next try.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    log.add('블루투스: 그만둠');
    final at = _at;
    if (at == null || at.index < BleStep.waiting.index) {
      unawaited(_quietly(link.disconnect));
    }
  }

  static const _cancel = BleBackupError('cancelled', '그만뒀습니다');

  Future<BleBackupResult> read({
    void Function(BleStep step, {int? received})? onStep,
    void Function(String camera)? onFound,
  }) async {
    _cancelled = false;
    _at = null;
    void step(BleStep s, {int? received}) {
      if (_cancelled) throw _cancel;
      _at = s;
      onStep?.call(s, received: received);
    }

    try {
      if (!await link.requestAccess()) {
        throw const BleBackupError('denied', '블루투스 권한이 없습니다');
      }
      step(BleStep.searching);
      final found = await link.scan(timings.scan);
      if (_cancelled) throw _cancel;
      final camera = _pick(found);
      log.add('블루투스: ${camera.label} 찾음');
      onFound?.call(camera.label);
      final stored = (await _loadIds())[camera.address];
      try {
        return await _session(camera, stored, step);
      } on _StoredIdRejected {
        // The number saved last time was refused: register as a new phone.
        log.add('블루투스: 저장된 식별 번호 거부, 카메라 값으로 다시 연결');
        return await _session(camera, null, step);
      }
    } on BleException catch (e) {
      if (_cancelled) throw _cancel;
      throw _fromLink(e);
    } on BleBackupError {
      if (_cancelled) throw _cancel;
      rethrow;
    }
  }

  FujiAdvert _pick(List<FujiAdvert> found) {
    final secure = [
      for (final c in found)
        if (c.pairing == FujiPairing.secure) c,
    ];
    if (secure.isEmpty) {
      if (found.any((c) => c.pairing == FujiPairing.legacy)) {
        throw const BleBackupError(
          'notSecure',
          '예전 블루투스 방식의 카메라입니다. 카메라 펌웨어를 최신으로 올려 주세요',
        );
      }
      throw const BleBackupError(
        'notFound',
        '카메라를 찾지 못했습니다. 카메라 블루투스를 켜고, 처음이면 카메라에서 페어링을 시작하세요',
      );
    }
    return secure.firstWhere((c) => c.bonded, orElse: () => secure.first);
  }

  Future<BleBackupResult> _session(
    FujiAdvert camera,
    int? storedId,
    void Function(BleStep, {int? received}) step,
  ) async {
    step(BleStep.connecting);
    var services = await link.connect(camera.address);
    try {
      var fresh = false;
      if (!await link.isBonded(camera.address)) {
        step(BleStep.pairing);
        log.add('블루투스: 페어링 (번호 확인)');
        if (!await link.bond(camera.address)) {
          throw const BleBackupError(
            'notPaired',
            '페어링하지 못했습니다. 카메라에서 페어링을 시작하고 두 기기의 번호를 확인해 주세요',
          );
        }
        fresh = true;
      }
      if (!services.contains(FujiGatt.connectedDevice)) {
        if (services.contains(FujiGatt.legacyPairing)) {
          throw const BleBackupError(
            'notSecure',
            '예전 블루투스 방식의 카메라입니다. 카메라 펌웨어를 최신으로 올려 주세요',
          );
        }
        throw const BleBackupError('protocol', '블루투스 백업을 지원하지 않는 카메라입니다');
      }
      if (!services.contains(FujiGatt.file)) {
        throw const BleBackupError('protocol', '카메라에 파일 전송 서비스가 없습니다');
      }
      step(BleStep.registering);
      Uint8List status;
      try {
        status = await _readThroughPairing();
      } on BleException catch (e) {
        // Right after bonding the camera may drop the link and wait for
        // the bonded phone (fujikit §3.5 step 3): connect once more.
        if (!fresh || e.code != 'notConnected') rethrow;
        log.add('블루투스: 페어링 뒤 다시 연결');
        step(BleStep.connecting);
        services = await link.connect(camera.address);
        step(BleStep.registering);
        status = await _readThroughPairing();
      }
      final useStored = storedId != null && !fresh;
      final ack = useStored
          ? FileTransfer.le32(storedId)
          : FujiGatt.ackStatus(status);
      try {
        await link.write(FujiGatt.identification, ack);
        await link.write(FujiGatt.clientName, FujiGatt.clientNameValue());
      } on BleException {
        if (useStored) throw const _StoredIdRejected();
        rethrow;
      }
      for (final c in FujiGatt.registration) {
        try {
          await link.subscribe(c);
        } on BleException catch (e) {
          if (e.code == 'notConnected') {
            if (useStored) throw const _StoredIdRejected();
            rethrow;
          }
          log.add('블루투스: ${c.name} 구독 건너뜀 (${e.code})');
        }
      }
      await _rememberId(camera, FileTransfer.u32(ack)!);
      log.add('블루투스: 등록됨');
      await Future<void>.delayed(timings.settle);
      step(BleStep.waiting);
      final wire = await _download(step);
      final SettingsFile file;
      try {
        file = SettingsFile.fromWire(wire);
      } on FormatException catch (e) {
        throw BleBackupError('protocol', '받은 파일을 풀지 못했습니다: ${e.message}');
      }
      final saved = await _save(file);
      log.add(
        '블루투스 백업: ${p.basename(saved.path)} '
        '(${file.bytes.length}바이트, 받은 ${wire.length}바이트)',
      );
      return BleBackupResult(
        file: saved,
        model: file.model,
        size: file.bytes.length,
        wireSize: wire.length,
      );
    } finally {
      try {
        await link.disconnect();
      } on BleException {
        // Already gone.
      }
    }
  }

  Future<Uint8List> _readThroughPairing() async {
    for (var attempt = 0; ; attempt++) {
      try {
        final status = await link.read(FujiGatt.identification);
        if (status.length != 4) {
          throw BleBackupError(
            'protocol',
            '카메라 식별 번호 형식이 다릅니다 (${status.length}바이트)',
          );
        }
        return status;
      } on BleException catch (e) {
        if (!e.isAuth || attempt >= timings.pairRetries) rethrow;
        await Future<void>.delayed(timings.pairRetry);
      }
    }
  }

  /// One settings download (fujikit §3.6). Notifications go off afterwards
  /// whatever happens: left on, the camera keeps its transfer open and the
  /// next request answers busy (Fuji_Remote).
  Future<Uint8List> _download(
    void Function(BleStep, {int? received}) step,
  ) async {
    await link.subscribe(FujiGatt.transactionState);
    await link.subscribe(FujiGatt.backupState);
    try {
      await _request();
      var finished = false;
      try {
        await link.write(
          FujiGatt.partialSize,
          FileTransfer.le32(FileTransfer.partialSize),
        );
        await link.write(FujiGatt.fileIndex, FileTransfer.le32(0));
        final assembler = FileAssembler();
        while (true) {
          final state = await link.next(
            FujiGatt.transactionState,
            timings.state,
          );
          if (state == null) {
            throw const BleBackupError('noAnswer', '카메라가 파일을 보내다 멈췄습니다');
          }
          switch (FileTransfer.stateCode(state)) {
            case FileTransfer.stateStart || FileTransfer.stateTransferring:
              assembler.add(
                FileTransfer.parseChunk(await link.read(FujiGatt.partialData)),
              );
              step(BleStep.receiving, received: assembler.received);
            case FileTransfer.stateFileFinished:
              final Uint8List data;
              try {
                data = assembler.finish();
              } on FileTransferException catch (e) {
                throw BleBackupError('protocol', e.message);
              }
              final info = FileTransfer.parseInfo(
                await link.read(FujiGatt.fileInformation),
              );
              finished = true;
              await link.write(
                FujiGatt.transferResult,
                FileTransfer.le16(FileTransfer.resultFinish),
              );
              await link.write(
                FujiGatt.transferResult,
                FileTransfer.le16(FileTransfer.resultSuccess),
              );
              // The camera closes the file (state 4) before notifications go
              // off. The bytes are already checked, so a drop here is fine.
              try {
                await link.next(FujiGatt.transactionState, timings.close);
              } on BleException {
                // Link gone after the last chunk.
              }
              log.add(
                '블루투스: ${info?.name ?? '?'} 받음 '
                '(${data.length}바이트, 카메라가 알린 크기 ${info?.size ?? '?'})',
              );
              return data;
            case final code:
              throw BleBackupError('protocol', '카메라가 전송을 끝냈습니다 (상태 $code)');
          }
        }
      } catch (_) {
        if (!finished) {
          // Tell the camera to drop the transfer so it leaves "sending".
          await _quietly(
            () => link.write(
              FujiGatt.transferResult,
              FileTransfer.le16(FileTransfer.resultFail),
            ),
          );
        }
        rethrow;
      }
    } finally {
      await _quietly(
        () => link.subscribe(FujiGatt.transactionState, enable: false),
      );
      await _quietly(() => link.subscribe(FujiGatt.backupState, enable: false));
    }
  }

  /// Asks for the backup and waits for "ready". Busy or silent: cancel what
  /// the camera may still hold open and ask once more.
  Future<void> _request() async {
    for (var attempt = 1; ; attempt++) {
      link
        ..drain(FujiGatt.backupState)
        ..drain(FujiGatt.transactionState);
      await link.write(
        FujiGatt.backupRequest,
        FileTransfer.le16(FileTransfer.requestSettings),
      );
      final answer = await link.next(FujiGatt.backupState, timings.request);
      if (FileTransfer.stateCode(answer) == FileTransfer.ready) return;
      log.add('블루투스: 백업 요청 ${answer == null ? '답 없음' : '바쁨'} ($attempt)');
      await _quietly(
        () => link.write(
          FujiGatt.transferResult,
          FileTransfer.le16(FileTransfer.resultCancel),
        ),
      );
      await link.next(FujiGatt.transactionState, timings.close);
      if (attempt == 2) {
        throw answer == null
            ? const BleBackupError('noAnswer', '카메라가 백업 요청에 답하지 않습니다')
            : const BleBackupError(
                'busy',
                '카메라가 바쁩니다. USB 케이블을 빼고 카메라 메뉴를 닫은 뒤 다시 해 주세요',
              );
      }
      await Future<void>.delayed(timings.retry);
    }
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on BleException {
      // The link may be gone; nothing to tell the camera then.
    }
  }

  Future<File> _save(SettingsFile file) async {
    await directory.create(recursive: true);
    final t = _clock().toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    final stamp =
        '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
    final model = file.model.replaceAll(RegExp('[^A-Za-z0-9-]'), '_');
    final out = File(
      p.join(
        directory.path,
        'camera-${model.isEmpty ? 'unknown' : model}-$stamp.dat',
      ),
    );
    try {
      await out.create(exclusive: true);
    } on FileSystemException {
      throw BleBackupError(
        'exists',
        '같은 이름의 백업이 있습니다: ${p.basename(out.path)}',
      );
    }
    await out.writeAsBytes(file.bytes, flush: true);
    return out;
  }

  /// The identification number written per camera address, kept so later
  /// connections present the same one (Fuji_Remote field logs: echoing a
  /// changed camera value dropped the link).
  Future<Map<String, int>> _loadIds() async {
    final errors = <String>[];
    final ids = await readJsonFile(
      _cameras,
      (json) => {
        for (final MapEntry(:key, :value) in (json! as Map).entries)
          if (value case {'id': final int id}) key as String: id,
      },
      now: _clock(),
      errors: errors,
    );
    errors.forEach(log.add);
    return ids ?? {};
  }

  Future<void> _rememberId(FujiAdvert camera, int id) async {
    final errors = <String>[];
    final json =
        await readJsonFile(
          _cameras,
          (json) => Map<String, Object?>.from(json! as Map),
          now: _clock(),
          errors: errors,
        ) ??
        {};
    json[camera.address] = {'id': id, 'tag': camera.tag};
    await writeJsonAtomically(_cameras, json);
  }

  BleBackupError _fromLink(BleException e) => switch (e.code) {
    'denied' => const BleBackupError('denied', '블루투스 권한이 없습니다'),
    'disabled' => const BleBackupError('disabled', '블루투스가 꺼져 있습니다'),
    'unsupported' => const BleBackupError(
      'unsupported',
      '이 휴대폰은 블루투스 LE 를 쓸 수 없습니다',
    ),
    'notConnected' || 'timeout' => const BleBackupError(
      'noAnswer',
      '카메라와 연결이 끊겼거나 답이 없습니다. 카메라를 켜고 가까이 둔 뒤 다시 해 주세요',
    ),
    _ => BleBackupError('protocol', e.message),
  };
}

class _StoredIdRejected implements Exception {
  const _StoredIdRejected();
}
