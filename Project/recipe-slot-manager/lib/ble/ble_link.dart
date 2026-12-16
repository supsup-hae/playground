import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/ble/fuji_gatt.dart';
import 'package:recipe_slot_manager/util/serial_queue.dart';

/// A Bluetooth step failed. [code] is the platform's: `denied`, `disabled`,
/// `unsupported`, `notConnected`, `busy`, `timeout`, `missing`, `gatt`,
/// `scanFailed`. [status] is the ATT status of a refused `gatt` operation.
class BleException implements Exception {
  const BleException(this.code, this.message, {this.status});

  final String code;
  final String message;
  final int? status;

  /// The link is not encrypted with a bond yet: the user may still be
  /// comparing the 6-digit code (insufficient authentication or encryption).
  bool get isAuth => code == 'gatt' && const {5, 15, 137}.contains(status);

  @override
  String toString() =>
      'BleException($code${status == null ? '' : ' $status'}): $message';
}

/// The GATT operations phase 7a needs, one at a time. [ChannelBleLink] runs
/// them on Android; tests use a fake camera.
abstract interface class BleLink {
  Future<bool> requestAccess();

  /// Asks the system to turn Bluetooth on; true once it is on.
  Future<bool> requestEnable();

  /// Opens this app's page in the system settings, where a permission the
  /// user refused for good can still be allowed.
  Future<void> openSettings();

  /// Fujifilm cameras heard within [timeout].
  Future<List<FujiAdvert>> scan(Duration timeout);

  Future<bool> isBonded(String address);

  /// Bonds with the camera (the 6-digit comparison); true once bonded.
  Future<bool> bond(String address);

  /// Opens the link and returns the UUIDs of the camera's services.
  Future<List<String>> connect(String address);

  Future<Uint8List> read(GattChar c);
  Future<void> write(GattChar c, List<int> value);
  Future<void> subscribe(GattChar c, {bool enable = true});

  /// The next value the camera pushes on [c] since it was subscribed or
  /// [drain]ed, or null after [timeout]. Throws once the link drops.
  Future<Uint8List?> next(GattChar c, Duration timeout);

  /// Forgets values already queued for [c].
  void drain(GattChar c);

  /// Completes when the link drops.
  Future<void> get disconnected;

  Future<void> disconnect();
}

/// [BleLink] over `recipe_slot_manager/ble` (Android `BleChannel.kt`).
class ChannelBleLink implements BleLink {
  ChannelBleLink([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel('recipe_slot_manager/ble') {
    _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;

  /// The platform runs one GATT operation at a time.
  final _calls = SerialQueue();
  final _queues = <String, Queue<Uint8List>>{};
  final _waiters = <String, Completer<Uint8List?>>{};
  var _dropped = Completer<void>();

  Future<Object?> _onCall(MethodCall call) async {
    final args = (call.arguments as Map?) ?? const {};
    switch (call.method) {
      case 'value':
        final uuid = (args['char']! as String).toLowerCase();
        final value = args['value']! as Uint8List;
        final waiter = _waiters.remove(uuid);
        if (waiter != null) {
          waiter.complete(value);
        } else {
          _queues.putIfAbsent(uuid, Queue.new).add(value);
        }
      case 'disconnected':
        _drop(
          BleException(
            'notConnected',
            '카메라 연결이 끊겼습니다',
            status: args['status'] as int?,
          ),
        );
    }
    return null;
  }

  void _drop(BleException error) {
    for (final waiter in _waiters.values) {
      waiter.completeError(error);
    }
    _waiters.clear();
    _queues.clear();
    if (!_dropped.isCompleted) _dropped.complete();
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) =>
      _calls.run(() async {
        try {
          return await _channel.invokeMethod<T>(method, args);
        } on PlatformException catch (e) {
          throw BleException(
            e.code,
            e.message ?? e.code,
            status: e.details is int ? e.details as int : null,
          );
        }
      });

  Map<String, Object?> _char(GattChar c) => {
    'service': c.service,
    'char': c.uuid,
  };

  @override
  Future<bool> requestAccess() async =>
      await _invoke<bool>('requestAccess') ?? false;

  @override
  Future<bool> requestEnable() async =>
      await _invoke<bool>('requestEnable') ?? false;

  @override
  Future<void> openSettings() => _invoke<void>('openSettings');

  @override
  Future<List<FujiAdvert>> scan(Duration timeout) async {
    final rows =
        await _invoke<List<Object?>>('scan', {
          'timeoutMs': timeout.inMilliseconds,
        }) ??
        const [];
    return [for (final row in rows) FujiAdvert.fromScan(row! as Map)];
  }

  @override
  Future<bool> isBonded(String address) async =>
      await _invoke<bool>('bonded', {'address': address}) ?? false;

  @override
  Future<bool> bond(String address) async =>
      await _invoke<bool>('bond', {'address': address}) ?? false;

  @override
  Future<List<String>> connect(String address) async {
    _queues.clear();
    if (_dropped.isCompleted) _dropped = Completer<void>();
    final services =
        await _invoke<List<Object?>>('connect', {'address': address}) ??
        const [];
    return [for (final s in services) (s! as String).toLowerCase()];
  }

  @override
  Future<Uint8List> read(GattChar c) async =>
      await _invoke<Uint8List>('read', _char(c)) ?? Uint8List(0);

  @override
  Future<void> write(GattChar c, List<int> value) =>
      _invoke<void>('write', {..._char(c), 'value': Uint8List.fromList(value)});

  @override
  Future<void> subscribe(GattChar c, {bool enable = true}) {
    _queues.putIfAbsent(c.uuid, Queue.new);
    return _invoke<void>('subscribe', {..._char(c), 'enable': enable});
  }

  @override
  Future<Uint8List?> next(GattChar c, Duration timeout) {
    if (_dropped.isCompleted) {
      return Future.error(
        const BleException('notConnected', '카메라와 연결돼 있지 않습니다'),
      );
    }
    final queued = _queues[c.uuid];
    if (queued != null && queued.isNotEmpty) {
      return Future.value(queued.removeFirst());
    }
    final waiter = Completer<Uint8List?>();
    _waiters[c.uuid] = waiter;
    return waiter.future.timeout(
      timeout,
      onTimeout: () {
        if (identical(_waiters[c.uuid], waiter)) _waiters.remove(c.uuid);
        return null;
      },
    );
  }

  @override
  void drain(GattChar c) => _queues[c.uuid]?.clear();

  @override
  Future<void> get disconnected => _dropped.future;

  @override
  Future<void> disconnect() async {
    await _invoke<void>('disconnect');
    _drop(const BleException('notConnected', '연결을 닫았습니다'));
  }
}
