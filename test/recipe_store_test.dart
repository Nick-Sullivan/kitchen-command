import 'dart:io';

import 'package:cooking_app/recipes/recipe.dart';
import 'package:cooking_app/recipes/recipe_store.dart';
import 'package:flutter_test/flutter_test.dart';

Recipe sample({String id = '1', String url = 'https://x.com/recipes/1'}) =>
    Recipe(
      id: id,
      sourceUrl: url,
      title: 'Soup $id',
      yield: '4 servings',
      totalTime: const Duration(minutes: 90),
      ingredients: const ['water'],
      stepGroups: const [
        StepGroup(steps: ['Boil.']),
        StepGroup(name: 'To serve', steps: ['Ladle.']),
      ],
      savedAt: DateTime(2026, 1, 1),
    );

extension on Recipe {
  Recipe withoutLink() => Recipe.fromJson(toJson()..remove('sourceUrl'));
}

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('recipes'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('saves and reloads recipes', () async {
    await RecipeStore(dir).add(sample());

    final reopened = RecipeStore(dir);
    final r = reopened.recipes.single;
    expect(r.title, 'Soup 1');
    expect(r.totalTime, const Duration(minutes: 90));
    expect(r.stepGroups.last.name, 'To serve');
    expect(r.allSteps, ['Boil.', 'Ladle.']);
  });

  test('saving the same page again replaces it and keeps its id', () async {
    final store = RecipeStore(dir);
    await store.add(sample(id: 'a'));
    final again = await store.add(
      sample(id: 'b', url: 'https://www.x.com/recipes/1/?utm=share'),
    );
    expect(store.recipes, hasLength(1));
    expect(again.id, 'a');
  });

  test('delete removes the recipe and its photo', () async {
    final store = RecipeStore(dir);
    final photo = File('${dir.path}/p.jpg')..writeAsBytesSync([1, 2, 3]);
    final r = await store.add(sample().copyWith(imagePath: photo.path));
    await store.delete(r);
    expect(store.recipes, isEmpty);
    expect(photo.existsSync(), isFalse);
    expect(RecipeStore(dir).recipes, isEmpty);
  });

  test('recipes without a link are never duplicates', () async {
    final store = RecipeStore(dir);
    await store.add(sample(id: 'a').withoutLink());
    await store.add(sample(id: 'b').withoutLink());
    expect(store.recipes, hasLength(2));
    final reloaded = RecipeStore(dir).recipes;
    expect(reloaded.map((r) => r.sourceUrl), [null, null]);
  });

  test('update keeps position and deletes a replaced photo', () async {
    final store = RecipeStore(dir);
    final oldPhoto = File('${dir.path}/old.jpg')..writeAsBytesSync([1]);
    final newPhoto = File('${dir.path}/new.jpg')..writeAsBytesSync([2]);
    await store.add(
      sample(
        id: 'a',
        url: 'https://x.com/a',
      ).copyWith(imagePath: oldPhoto.path),
    );
    await store.add(sample(id: 'b', url: 'https://x.com/b'));

    final a = store.byId('a')!;
    await store.update(
      Recipe.fromJson({
        ...a.toJson(),
        'title': 'Better soup',
        'imagePath': newPhoto.path,
      }),
    );

    expect(store.recipes.map((r) => r.id), ['b', 'a']);
    expect(store.byId('a')!.title, 'Better soup');
    expect(oldPhoto.existsSync(), isFalse);
    expect(newPhoto.existsSync(), isTrue);
    expect(RecipeStore(dir).byId('a')!.title, 'Better soup');
  });

  test('a corrupt file is set aside instead of crashing', () {
    File('${dir.path}/recipes.json').writeAsStringSync('{oops');
    expect(RecipeStore(dir).recipes, isEmpty);
    expect(File('${dir.path}/recipes.json.bad').existsSync(), isTrue);
  });

  test('folders: listed A to Z, renamed, deleted, kept on re-save', () async {
    final store = RecipeStore(dir);
    await store.add(sample(id: '1').copyWith(folders: ['soups', 'Quick']));
    await store.add(
      sample(id: '2', url: 'https://x.com/r/2').copyWith(folders: ['Quick']),
    );
    expect(store.folders, ['Quick', 'soups']);

    // Saving the same page again keeps its folders.
    await store.add(sample(id: 'new'));
    expect(store.byUrl('https://x.com/recipes/1')!.folders, ['soups', 'Quick']);

    // Renaming onto an existing folder merges them.
    await store.renameFolder('soups', 'Quick');
    expect(store.byId('1')!.folders, ['Quick']);
    await store.renameFolder('Quick', 'Weeknight');
    expect(store.folders, ['Weeknight']);

    await store.deleteFolder('Weeknight');
    final reopened = RecipeStore(dir);
    expect(reopened.folders, isEmpty);
    expect(reopened.recipes, hasLength(2));
  });

  test('notes are saved, and kept when the page is saved again', () async {
    final store = RecipeStore(dir);
    final note = RecipeNote(date: DateTime(2026, 2, 1, 18, 30), text: 'Good.');
    await store.add(sample(id: '1').copyWith(notes: [note]));
    await store.add(sample(id: 'new'));
    final notes = RecipeStore(dir).byId('1')!.notes;
    expect([for (final n in notes) (n.date, n.text)], [(note.date, 'Good.')]);
  });

  test('restore adds only recipes not already saved, by date', () async {
    final store = RecipeStore(dir);
    await store.add(sample(id: '1').copyWith(savedAt: DateTime(2026, 1, 1)));
    await store.add(
      sample(id: '2').withoutLink().copyWith(savedAt: DateTime(2026, 3, 1)),
    );

    final added = await store.addMissing([
      // The same page as 1.
      sample(id: 'a').copyWith(savedAt: DateTime(2026, 5, 1)),
      // No page, a new title: added, between 2 and 1.
      sample(id: 'b').withoutLink().copyWith(savedAt: DateTime(2026, 2, 1)),
      // No page, the same title as 2.
      sample(id: '2').withoutLink().copyWith(id: 'c'),
      // A new page, newest of all.
      sample(
        id: 'd',
        url: 'https://x.com/recipes/d',
      ).copyWith(savedAt: DateTime(2026, 6, 1)),
    ]);

    expect(added.map((r) => r.id), ['b', 'd']);
    expect(RecipeStore(dir).recipes.map((r) => r.id), ['d', '2', 'b', '1']);
  });
}
