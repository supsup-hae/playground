import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';

Recipe _recipe(Map<String, double> values) =>
    Recipe(id: 'r', name: 'r', values: values, updatedAt: DateTime.utc(2026));

Widget _host(Widget child, {bool reduced = false}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduced),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  ),
);

const _colors = <Color?>[Colors.blue, Colors.red, null, null, null, null, null];

void main() {
  test('filmColor follows the film simulation; empty slot is null', () {
    expect(filmColor(null), isNull);
    expect(
      filmColor(_recipe({'filmSimulation': 0x01})),
      const Color(0xFF3F6FA8),
    );
    expect(
      filmColor(_recipe({'filmSimulation': 0x10})),
      const Color(0xFF3E8A8A),
    );
    expect(filmColor(_recipe(const {})), FilmCanister.unknownFilm);
    // Every ACROS variant is the same grey.
    expect(
      filmColor(_recipe({'filmSimulation': 0x0D})),
      filmColor(_recipe({'filmSimulation': 0x0C})),
    );
  });

  test('a picked colour (P1) wins over the film colour', () {
    final picked = Recipe(
      id: 'r',
      name: 'r',
      values: const {'filmSimulation': 0x01},
      color: 0x123456,
      updatedAt: DateTime.utc(2026),
    );
    expect(filmColor(picked), const Color(0xFF123456));
    expect(filmDefaultColor(picked.values), const Color(0xFF3F6FA8));
  });

  testWidgets('picking lights the canister over 320ms, once', (tester) async {
    await tester.pumpWidget(_host(FilmCanister(colors: _colors)));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(
      _host(FilmCanister(colors: _colors, selected: true)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(FilmCanister.lightUp);
    expect(tester.hasRunningAnimations, isFalse);

    // Going off is at once.
    await tester.pumpWidget(_host(FilmCanister(colors: _colors)));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('with reduce motion picking lights it at once', (tester) async {
    await tester.pumpWidget(
      _host(FilmCanister(colors: _colors), reduced: true),
    );
    await tester.pumpWidget(
      _host(FilmCanister(colors: _colors, selected: true), reduced: true),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('FocusDim fades, shrinks and softens the others', (tester) async {
    const box = SizedBox(width: 40, height: 40);
    await tester.pumpWidget(
      _host(const FocusDim(state: FocusDimState.dimmed, child: box)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Opacity>(find.byType(Opacity)).opacity,
      closeTo(0.45, 1e-6),
    );
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(tester.getSize(find.byType(SizedBox)).width, 40);
    expect(tester.getRect(find.byType(SizedBox)).width, closeTo(38.8, 0.01));

    await tester.pumpWidget(
      _host(
        const FocusDim(state: FocusDimState.dimmed, fadeOnly: true, child: box),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ImageFiltered), findsNothing);
    expect(tester.getRect(find.byType(SizedBox)).width, 40);

    await tester.pumpWidget(
      _host(
        const FocusDim(state: FocusDimState.dimmed, child: box),
        reduced: true,
      ),
    );
    await tester.pump();
    expect(find.byType(ImageFiltered), findsNothing, reason: '줄인 움직임은 흐림 없음');
  });
}
