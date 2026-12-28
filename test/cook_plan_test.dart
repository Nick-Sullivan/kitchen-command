import 'package:cooking_app/recipes/cook_plan.dart';
import 'package:cooking_app/recipes/recipe.dart';
import 'package:flutter_test/flutter_test.dart';

Recipe dish(String title, List<String> steps) => Recipe(
  id: title,
  title: title,
  // Not used: only the times in the steps are.
  totalTime: const Duration(minutes: 90),
  ingredients: const ['salt'],
  stepGroups: [StepGroup(steps: steps)],
  savedAt: DateTime(2026, 1, 1),
);

/// The plan as text: timers as minutes, steps as "Recipe: step".
List<Object> plan(List<Recipe> recipes) => [
  for (final item in planCook(recipes))
    switch (item) {
      CookTimer() => item.length.inMinutes,
      CookStep() => '${item.title}: ${item.text}',
    },
];

final kiev = dish('Kiev', ['Bake for 25 mins']);
final broccolini = dish('Broccolini', [
  'Oil and salt',
  'Bake 12 mins',
  'Serve',
]);

void main() {
  test('one timer until the side goes in, one until it\'s all done', () {
    expect(plan([kiev, broccolini]), [
      'Broccolini: Oil and salt',
      'Kiev: Bake for 25 mins',
      13,
      'Broccolini: Bake 12 mins',
      12,
      'Broccolini: Serve',
    ]);
  });

  test('the same time goes in together, with one timer', () {
    expect(
      plan([
        kiev,
        dish('Parsnips', ['Bake for 25 mins']),
      ]),
      ['Kiev, Parsnips: Bake for 25 mins', 25],
    );
  });

  test('only the same method and time share a step', () {
    expect(
      plan([
        kiev,
        dish('Carrots', ['Oil', 'bake 25 minutes.', 'Honey']),
        dish('Rice', ['Simmer for 25 mins']),
        dish('Pie', ['Bake at 180C for 25 mins']),
        broccolini,
      ]),
      [
        'Carrots: Oil',
        'Broccolini: Oil and salt',
        'Kiev, Carrots: Bake for 25 mins',
        'Rice: Simmer for 25 mins',
        'Pie: Bake at 180C for 25 mins',
        13,
        'Broccolini: Bake 12 mins',
        12,
        'Carrots: Honey',
        'Broccolini: Serve',
      ],
    );
  });

  test('a longer side starts before the main', () {
    expect(
      plan([
        kiev,
        dish('Spuds', ['Boil 10 mins', 'Drain', 'Roast 40 mins']),
        dish('Beans', ['Steam for 4 mins', 'Butter']),
      ]),
      [
        'Spuds: Boil 10 mins',
        10,
        'Spuds: Drain',
        'Spuds: Roast 40 mins',
        15,
        'Kiev: Bake for 25 mins',
        21,
        'Beans: Steam for 4 mins',
        4,
        'Beans: Butter',
      ],
    );
  });

  test('no times, no timers', () {
    expect(
      plan([
        dish('Salad', ['Chop', 'Toss']),
      ]),
      [
        'Salad: Chop', 'Salad: Toss', //
      ],
    );
    expect(
      plan([
        dish('Salad', ['Chop']),
        kiev,
      ]),
      ['Salad: Chop', 'Kiev: Bake for 25 mins', 25],
    );
  });

  test('a timer is labelled with what to do when it goes off', () {
    final labels = [
      for (final t in planCook([kiev, broccolini]).whereType<CookTimer>())
        t.label,
    ];
    expect(labels, ['Broccolini: Bake 12 mins', 'Kiev, Broccolini']);
  });
}
