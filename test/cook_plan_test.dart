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
List<Object> plan(List<Recipe> recipes, {List<StepPlace> order = const []}) =>
    describe(planCook(recipes, order: order));

List<Object> describe(List<CookItem> items) => [
  for (final item in items)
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

  group('your order', () {
    final beans = dish('Beans', ['Steam for 4 mins', 'Butter']);

    /// The order after moving the step that reads [step] to [to].
    List<StepPlace> move(
      List<Recipe> recipes,
      String step,
      int to, [
      List<StepPlace> order = const [],
    ]) {
      final items = planCook(recipes, order: order);
      final from = items
          .whereType<CookStep>()
          .map((s) => '${s.title}: ${s.text}')
          .toList()
          .indexOf(step);
      return moveStep(items, from, to, order);
    }

    test('a step put below another goes after its timer', () {
      final order = move([kiev, broccolini], 'Broccolini: Oil and salt', 1);
      expect(plan([kiev, broccolini], order: order), [
        'Kiev: Bake for 25 mins',
        13,
        'Broccolini: Oil and salt',
        'Broccolini: Bake 12 mins',
        12,
        'Broccolini: Serve',
      ]);
    });

    test('nothing comes between a timed step and its timer', () {
      final order = move([kiev, broccolini], 'Kiev: Bake for 25 mins', 0);
      expect(plan([kiev, broccolini], order: order), plan([kiev, broccolini]));
    });

    test('a timed step starts where it\'s put, and the timers fit', () {
      final all = [kiev, broccolini, beans];
      final order = move(all, 'Beans: Steam for 4 mins', 2);
      expect(plan(all, order: order), [
        'Broccolini: Oil and salt',
        'Kiev: Bake for 25 mins',
        13,
        'Beans: Steam for 4 mins',
        'Broccolini: Bake 12 mins',
        4,
        'Beans: Butter',
        8,
        'Broccolini: Serve',
      ]);
      // Below the butter and its timer is where it came from.
      final back = move(all, 'Beans: Steam for 4 mins', 4, order);
      expect(plan(all, order: back), [
        'Broccolini: Oil and salt',
        'Kiev: Bake for 25 mins',
        13,
        'Broccolini: Bake 12 mins',
        8,
        'Beans: Steam for 4 mins',
        4,
        'Beans: Butter',
        'Broccolini: Serve',
      ]);
    });

    test('a timed step can go back in two goes', () {
      final all = [kiev, broccolini, beans];
      const steam = 'Beans: Steam for 4 mins';
      var order = move(all, steam, 2);
      order = move(all, steam, 3, order);
      expect(plan(all, order: order).sublist(3), [
        'Broccolini: Bake 12 mins',
        4,
        steam,
        4,
        'Beans: Butter',
        4,
        'Broccolini: Serve',
      ]);
      order = move(all, steam, 4, order);
      expect(plan(all, order: order).sublist(3), [
        'Broccolini: Bake 12 mins',
        8,
        steam,
        4,
        'Beans: Butter',
        'Broccolini: Serve',
      ]);
    });

    test('put last, it starts when the rest is done', () {
      final all = [kiev, broccolini, beans];
      final order = move(all, 'Beans: Steam for 4 mins', 5);
      expect(plan(all, order: order), [
        'Broccolini: Oil and salt',
        'Kiev: Bake for 25 mins',
        13,
        'Broccolini: Bake 12 mins',
        12,
        'Broccolini: Serve',
        'Beans: Steam for 4 mins',
        4,
        'Beans: Butter',
      ]);
    });

    test('there\'s no wait while nothing\'s cooking', () {
      final order = move([kiev, broccolini], 'Kiev: Bake for 25 mins', 2);
      expect(plan([kiev, broccolini], order: order), [
        'Broccolini: Oil and salt',
        'Broccolini: Bake 12 mins',
        12,
        'Broccolini: Serve',
        'Kiev: Bake for 25 mins',
        25,
      ]);
    });

    test('later steps of its recipe wait for it', () {
      final spuds = dish('Spuds', ['Boil 10 mins', 'Drain', 'Roast 40 mins']);
      final all = [kiev, spuds];
      final order = move(all, 'Spuds: Boil 10 mins', 2);
      expect(plan(all, order: order), [
        'Spuds: Boil 10 mins',
        'Kiev: Bake for 25 mins',
        10,
        'Spuds: Drain',
        'Spuds: Roast 40 mins',
        15,
        25,
      ]);
      final late = move(all, 'Spuds: Boil 10 mins', 3);
      expect(plan(all, order: late), [
        'Kiev: Bake for 25 mins',
        25,
        'Spuds: Boil 10 mins',
        10,
        'Spuds: Drain',
        'Spuds: Roast 40 mins',
        40,
      ]);
    });

    test('a timer says what\'s done if no step does', () {
      final peas = dish('Peas', ['Boil 5 mins']);
      final order = move([kiev, peas], 'Peas: Boil 5 mins', 0);
      final items = planCook([kiev, peas], order: order);
      expect(describe(items), [
        'Peas: Boil 5 mins',
        'Kiev: Bake for 25 mins',
        5,
        20,
      ]);
      final timers = items.whereType<CookTimer>().toList();
      expect(timers.map((t) => t.label), ['Peas', 'Kiev, Peas']);
      expect(timers.map((t) => t.finished), [
        ['Peas'],
        isEmpty,
      ]);
    });

    test('moved to the same time as its like, they share a step', () {
      final carrots = dish('Carrots', ['Bake for 25 mins', 'Rest 5 mins']);
      final all = [kiev, carrots];
      final order = move(all, 'Kiev: Bake for 25 mins', 0);
      expect(plan(all, order: order), [
        'Kiev, Carrots: Bake for 25 mins',
        25,
        'Carrots: Rest 5 mins',
        5,
      ]);
    });

    test('places survive leaving a side out', () {
      final all = [kiev, broccolini, beans];
      final order = move(all, 'Beans: Steam for 4 mins', 2);
      final full = plan(all, order: order);
      // Rearrange without the beans, then put them back.
      final changed = move(
        [kiev, broccolini],
        'Broccolini: Oil and salt',
        1,
        order,
      );
      expect(plan([kiev, broccolini], order: changed), [
        'Kiev: Bake for 25 mins',
        13,
        'Broccolini: Oil and salt',
        'Broccolini: Bake 12 mins',
        12,
        'Broccolini: Serve',
      ]);
      expect(plan(all, order: changed), unorderedEquals(full));
    });

    test('a new side and a reworded step go in their usual places', () {
      final order = move([kiev, broccolini], 'Broccolini: Oil and salt', 1);
      final reworded = dish('Broccolini', ['Oil it', 'Bake 12 mins', 'Serve']);
      expect(plan([kiev, reworded], order: order).first, 'Broccolini: Oil it');
      final carrots = dish('Carrots', ['Chop', 'Bake for 25 mins', 'Honey']);
      expect(plan([kiev, broccolini, carrots], order: order), [
        'Carrots: Chop',
        'Kiev, Carrots: Bake for 25 mins',
        13,
        'Broccolini: Oil and salt',
        'Broccolini: Bake 12 mins',
        12,
        'Broccolini: Serve',
        'Carrots: Honey',
      ]);
    });

    test('is saved with the recipe', () {
      final all = [kiev, broccolini, beans];
      final order = move(all, 'Beans: Steam for 4 mins', 5);
      final back = Recipe.fromJson(kiev.copyWith(stepOrder: order).toJson());
      expect(
        plan([back, broccolini, beans], order: back.stepOrder),
        plan(all, order: order),
      );
    });
  });
}
