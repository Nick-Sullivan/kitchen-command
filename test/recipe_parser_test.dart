import 'dart:convert';

import 'package:cooking_app/import/recipe_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// Handwritten fixtures covering the JSON-LD shapes recipe sites use.
String page(Object jsonLd) =>
    '<html><head><script type="application/ld+json">${jsonEncode(jsonLd)}'
    '</script></head><body></body></html>';

void main() {
  const url = 'https://cooking.example.com/recipes/1-test-soup';
  final now = DateTime(2026, 1, 1);

  test('reads a plain Recipe with HowToSteps', () {
    final r = parseRecipeHtml(
      page({
        '@context': 'https://schema.org',
        '@type': 'Recipe',
        'name': 'Test Soup &amp; Bread',
        'author': {'@type': 'Person', 'name': 'A. Cook'},
        'recipeYield': ['4', '4 servings'],
        'totalTime': 'PT1H15M',
        'prepTime': 'PT15M',
        'image': [
          {
            '@type': 'ImageObject',
            'url': 'https://img/small.jpg',
            'width': 300,
          },
          {'@type': 'ImageObject', 'url': 'https://img/big.jpg', 'width': 1200},
        ],
        'recipeIngredient': ['2 carrots', '1 <b>onion</b>'],
        'recipeInstructions': [
          {'@type': 'HowToStep', 'text': 'Chop.'},
          {'@type': 'HowToStep', 'text': 'Simmer.'},
        ],
      }),
      url,
      now: now,
    )!;

    expect(r.title, 'Test Soup & Bread');
    expect(r.author, 'A. Cook');
    expect(r.yield, '4 servings');
    expect(r.totalTime, const Duration(hours: 1, minutes: 15));
    expect(r.prepTime, const Duration(minutes: 15));
    expect(r.cookTime, isNull);
    expect(r.imageUrl, 'https://img/big.jpg');
    expect(r.ingredients, ['2 carrots', '1 onion']);
    expect(r.allSteps, ['Chop.', 'Simmer.']);
    expect(r.stepGroups.single.name, isNull);
    expect(r.isComplete, isTrue);
  });

  test('follows @id links to the author and photo', () {
    final r = parseRecipeHtml(
      page({
        '@context': 'https://schema.org',
        '@graph': [
          {
            '@type': 'Person',
            '@id': 'https://x.com/#/person/1',
            'name': 'A. Cook',
          },
          {
            '@type': 'ImageObject',
            '@id': 'https://x.com/r/#image',
            'url': 'https://img/soup.jpg',
          },
          {
            '@type': 'Recipe',
            'name': 'Soup',
            'author': {'@id': 'https://x.com/#/person/1'},
            'image': {'@id': 'https://x.com/r/#image'},
            'recipeIngredient': ['2 carrots'],
            'recipeInstructions': ['Simmer.'],
          },
        ],
      }),
      url,
      now: now,
    )!;
    expect(r.author, 'A. Cook');
    expect(r.imageUrl, 'https://img/soup.jpg');
  });

  test('tidies doubled brackets some recipe plugins add', () {
    final r = parseRecipeHtml(
      page({
        '@type': 'Recipe',
        'name': 'Soup',
        'recipeIngredient': [
          '1 onion ((finely chopped))',
          '2 tbsp oil (, divided)',
          '1 tsp salt ()',
          '4.0tbsp soy sauce',
        ],
        'recipeYield': 'Serves 4.0',
        'prepTime': 'PT15M',
        'cookTime': 'PT30M',
        'recipeInstructions': ['Simmer.'],
      }),
      url,
      now: now,
    )!;
    expect(r.ingredients, [
      '1 onion (finely chopped)',
      '2 tbsp oil (divided)',
      '1 tsp salt',
      '4tbsp soy sauce',
    ]);
    expect(r.yield, 'Serves 4');
    // No total time given: prep plus cook.
    expect(r.totalTime, const Duration(minutes: 45));
  });

  test('finds the Recipe inside @graph and keeps sections', () {
    final r = parseRecipeHtml(
      page({
        '@context': 'https://schema.org',
        '@graph': [
          {'@type': 'WebPage', 'name': 'Page'},
          {
            '@type': ['Recipe', 'Thing'],
            'name': 'Layered',
            'image': 'https://img/one.jpg',
            'recipeIngredient': ['flour'],
            'recipeInstructions': [
              {
                '@type': 'HowToSection',
                'name': 'For the dough',
                'itemListElement': [
                  {'@type': 'HowToStep', 'text': 'Mix.'},
                ],
              },
              {
                '@type': 'HowToSection',
                'name': 'To finish',
                'itemListElement': [
                  {'@type': 'HowToStep', 'text': 'Bake.'},
                ],
              },
            ],
          },
        ],
      }),
      url,
      now: now,
    )!;

    expect(r.title, 'Layered');
    expect(r.imageUrl, 'https://img/one.jpg');
    expect(r.stepGroups.map((g) => g.name), ['For the dough', 'To finish']);
    expect(r.allSteps, ['Mix.', 'Bake.']);
  });

  test('splits a single instructions string into steps', () {
    final r = parseRecipeJsonLd(
      [
        jsonEncode([
          {
            '@type': 'Recipe',
            'name': 'Toast',
            'image': {'url': 'https://img/t.png'},
            'recipeIngredient': 'bread',
            'recipeInstructions': 'Toast the bread.\n\nButter it.',
          },
        ]),
      ],
      url,
      now: now,
    )!;
    expect(r.ingredients, ['bread']);
    expect(r.allSteps, ['Toast the bread.', 'Butter it.']);
    expect(r.imageUrl, 'https://img/t.png');
  });

  test('returns null when there is no recipe', () {
    expect(parseRecipeHtml('<html><body>Hi</body></html>', url), isNull);
    expect(
      parseRecipeHtml(page({'@type': 'NewsArticle', 'name': 'x'}), url),
      isNull,
    );
    expect(parseRecipeJsonLd(['{not json'], url), isNull);
  });

  test('a recipe without steps is incomplete', () {
    final r = parseRecipeHtml(
      page({
        '@type': 'Recipe',
        'name': 'Teaser',
        'recipeIngredient': ['x'],
      }),
      url,
    )!;
    expect(r.isComplete, isFalse);
  });

  test('parseIsoDuration', () {
    expect(parseIsoDuration('PT45M'), const Duration(minutes: 45));
    expect(parseIsoDuration('P0DT2H'), const Duration(hours: 2));
    expect(parseIsoDuration('PT0M'), isNull);
    expect(parseIsoDuration('45 minutes'), isNull);
    expect(parseIsoDuration(null), isNull);
  });

  test('findUrl pulls the link out of shared text', () {
    expect(
      findUrl(
        'Try this: Test Soup https://cooking.example.com/recipes/1 via app',
      ),
      'https://cooking.example.com/recipes/1',
    );
    expect(findUrl('no link here'), isNull);
  });
}
