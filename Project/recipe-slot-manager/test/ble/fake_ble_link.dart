import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';

import 'package:recipe_slot_manager/ble/ble_link.dart';
import 'package:recipe_slot_manager/ble/file_transfer.dart';
import 'package:recipe_slot_manager/ble/fuji_gatt.dart';

/// A settings file as the camera keeps it: magic, then the model at 0x14.
Uint8List settingsFile({String model = 'X-T5', int length = 700}) {
  final bytes = Uint8List(length);
  bytes.setAll(0, 'FUJIFILMX-BACKUP'.codeUnits);
  bytes.setAll(0x14, model.codeUnits);
  for (var i = 0x34; i < length; i++) {
    bytes[i] = (i * 7) & 0xFF;
  }
  return bytes;
}

/// Splits [wire] the way the camera sends it: 120-byte chunks, the last one
/// numbered 0xFFFF and carrying the byte sum.
List<Uint8List> chunksOf(Uint8List wire, {int? sum}) {
  final out = <Uint8List>[];
  for (var at = 0, seq = 0; at < wire.length; at += 120, seq++) {
    final end = at + 120 < wire.length ? at + 120 : wire.length;
    final last = end == wire.length;
    final data = [
      ...wire.sublist(at, end),
      if (last) ...FileTransfer.le16(sum ?? FileTransfer.checksum(wire)),
    ];
    out.add(
      Uint8List.fromList([
        ...FileTransfer.le16(last ? FileTransfer.lastSequence : seq),
        ...FileTransfer.le32(data.length),
        ...data,
      ]),
    );
  }
  return out;
}

/// A scripted camera behind [BleLink]. Notifications are queued as the
/// writes that cause them arrive, so [next] never has to wait.
class FakeBleLink implements BleLink {
  FakeBleLink({
    this.access = true,
    List<FujiAdvert>? adverts,
    this.bonded = true,
    this.bondResult = true,
    List<String>? services,
    Uint8List? status,
    this.authFailures = 0,
    List<int>? backupAnswers,
    Uint8List? wire,
    this.sum,
    this.rejectIds = const {},
  }) : adverts = adverts ?? [camera()],
       services = services ?? [FujiGatt.connectedDevice, FujiGatt.file],
       status = status ?? Uint8List.fromList([0x07, 0x96, 0x00, 0x00]),
       backupAnswers = backupAnswers ?? [FileTransfer.ready],
       wire = wire ?? Uint8List.fromList(ZLibEncoder().convert(settingsFile()));

  static FujiAdvert camera({
    String address = 'AA:BB',
    FujiPairing pairing = FujiPairing.secure,
    bool bonded = true,
  }) => FujiAdvert(
    address: address,
    name: 'X-T5_1234',
    pairing: pairing,
    tag: pairing == FujiPairing.secure ? 'ABCDE' : '',
    bonded: bonded,
  );

  final bool access;
  final List<FujiAdvert> adverts;
  bool bonded;
  final bool bondResult;
  final List<String> services;
  final Uint8List status;
  int authFailures;
  final List<int> backupAnswers;
  final Uint8List wire;
  final int? sum;

  /// Identification values the camera refuses (drops the write).
  final Set<int> rejectIds;

  final log = <String>[];
  final writes = <(String, List<int>)>[];
  final subscribed = <String>{};
  var connected = false;
  var connects = 0;
  var bonds = 0;

  final _queues = <String, Queue<Uint8List>>{};
  List<Uint8List> _chunks = const [];
  var _answer = 0;

  void _notify(GattChar c, List<int> value) =>
      _queues.putIfAbsent(c.uuid, Queue.new).add(Uint8List.fromList(value));

  void _ensureConnected() {
    if (!connected) {
      throw const BleException('notConnected', 'not connected');
    }
  }

  @override
  Future<bool> requestAccess() async => access;

  /// Answers [requestEnable].
  bool enableResult = true;
  var enableRequests = 0;
  var settingsOpened = 0;

  @override
  Future<bool> requestEnable() async {
    enableRequests++;
    return enableResult;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  /// Thrown by [scan] when set (Bluetooth off, and so on).
  BleException? scanError;

  @override
  Future<List<FujiAdvert>> scan(Duration timeout) async {
    if (scanError case final error?) throw error;
    return adverts;
  }

  @override
  Future<bool> isBonded(String address) async => bonded;

  @override
  Future<bool> bond(String address) async {
    bonds++;
    bonded = bondResult;
    return bondResult;
  }

  @override
  Future<List<String>> connect(String address) async {
    connects++;
    connected = true;
    _queues.clear();
    log.add('connect');
    return services;
  }

  @override
  Future<Uint8List> read(GattChar c) async {
    _ensureConnected();
    log.add('read ${c.name}');
    if (c == FujiGatt.identification) {
      if (authFailures > 0) {
        authFailures--;
        throw const BleException('gatt', 'auth', status: 137);
      }
      return status;
    }
    if (c == FujiGatt.partialData) {
      final chunk = _chunks.first;
      _chunks = _chunks.sublist(1);
      _notify(FujiGatt.transactionState, [
        if (_chunks.isEmpty) FileTransfer.stateFileFinished else 2,
        0,
      ]);
      return chunk;
    }
    if (c == FujiGatt.fileInformation) {
      return Uint8List.fromList([
        ...'backup.dat'.codeUnits,
        ...List.filled(30, 0),
        ...FileTransfer.le32(settingsFile().length),
      ]);
    }
    return Uint8List(0);
  }

  @override
  Future<void> write(GattChar c, List<int> value) async {
    _ensureConnected();
    writes.add((c.name, List.of(value)));
    log.add('write ${c.name} $value');
    if (c == FujiGatt.identification &&
        rejectIds.contains(FileTransfer.u32(value))) {
      connected = false;
      throw const BleException('notConnected', 'dropped');
    }
    if (c == FujiGatt.backupRequest) {
      final answer = backupAnswers[_answer.clamp(0, backupAnswers.length - 1)];
      _answer++;
      if (answer >= 0) _notify(FujiGatt.backupState, [answer, 0]);
    } else if (c == FujiGatt.fileIndex) {
      _chunks = chunksOf(wire, sum: sum);
      _notify(FujiGatt.transactionState, [FileTransfer.stateStart, 0]);
    } else if (c == FujiGatt.transferResult &&
        FileTransfer.u16(value) == FileTransfer.resultSuccess) {
      _notify(FujiGatt.transactionState, [
        FileTransfer.stateProcessFinished,
        0,
      ]);
    }
  }

  @override
  Future<void> subscribe(GattChar c, {bool enable = true}) async {
    _ensureConnected();
    log.add('${enable ? 'subscribe' : 'unsubscribe'} ${c.name}');
    enable ? subscribed.add(c.name) : subscribed.remove(c.name);
  }

  @override
  Future<Uint8List?> next(GattChar c, Duration timeout) async {
    _ensureConnected();
    final queue = _queues[c.uuid];
    return queue == null || queue.isEmpty ? null : queue.removeFirst();
  }

  @override
  void drain(GattChar c) => _queues[c.uuid]?.clear();

  @override
  Future<void> get disconnected async {}

  @override
  Future<void> disconnect() async {
    connected = false;
    log.add('disconnect');
  }
}
