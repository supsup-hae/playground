// Prints where two camera settings backups (`camera-*.dat`) differ, to find
// where a custom setting slot lives (phase 7b). Zlib files as the camera
// sends them are unpacked first.
//
// dart run tool/backup_diff.dart <a.dat> <b.dat>
//
// The files hold the camera serial and Wi-Fi details: keep them and this
// output out of the repository.
import 'dart:io';

import 'package:recipe_slot_manager/ble/backup_diff.dart';
import 'package:recipe_slot_manager/ble/file_transfer.dart';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('사용법: dart run tool/backup_diff.dart <a.dat> <b.dat>');
    exit(64);
  }
  final SettingsFile a, b;
  try {
    a = SettingsFile.fromWire(File(args[0]).readAsBytesSync());
    b = SettingsFile.fromWire(File(args[1]).readAsBytesSync());
  } on FormatException catch (e) {
    stderr.writeln('설정 파일이 아닙니다: ${e.message}');
    exit(1);
  } on FileSystemException catch (e) {
    stderr.writeln('읽지 못했습니다: ${e.path} ${e.message}');
    exit(1);
  }
  stdout.writeln(
    'A ${a.model} ${a.bytes.length} bytes · B ${b.model} ${b.bytes.length} bytes',
  );
  final ranges = diffRanges(a.bytes, b.bytes);
  for (final r in ranges) {
    stdout.writeln(describeRange(r));
  }
  stdout.writeln('${ranges.length} ranges');
}
