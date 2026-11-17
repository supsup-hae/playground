import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/sync/remote_library.dart';

void main() {
  group('fetchAllPages', () {
    for (final (total, pages) in [
      (999, [(0, 999)]),
      (1000, [(0, 999), (1000, 1999)]),
      (1001, [(0, 999), (1000, 1999)]),
    ]) {
      test('$total 행은 $pages 범위로 나눠 받아 순서대로 모두 돌려준다', () async {
        final remote = List.generate(total, (i) => i);
        final asked = <(int, int)>[];

        final rows = await fetchAllPages((from, to) async {
          asked.add((from, to));
          return remote.sublist(from, to < total ? to + 1 : total);
        });

        expect(asked, pages);
        expect(rows, remote);
      });
    }

    test('두 번째 페이지가 실패하면 받은 데까지 돌려주지 않고 실패를 전한다', () async {
      var calls = 0;

      await expectLater(
        fetchAllPages((from, to) async {
          if (++calls == 2) throw const SocketException('offline');
          return List.filled(supabasePageSize, 0);
        }),
        throwsA(isA<SocketException>()),
      );
      expect(calls, 2);
    });
  });

  group('upsertInChunks', () {
    for (final (total, sizes) in [
      (0, <int>[]),
      (999, [999]),
      (1000, [1000]),
      (1001, [1000, 1]),
    ]) {
      test('$total 행은 $sizes 개씩 순서대로 올린다', () async {
        final rows = List.generate(total, (i) => i);
        final sent = <List<int>>[];

        await upsertInChunks(rows, (chunk) async => sent.add(chunk));

        expect(sent.map((c) => c.length), sizes);
        expect(sent.expand((c) => c), rows);
      });
    }

    test('두 번째 청크가 실패하면 실패를 전하고 그다음 청크는 보내지 않는다', () async {
      final rows = List.generate(supabasePageSize * 2 + 500, (i) => i);
      var calls = 0;

      await expectLater(
        upsertInChunks(rows, (chunk) async {
          if (++calls == 2) throw const SocketException('offline');
        }),
        throwsA(isA<SocketException>()),
      );
      expect(calls, 2);
    });
  });
}
