import 'package:cooking_app/recipes/ingredient_match.dart';
import 'package:flutter_test/flutter_test.dart';

/// The step with each found amount written in after its mention.
String annotate(String step, List<String> ingredients) {
  final out = StringBuffer();
  var at = 0;
  for (final u in findIngredientUses(step, ingredients)) {
    out
      ..write(step.substring(at, u.end))
      ..write(' (${u.amount})');
    at = u.end;
  }
  return (out..write(step.substring(at))).toString();
}

void main() {
  test('splits an ingredient into amount and name', () {
    expect(splitIngredient('2 tbsp olive oil'), (
      amount: '2 tbsp',
      name: 'olive oil',
    ));
    expect(splitIngredient('1 onion, chopped'), (amount: '1', name: 'onion'));
    expect(splitIngredient('1 1/2 cups flour'), (
      amount: '1 1/2 cups',
      name: 'flour',
    ));
    expect(splitIngredient('½ tsp cinnamon'), (
      amount: '½ tsp',
      name: 'cinnamon',
    ));
    expect(splitIngredient('2 (14-oz) cans chickpeas, drained'), (
      amount: '2 (14-oz) cans',
      name: 'chickpeas',
    ));
    expect(splitIngredient('3 cloves garlic'), (
      amount: '3 cloves',
      name: 'garlic',
    ));
    expect(splitIngredient('2-3 tbsp butter, plus more for the pan'), (
      amount: '2-3 tbsp',
      name: 'butter',
    ));
    expect(splitIngredient('Salt, to taste'), (amount: '', name: 'salt'));
    expect(splitIngredient('1 cup plus 2 tablespoons granulated sugar'), (
      amount: '1 cup plus 2 tablespoons',
      name: 'granulated sugar',
    ));
    expect(splitIngredient('2 cups minus 2 tbsp cake flour (8 oz)'), (
      amount: '2 cups minus 2 tbsp',
      name: 'cake flour',
    ));
    expect(splitIngredient('225g/8oz plain flour'), (
      amount: '225g/8oz',
      name: 'plain flour',
    ));
    expect(splitIngredient('600 g / 1.2 lb beef steak / rib eye (Note 1)'), (
      amount: '600 g / 1.2 lb',
      name: 'beef steak',
    ));
    expect(
      splitIngredient('¾ cup (1½ sticks; 170 g) unsalted butter, divided'),
      (amount: '¾ cup', name: 'unsalted butter'),
    );
    expect(splitIngredient('1 1" piece ginger, grated'), (
      amount: '1 1" piece',
      name: 'ginger',
    ));
    expect(splitIngredient('300ml/10fl oz milk'), (
      amount: '300ml/10fl oz',
      name: 'milk',
    ));
    expect(splitIngredient('3 large or 4 medium aubergines'), (
      amount: '3',
      name: 'medium aubergines',
    ));
    expect(splitIngredient('5cm piece of ginger'), (
      amount: '5cm piece',
      name: 'ginger',
    ));
    expect(splitIngredient('½ a bunch of fresh coriander'), (
      amount: '½ a bunch',
      name: 'fresh coriander',
    ));
    expect(splitIngredient('1 cup long- or short-grain rice*'), (
      amount: '1 cup',
      name: 'long- or short-grain rice',
    ));
    expect(splitIngredient('1/3 cup smooth tahini*'), (
      amount: '1/3 cup',
      name: 'smooth tahini',
    ));
    // "g" is grams only on its own.
    expect(splitIngredient('2 garlic bulbs'), (
      amount: '2',
      name: 'garlic bulbs',
    ));
  });

  const soup = [
    '2 tbsp olive oil',
    '1 onion, chopped',
    '2 carrots, diced',
    '1 cup red lentils',
    '1 tsp salt',
    '4 cups vegetable stock',
  ];

  test('shows amounts where ingredients are used', () {
    expect(
      annotate('Warm the olive oil and soften the onion and carrots.', soup),
      'Warm the olive oil (2 tbsp) and soften the onion (1) and '
      'carrots (2).',
    );
    expect(
      annotate('Add the lentils, salt and stock, and simmer.', soup),
      'Add the lentils (1 cup), salt (1 tsp) and stock (4 cups), and '
      'simmer.',
    );
  });

  test('matches singular and plural', () {
    expect(
      annotate('Dice the tomato and add the onions.', [
        '3 tomatoes',
        '2 onions',
      ]),
      'Dice the tomato (3) and add the onions (2).',
    );
    expect(
      annotate('Add the cherries.', ['1 cup cherry']),
      'Add the cherries (1 cup).',
    );
  });

  test('no amount where the step already gives one', () {
    const pancakes = ['100g plain flour', '2 large eggs', '300ml milk'];
    expect(
      annotate(
        'Whisk 100g plain flour, 2 large eggs and 300ml milk.',
        pancakes,
      ),
      'Whisk 100g plain flour, 2 large eggs and 300ml milk.',
    );
    expect(
      annotate('Bake for 20 minutes. Beat the eggs.', pancakes),
      'Bake for 20 minutes. Beat the eggs (2).',
    );
    expect(
      annotate('Melt ½ cup (1 stick; 113 g) butter.', ['¾ cup butter']),
      'Melt ½ cup (1 stick; 113 g) butter.',
    );
    // "lb." and "Tbsp." aren't the end of a sentence.
    expect(
      annotate('Put 2 lb. medium zucchini and 1 Tbsp. Kosher salt in a bag.', [
        '2 lb. medium zucchini',
        '1 Tbsp. Kosher salt',
      ]),
      'Put 2 lb. medium zucchini and 1 Tbsp. Kosher salt in a bag.',
    );
  });

  test('an amount in words counts too', () {
    expect(
      annotate('Add three tablespoons of the sesame oil.', [
        '5 tbsp sesame oil',
      ]),
      'Add three tablespoons of the sesame oil.',
    );
    expect(
      annotate('Toss with a pinch of salt.', ['¾ teaspoon kosher salt']),
      'Toss with a pinch of salt.',
    );
  });

  test('matches a plural written in brackets', () {
    expect(
      annotate('Chop the chilli(es) finely.', ['1 red chilli']),
      'Chop the chilli(es) (1) finely.',
    );
  });

  test('skips a last word two ingredients share', () {
    const oils = ['2 tbsp olive oil', '1 tsp sesame oil'];
    expect(annotate('Heat the oil.', oils), 'Heat the oil.');
    expect(
      annotate('Drizzle with the sesame oil.', oils),
      'Drizzle with the sesame oil (1 tsp).',
    );
  });

  test('each ingredient once per step, and only whole words', () {
    expect(
      annotate('Salt the water, then salt again.', ['1 tsp salt']),
      'Salt (1 tsp) the water, then salt again.',
    );
    expect(
      annotate('Add the peanuts.', ['1 tbsp pea shoots']),
      isNot(contains('(')),
    );
    expect(
      annotate('Step 2. Mix.', ['2 cups of flour type 2']),
      'Step 2. Mix.',
    );
    expect(
      annotate('Season to taste.', ['Salt, to taste']),
      'Season to '
      'taste.',
    );
  });
}
