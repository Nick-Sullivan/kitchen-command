import 'package:cooking_app/recipes/recipe.dart';
import 'package:cooking_app/recipes/recipe_markdown.dart';
import 'package:flutter_test/flutter_test.dart';

final _full = Recipe(
  id: '1',
  sourceUrl: 'https://example.com/recipes/1',
  title: 'Weeknight Soup',
  author: 'A. Cook',
  description: 'Warming.\n\nGood the next day too.',
  yield: '4 servings',
  totalTime: const Duration(hours: 1, minutes: 15),
  prepTime: const Duration(minutes: 15),
  cookTime: const Duration(hours: 1),
  ingredients: const ['2 carrots', '1 onion, chopped'],
  stepGroups: const [
    StepGroup(steps: ['Chop everything.']),
    StepGroup(name: 'To finish', steps: ['Simmer.', 'Season.']),
  ],
  imageUrl: 'https://example.com/soup.jpg',
  savedAt: DateTime(2026, 3, 4),
  folders: const ['Soups', 'Weeknight'],
  notes: [
    RecipeNote(date: DateTime(2026, 4, 2), text: 'Half the salt.\n\nBetter.'),
    RecipeNote(date: DateTime(2026, 3, 10), text: 'Too salty.'),
  ],
);

void main() {
  test('writes a readable recipe', () {
    expect(recipeToMarkdown(_full), '''
# Weeknight Soup

By: A. Cook
Source: https://example.com/recipes/1
Photo: https://example.com/soup.jpg
Yield: 4 servings
Time: 1 hr 15 min
Prep: 15 min
Cook: 1 hr
Folders: Soups, Weeknight
Saved: 2026-03-04

Warming.

Good the next day too.

## Ingredients

- 2 carrots
- 1 onion, chopped

## Preparation

1. Chop everything.

### To finish

2. Simmer.
3. Season.

## Notes

### 2026-04-02

Half the salt.

Better.

### 2026-03-10

Too salty.
''');
  });

  test('notes are read newest first, and steps end at Notes', () {
    final r = markdownToRecipes('''
# Toast

## Ingredients
- 1 slice bread

## Preparation
1. Toast it.

## Notes

### 2026-01-01
Burnt.

### 2026-02-01
Watched it this time.
''').single;
    expect(r.allSteps, ['Toast it.']);
    expect(
      [for (final n in r.notes) (isoDate(n.date), n.text)],
      [('2026-02-01', 'Watched it this time.'), ('2026-01-01', 'Burnt.')],
    );
  });

  test('a recipe round-trips through Markdown', () {
    final back = markdownToRecipes(recipeToMarkdown(_full)).single;
    expect(back.toJson()..remove('id'), _full.toJson()..remove('id'));
  });

  test('a backup holds several recipes', () {
    final second = Recipe(
      id: '2',
      title: 'Toast',
      ingredients: const ['1 slice bread'],
      stepGroups: const [
        StepGroup(steps: ['Toast it.']),
      ],
      savedAt: DateTime(2026, 1, 1),
    );
    final back = markdownToRecipes(recipesToMarkdown([_full, second]));
    expect(back.map((r) => r.title), ['Weeknight Soup', 'Toast']);
    expect(back.map((r) => r.id).toSet(), hasLength(2));
    expect(back[1].stepGroups.single.steps, ['Toast it.']);
    expect(back[1].sourceUrl, isNull);
  });

  test('reads an LLM reply around the recipe', () {
    const reply = '''
Sure! Here's a vegetarian version:

```markdown
# **Weeknight Soup (vegetarian)**

**Serves:** 4

## Ingredients
* 2 carrots
* 1 cup lentils

**Instructions**
1. Chop everything.
2. Simmer for 30 minutes,
   stirring now and then.

## Tips
- Freeze leftovers.
```

Let me know if you'd like more changes.
''';
    final r = markdownToRecipes(reply).single;
    expect(r.title, 'Weeknight Soup (vegetarian)');
    expect(r.yield, '4');
    expect(r.ingredients, ['2 carrots', '1 cup lentils']);
    expect(r.stepGroups.single.steps, [
      'Chop everything.',
      'Simmer for 30 minutes, stirring now and then.',
    ]);
  });

  test('reads a reply with a bold title and no # heading', () {
    const reply = '''
Here's a vegetarian version of your soup:

**Vegetarian Lentil Soup**

**Yield:** 4 servings

**Ingredients:**

* 2 tbsp olive oil
* 1 cup red lentils

**Instructions:**

1. Warm the oil.
2. Add the lentils.
''';
    final r = markdownToRecipes(reply).single;
    expect(r.title, 'Vegetarian Lentil Soup');
    expect(r.yield, '4 servings');
    expect(r.ingredients, ['2 tbsp olive oil', '1 cup red lentils']);
    expect(r.allSteps, ['Warm the oil.', 'Add the lentils.']);
  });

  test('reads plain section names and a ## title', () {
    const reply = '''
## Toast

Ingredients:
1 slice bread

Method:
Toast it.
''';
    final r = markdownToRecipes(reply).single;
    expect(r.title, 'Toast');
    expect(r.ingredients, ['1 slice bread']);
    expect(r.allSteps, ['Toast it.']);
  });

  test('text without a recipe gives none', () {
    expect(markdownToRecipes('https://example.com/recipes/1'), isEmpty);
    expect(markdownToRecipes('# Just a heading\n\nSome words.'), isEmpty);
  });

  test('reads durations in several spellings', () {
    expect(parseDuration('1 hr 15 min'), const Duration(minutes: 75));
    expect(parseDuration('2 hours'), const Duration(hours: 2));
    expect(parseDuration('90 mins'), const Duration(minutes: 90));
    expect(parseDuration('about an hour'), isNull);
  });
}
