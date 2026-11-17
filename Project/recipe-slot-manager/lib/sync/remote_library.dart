import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// PostgREST 가 한 번에 돌려주는 최대 행 수. 조회와 업서트 모두 이 크기씩 나눈다.
const supabasePageSize = 1000;

/// Calls [fetchPage] with inclusive row ranges of [supabasePageSize] rows
/// until a page comes back short, and returns every row in order.
Future<List<T>> fetchAllPages<T>(
  Future<List<T>> Function(int from, int to) fetchPage,
) async {
  final rows = <T>[];
  for (var from = 0; ; from += supabasePageSize) {
    final page = await fetchPage(from, from + supabasePageSize - 1);
    rows.addAll(page);
    if (page.length < supabasePageSize) return rows;
  }
}

/// Passes [rows] to [upsert] in order, [supabasePageSize] at a time, and
/// stops at the first chunk that fails.
Future<void> upsertInChunks<T>(
  List<T> rows,
  Future<void> Function(List<T> chunk) upsert,
) async {
  for (var from = 0; from < rows.length; from += supabasePageSize) {
    await upsert(rows.skip(from).take(supabasePageSize).toList());
  }
}

/// [table] 에서 [orderBy] 순으로 모든 행의 `body` 를 페이지 단위로 받아 온다.
Future<List<Object?>> fetchSupabaseBodies(
  SupabaseClient client,
  String table, {
  required String orderBy,
}) async => [
  for (final row in await fetchAllPages(
    (from, to) =>
        client.from(table).select('body').order(orderBy).range(from, to),
  ))
    row['body'],
];

/// [rows] 를 [supabasePageSize] 개씩 나누어 [table] 에 업서트한다.
Future<void> upsertSupabaseChunked(
  SupabaseClient client,
  String table,
  List<Map<String, Object?>> rows, {
  required String onConflict,
  bool ignoreDuplicates = false,
}) => upsertInChunks(
  rows,
  (chunk) => client
      .from(table)
      .upsert(
        chunk,
        onConflict: onConflict,
        ignoreDuplicates: ignoreDuplicates,
      ),
);

/// 원격에서 받은 행의 body. 형식 검사는 동기화 서비스가 한다.
final class RemoteChanges {
  const RemoteChanges({required this.recipes, required this.loadouts});

  final List<Object?> recipes;
  final List<Object?> loadouts;
}

/// 로그인한 사용자의 원격 보관함.
abstract interface class RemoteLibrary {
  /// 사용자의 모든 행. 삭제 표시가 있는 행도 포함한다.
  Future<RemoteChanges> fetchAll();

  /// id 가 같은 행은 덮어쓴다.
  Future<void> upsert({
    required List<Recipe> recipes,
    required List<Loadout> loadouts,
  });

  /// Bodies of every recipe version row.
  Future<List<Object?>> fetchVersions();

  /// Versions never change, so rows with the same key are left as they are.
  Future<void> upsertVersions(List<RecipeVersion> versions);
}

/// `supabase/setup.sql` 의 `recipes`·`loadouts` 테이블을 쓰는 구현. 행의 `user_id` 는
/// 서버 기본값(auth.uid())과 RLS 가 정한다.
class SupabaseRemoteLibrary implements RemoteLibrary {
  SupabaseRemoteLibrary(this._client);

  final SupabaseClient _client;

  @override
  Future<RemoteChanges> fetchAll() async => RemoteChanges(
    recipes: await fetchSupabaseBodies(_client, 'recipes', orderBy: 'id'),
    loadouts: await fetchSupabaseBodies(_client, 'loadouts', orderBy: 'id'),
  );

  @override
  Future<void> upsert({
    required List<Recipe> recipes,
    required List<Loadout> loadouts,
  }) async {
    await upsertSupabaseChunked(_client, 'recipes', [
      for (final r in recipes) _row(r.id, r.toJson(), r.updatedAt, r.deletedAt),
    ], onConflict: 'user_id,id');
    await upsertSupabaseChunked(_client, 'loadouts', [
      for (final l in loadouts)
        _row(l.id, l.toJson(), l.updatedAt, l.deletedAt),
    ], onConflict: 'user_id,id');
  }

  /// `supabase/recipe-versions.sql` 의 `recipe_versions` 테이블.
  @override
  Future<List<Object?>> fetchVersions() =>
      fetchSupabaseBodies(_client, 'recipe_versions', orderBy: 'key');

  @override
  Future<void> upsertVersions(List<RecipeVersion> versions) =>
      upsertSupabaseChunked(
        _client,
        'recipe_versions',
        [
          for (final v in versions)
            {
              'key': v.key,
              'body': v.toJson(),
              'saved_at': v.savedAt.toUtc().toIso8601String(),
            },
        ],
        onConflict: 'user_id,key',
        ignoreDuplicates: true,
      );

  static Map<String, Object?> _row(
    String id,
    Map<String, dynamic> body,
    DateTime updatedAt,
    DateTime? deletedAt,
  ) => {
    'id': id,
    'body': body,
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
  };
}
