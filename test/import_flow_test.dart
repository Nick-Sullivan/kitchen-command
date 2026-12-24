import 'dart:io';

import 'package:cooking_app/import/import_flow.dart';
import 'package:cooking_app/recipes/recipe.dart';
import 'package:cooking_app/recipes/recipe_store.dart';
import 'package:flutter_test/flutter_test.dart';

Recipe soup({
  String id = '1',
  String? url = 'https://x.com/recipes/1',
  String title = 'Weeknight Soup',
}) => Recipe(
  id: id,
  sourceUrl: url,
  title: title,
  author: 'A. Cook',
  yield: '4 servings',
  ingredients: const ['2 carrots'],
  stepGroups: const [
    StepGroup(steps: ['Chop.']),
  ],
  imageUrl: 'https://x.com/soup.jpg',
  imagePath: '/photos/soup.jpg',
  savedAt: DateTime(2026, 1, 1),
  folders: const ['Soups'],
);

void main() {
  late Directory dir;
  late RecipeStore store;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('recipes');
    store = RecipeStore(dir);
    await store.add(soup());
    await store.add(soup(id: '2', url: null, title: 'Toast'));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('a changed copy matches by page, then title, then last shared', () {
    final reply = soup(id: 'x', url: null, title: 'Vegan Soup');
    expect(matchingRecipe(reply, store), isNull);

    store.lastSharedId = '2';
    expect(matchingRecipe(reply, store)!.id, '2');

    final sameTitle = soup(id: 'x', url: null, title: 'weeknight soup');
    expect(matchingRecipe(sameTitle, store)!.id, '1');

    final samePage = soup(id: 'x', title: 'Something else');
    expect(matchingRecipe(samePage, store)!.id, '1');
  });

  test('replacing keeps what the text left out', () {
    final edited = Recipe(
      id: 'x',
      title: 'Vegan Soup',
      ingredients: const ['2 carrots', '1 cup lentils'],
      stepGroups: const [
        StepGroup(steps: ['Simmer.']),
      ],
      savedAt: DateTime(2026, 6, 1),
    );
    final r = replaceRecipe(store.byId('1')!, edited);
    expect(r.id, '1');
    expect(r.title, 'Vegan Soup');
    expect(r.ingredients, ['2 carrots', '1 cup lentils']);
    expect(r.allSteps, ['Simmer.']);
    expect(r.sourceUrl, 'https://x.com/recipes/1');
    expect(r.author, 'A. Cook');
    expect(r.imagePath, '/photos/soup.jpg');
    expect(r.savedAt, DateTime(2026, 1, 1));
    expect(r.folders, ['Soups']);

    final note = RecipeNote(date: DateTime(2026, 2, 1), text: 'Good.');
    final old = store.byId('1')!.copyWith(notes: [note]);
    expect(replaceRecipe(old, edited).notes, [note]);
  });

  test('saving as new keeps the original of the same page', () async {
    await store.add(soup(id: 'copy', title: 'Copy'), replaceSamePage: false);
    expect(store.byId('1')!.title, 'Weeknight Soup');
    expect(store.byId('copy')!.title, 'Copy');
  });
}
