import 'package:cooking_app/recipes/recipe.dart';
import 'package:cooking_app/recipes/recipe_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('steps round-trip through text, keeping sections', () {
    const groups = [
      StepGroup(steps: ['Heat the oven.']),
      StepGroup(name: 'For the dough', steps: ['Mix.', 'Rest.']),
      StepGroup(name: 'To finish', steps: ['Bake.']),
    ];
    final text = stepsToText(groups);
    expect(
      text,
      'Heat the oven.\n# For the dough\nMix.\nRest.\n# To finish\nBake.',
    );
    final back = textToSteps(text);
    expect(back.map((g) => g.name), [null, 'For the dough', 'To finish']);
    expect(back.map((g) => g.steps), [
      ['Heat the oven.'],
      ['Mix.', 'Rest.'],
      ['Bake.'],
    ]);
  });

  test('blank lines, whitespace and empty headings are ignored', () {
    final groups = textToSteps(
      '\n  Chop.  \n\n#\n##Sauce\n\n Stir. \n# Empty\n',
    );
    expect(groups.map((g) => g.name), [null, 'Sauce']);
    expect(groups.map((g) => g.steps), [
      ['Chop.'],
      ['Stir.'],
    ]);
  });

  test('text without headings is one unnamed group', () {
    final groups = textToSteps('One.\nTwo.');
    expect(groups.single.name, isNull);
    expect(groups.single.steps, ['One.', 'Two.']);
    expect(textToSteps('  \n'), isEmpty);
  });

  test('textToLines trims and drops blanks', () {
    expect(textToLines(' 2 eggs \n\n1 cup flour\n'), ['2 eggs', '1 cup flour']);
  });
}
