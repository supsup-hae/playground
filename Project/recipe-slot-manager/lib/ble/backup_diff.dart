import 'dart:typed_data';

/// One run of bytes that differ between two settings files.
typedef ByteRange = ({int offset, Uint8List a, Uint8List b});

/// The runs where [a] and [b] differ. Runs closer than [gap] bytes are
/// joined, so a changed u32 shows as one run. Bytes past the shorter file
/// count as different (the shorter side is empty there).
List<ByteRange> diffRanges(List<int> a, List<int> b, {int gap = 4}) {
  final length = a.length > b.length ? a.length : b.length;
  bool differs(int i) => i >= a.length || i >= b.length || a[i] != b[i];
  final out = <ByteRange>[];
  var i = 0;
  while (i < length) {
    if (!differs(i)) {
      i++;
      continue;
    }
    final start = i;
    var end = i + 1;
    var same = 0;
    for (var j = end; j < length && same < gap; j++) {
      if (differs(j)) {
        end = j + 1;
        same = 0;
      } else {
        same++;
      }
    }
    Uint8List slice(List<int> v) => Uint8List.fromList(
      v.length <= start ? const [] : v.sublist(start, end.clamp(0, v.length)),
    );
    out.add((offset: start, a: slice(a), b: slice(b)));
    i = end;
  }
  return out;
}

/// `0x01A4  12 bytes  00 01 02 … → 00 05 02 …`, at most [shown] bytes a side.
String describeRange(ByteRange r, {int shown = 16}) {
  String hex(Uint8List v) {
    final head = v.take(shown).map((b) => b.toRadixString(16).padLeft(2, '0'));
    return [...head, if (v.length > shown) '…'].join(' ');
  }

  final size = r.a.length > r.b.length ? r.a.length : r.b.length;
  return '0x${r.offset.toRadixString(16).toUpperCase().padLeft(4, '0')}  '
      '$size bytes  ${hex(r.a)} → ${hex(r.b)}';
}
