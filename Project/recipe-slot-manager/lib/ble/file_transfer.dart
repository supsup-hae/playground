import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// The camera's Bluetooth file transfer (service `af854c2e`), as the
/// settings backup uses it. Byte layouts from fujikit §3.6 and Fuji_Remote
/// `FileTransfer.kt` (both MIT).
abstract final class FileTransfer {
  /// Bytes per chunk the camera is asked for.
  static const partialSize = 120;

  /// Backup request value for the camera settings.
  static const requestSettings = 1;

  /// Backup state value: ready to send.
  static const ready = 1;

  /// Transaction states.
  static const stateError = 0;
  static const stateStart = 1;
  static const stateTransferring = 2;
  static const stateFileFinished = 3;
  static const stateProcessFinished = 4;
  static const stateTransferFinished = 5;

  /// Transfer result values.
  static const resultFail = 0;
  static const resultSuccess = 1;
  static const resultCancel = 2;
  static const resultFinish = 3;

  /// Sequence of the last chunk, whose data ends with the u16 sum.
  static const lastSequence = 0xFFFF;

  static const _chunkHeader = 6;
  static const _nameField = 40;
  static const _infoSize = 44;

  static int? u16(List<int>? v) =>
      v == null || v.length < 2 ? null : v[0] | (v[1] << 8);

  static int? u32(List<int>? v, [int offset = 0]) =>
      v == null || v.length < offset + 4
      ? null
      : v[offset] |
            (v[offset + 1] << 8) |
            (v[offset + 2] << 16) |
            (v[offset + 3] << 24);

  static Uint8List le16(int v) =>
      Uint8List.fromList([v & 0xFF, (v >> 8) & 0xFF]);

  static Uint8List le32(int v) => Uint8List.fromList([
    v & 0xFF,
    (v >> 8) & 0xFF,
    (v >> 16) & 0xFF,
    (v >> 24) & 0xFF,
  ]);

  /// The first u16 of a state value (some cameras send one byte).
  static int? stateCode(List<int>? v) =>
      u16(v) ?? (v == null || v.isEmpty ? null : v[0]);

  /// One chunk: u16 sequence, u32 length, then that many bytes.
  static ({int sequence, Uint8List data}) parseChunk(Uint8List value) {
    if (value.length < _chunkHeader) {
      throw FileTransferException('조각이 너무 짧습니다 (${value.length}바이트)');
    }
    final length = u32(value, 2)!;
    if (length > value.length - _chunkHeader) {
      throw FileTransferException(
        '조각 길이가 맞지 않습니다 ($length / ${value.length - _chunkHeader})',
      );
    }
    return (
      sequence: u16(value)!,
      data: Uint8List.sublistView(value, _chunkHeader, _chunkHeader + length),
    );
  }

  /// File information: the name (NUL padded) and the size. The camera gives
  /// the size of the unpacked file, not of the bytes sent (fujikit §3.6).
  static ({String name, int size})? parseInfo(List<int>? v) {
    if (v == null || v.length < _infoSize) return null;
    final end = v.sublist(0, _nameField).indexOf(0);
    return (
      name: utf8.decode(
        v.sublist(0, end < 0 ? _nameField : end),
        allowMalformed: true,
      ),
      size: u32(v, _nameField)!,
    );
  }

  /// The byte sum the camera appends to the last chunk.
  static int checksum(List<int> data) =>
      data.fold<int>(0, (sum, b) => sum + b) & 0xFFFF;
}

class FileTransferException implements Exception {
  const FileTransferException(this.message);

  final String message;

  @override
  String toString() => 'FileTransferException: $message';
}

/// Joins the chunks of one download and checks the sum on the last one.
class FileAssembler {
  final _out = BytesBuilder(copy: false);
  var _sum = 0;
  int? _expected;
  var _complete = false;

  bool get isComplete => _complete;
  int get received => _out.length;

  void add(({int sequence, Uint8List data}) chunk) {
    if (_complete) throw const FileTransferException('마지막 조각 뒤에 조각이 더 왔습니다');
    var data = chunk.data;
    if (chunk.sequence == FileTransfer.lastSequence) {
      _complete = true;
      if (data.length >= 2) {
        _expected = FileTransfer.u16(data.sublist(data.length - 2));
        data = Uint8List.sublistView(data, 0, data.length - 2);
      }
    }
    _out.add(data);
    _sum += data.fold<int>(0, (s, b) => s + b);
  }

  /// The joined bytes; throws when the sum does not match.
  Uint8List finish() {
    final actual = _sum & 0xFFFF;
    if (_expected case final expected? when expected != actual) {
      throw FileTransferException(
        '합계가 맞지 않습니다 (받음 ${_hex(actual)}, 카메라 ${_hex(expected)})',
      );
    }
    return _out.takeBytes();
  }

  static String _hex(int v) =>
      v.toRadixString(16).toUpperCase().padLeft(4, '0');
}

/// A camera settings file (`FUJIFILMX-BACKUP`), unpacked.
class SettingsFile {
  SettingsFile._(this.bytes, this.model);

  /// Unpacks what the camera sent: a zlib stream (X100VI, fujikit §3.6) or,
  /// if it is not one, the plain file. Throws [FormatException] when the
  /// result is not a settings file.
  factory SettingsFile.fromWire(Uint8List wire) {
    var bytes = wire;
    if (wire.length > 2 && wire[0] == 0x78) {
      bytes = Uint8List.fromList(ZLibDecoder().convert(wire));
    }
    if (bytes.length < 0x34 ||
        ascii.decode(bytes.sublist(0, 16), allowInvalid: true) != magic) {
      throw const FormatException('카메라 설정 파일 형식이 아닙니다');
    }
    final modelBytes = bytes.sublist(0x14, 0x34);
    final end = modelBytes.indexOf(0);
    final model = ascii
        .decode(
          modelBytes.sublist(0, end < 0 ? modelBytes.length : end),
          allowInvalid: true,
        )
        .trim();
    return SettingsFile._(bytes, model);
  }

  static const magic = 'FUJIFILMX-BACKUP';

  final Uint8List bytes;

  /// The model at 0x14, e.g. `X-T5`.
  final String model;
}
