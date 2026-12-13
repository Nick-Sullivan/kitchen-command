import 'dart:io';

import 'package:cooking_app/import/recipe_importer.dart';
import 'package:cooking_app/main.dart';
import 'package:cooking_app/recipes/recipe.dart';
import 'package:cooking_app/recipes/recipe_store.dart';
import 'package:cooking_app/screens/cooking_mode_screen.dart';
import 'package:cooking_app/screens/recipe_detail_screen.dart';
import 'package:cooking_app/screens/recipe_edit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeImporter implements RecipeImporter {
  FakeImporter(this.store);
  final RecipeStore store;
  final requested = <String>[];
  var incomplete = false;

  @override
  Future<Recipe> fromUrl(String url) async {
    requested.add(url);
    if (incomplete) throw IncompleteRecipeException(url);
    // No store.add: file I/O can't complete under testWidgets' fake async.
    return recipe(url: url);
  }

  @override
  Future<Recipe> fromJsonLd(List<String> blocks, String url) =>
      throw UnimplementedError();

  @override
  Future<void> downloadPhotos(List<Recipe> recipes) async {}
}

Recipe recipe({String url = 'https://x.com/recipes/1'}) => Recipe(
  id: '1',
  sourceUrl: url,
  title: 'Weeknight Soup',
  author: 'A. Cook',
  totalTime: const Duration(minutes: 40),
  ingredients: const ['2 carrots', '1 onion'],
  stepGroups: const [
    StepGroup(steps: ['Chop everything.', 'Simmer for 30 minutes.']),
  ],
  savedAt: DateTime(2026, 1, 1),
);

void main() {
  late Directory dir;
  late RecipeStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('recipes');
    store = RecipeStore(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('empty list explains how to add a recipe', (tester) async {
    await tester.pumpWidget(MyApp(store: store, importer: FakeImporter(store)));
    expect(find.textContaining('Share a recipe'), findsOneWidget);
  });

  testWidgets('adding a link saves it and opens the recipe', (tester) async {
    final importer = FakeImporter(store);
    await tester.pumpWidget(MyApp(store: store, importer: importer));

    await tester.tap(find.byTooltip('Add recipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste link or recipe'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'https://x.com/recipes/1');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(importer.requested, ['https://x.com/recipes/1']);
    expect(find.text('Ingredients'), findsOneWidget);
    expect(find.text('Step 2'), findsOneWidget);
    expect(find.text('40 min'), findsOneWidget);
  });

  testWidgets('a link already saved opens without fetching', (tester) async {
    // Real file I/O needs real async; testWidgets runs in fake async.
    await tester.runAsync(() => store.add(recipe()));
    final importer = FakeImporter(store);
    await tester.pumpWidget(MyApp(store: store, importer: importer));

    await tester.tap(find.byTooltip('Add recipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste link or recipe'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'https://x.com/recipes/1/');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(importer.requested, isEmpty);
    expect(find.text('Preparation'), findsOneWidget);
  });

  /// Opens the editor from a button and records what it pops with.
  Future<List<Recipe?>> openEditor(
    WidgetTester tester, {
    Recipe? recipe,
  }) async {
    final results = <Recipe?>[];
    // Tall enough that every editor field is built by the lazy ListView.
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await Navigator.of(context).push<Recipe>(
                MaterialPageRoute(
                  builder: (_) =>
                      RecipeEditScreen(recipe: recipe, imagesDir: dir),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('writing a recipe pops it with sections', (tester) async {
    final results = await openEditor(tester);
    expect(find.text('New recipe'), findsOneWidget);

    TextButton save() =>
        tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save'));
    expect(save().onPressed, isNull);

    await tester.enterText(field('Title'), '  Nan\'s Stew ');
    await tester.enterText(field('Time'), '90');
    await tester.enterText(field('Ingredients'), '1 kg beef\n\n2 onions');
    await tester.enterText(
      field('Preparation'),
      'Brown the beef.\n# To finish\nSimmer.',
    );
    await tester.pump();
    expect(save().onPressed, isNotNull);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final r = results.single!;
    expect(r.title, 'Nan\'s Stew');
    expect(r.sourceUrl, isNull);
    expect(r.totalTime, const Duration(minutes: 90));
    expect(r.ingredients, ['1 kg beef', '2 onions']);
    expect(r.stepGroups.map((g) => g.name), [null, 'To finish']);
    // `yield` is a keyword inside async functions, so read it via JSON.
    expect(r.toJson().containsKey('yield'), isFalse);
  });

  testWidgets('editing keeps the link and fields it doesn\'t show', (
    tester,
  ) async {
    final original = recipe();
    final results = await openEditor(tester, recipe: original);
    expect(find.text('Edit recipe'), findsOneWidget);
    expect(find.text('Weeknight Soup'), findsOneWidget);

    await tester.enterText(field('Ingredients'), '3 carrots\n1 onion');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final r = results.single!;
    expect(r.id, original.id);
    expect(r.sourceUrl, original.sourceUrl);
    expect(r.author, 'A. Cook');
    expect(r.savedAt, original.savedAt);
    expect(r.ingredients, ['3 carrots', '1 onion']);
    expect(r.allSteps, original.allSteps);
  });

  testWidgets('going back with changes asks first', (tester) async {
    final results = await openEditor(tester);
    await tester.enterText(field('Title'), 'Draft');
    await tester.pump();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('New recipe'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect(results, [null]);
  });

  testWidgets('your own recipes have no Open original button', (tester) async {
    final own = Recipe.fromJson(recipe().toJson()..remove('sourceUrl'));
    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: own, store: store),
      ),
    );
    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(find.byTooltip('Open original'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: recipe(), store: store),
      ),
    );
    expect(find.byTooltip('Open original'), findsOneWidget);
    expect(find.byTooltip('Share'), findsOneWidget);
    expect(find.byTooltip('Share ingredients'), findsOneWidget);
  });

  testWidgets('pasting an LLM reply replaces the recipe last shared', (
    tester,
  ) async {
    await tester.runAsync(() => store.add(recipe()));
    store.lastSharedId = '1';
    final importer = FakeImporter(store);
    await tester.pumpWidget(MyApp(store: store, importer: importer));

    await tester.tap(find.byTooltip('Add recipe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste link or recipe'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'Sure, here it is:\n\n**Vegan Soup**\n\nIngredients:\n- 2 carrots\n'
      '- 1 cup lentils\n\nMethod:\n1. Simmer.\n',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Replace Weeknight Soup?'), findsOneWidget);
    expect(find.text('With Vegan Soup.'), findsOneWidget);
    await tester.tap(find.text('Replace'));
    // The save is real file I/O: let it finish in real time, then run its
    // callbacks, a few times over for each step of the save.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(importer.requested, isEmpty);
    expect(store.recipes, hasLength(1));
    expect(store.byId('1')!.title, 'Vegan Soup');
    expect(store.byId('1')!.ingredients, ['2 carrots', '1 cup lentils']);
    expect(find.text('Vegan Soup'), findsWidgets);
  });

  testWidgets('folder chips show only that folder\'s recipes', (tester) async {
    await tester.runAsync(() async {
      await store.add(recipe());
      await store.add(
        Recipe.fromJson(
          recipe(url: 'https://x.com/recipes/2').toJson()
            ..['id'] = '2'
            ..['title'] = 'Lentil Stew'
            ..['folders'] = ['Soups', 'Quick'],
        ),
      );
    });
    await tester.pumpWidget(MyApp(store: store, importer: FakeImporter(store)));
    expect(find.text('Weeknight Soup'), findsOneWidget);
    expect(find.text('Lentil Stew'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Soups'));
    await tester.pump();
    expect(find.text('Weeknight Soup'), findsNothing);
    expect(find.text('Lentil Stew'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pump();
    expect(find.text('Weeknight Soup'), findsOneWidget);
  });

  testWidgets('no folder chips until there is a folder', (tester) async {
    await tester.runAsync(() => store.add(recipe()));
    await tester.pumpWidget(MyApp(store: store, importer: FakeImporter(store)));
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('a recipe is filed from its Folders sheet', (tester) async {
    await tester.runAsync(() async {
      await store.add(recipe());
      await store.add(
        Recipe.fromJson(
          recipe(url: 'https://x.com/recipes/2').toJson()
            ..['id'] = '2'
            ..['folders'] = ['Soups'],
        ),
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: store.byId('1')!, store: store),
      ),
    );
    await tester.tap(find.byTooltip('Folders'));
    await tester.pumpAndSettle();
    final soups = find.widgetWithText(FilterChip, 'Soups');
    expect(tester.widget<FilterChip>(soups).selected, isFalse);

    // The save is real file I/O, so it needs real async.
    await tester.runAsync(() async {
      await tester.tap(soups);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(tester.widget<FilterChip>(soups).selected, isTrue);
    expect(store.byId('1')!.folders, ['Soups']);
  });

  testWidgets('Back up is offered once there are recipes', (tester) async {
    await tester.pumpWidget(MyApp(store: store, importer: FakeImporter(store)));
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Back up'), findsNothing);
    expect(find.text('Restore'), findsOneWidget);
    await tester.tapAt(Offset.zero); // close the menu
    await tester.pumpAndSettle();

    await tester.runAsync(() => store.add(recipe()));
    await tester.pump();
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Back up'), findsOneWidget);
  });

  testWidgets('cooking mode keeps the screen on and ticks items', (
    tester,
  ) async {
    final awake = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: CookingModeScreen(recipe: recipe(), keepAwake: awake.add),
      ),
    );
    expect(awake, [true]);
    expect(find.text('Ingredients'), findsOneWidget);

    await tester.tap(find.text('2 carrots'));
    await tester.pump();
    final box = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, '2 carrots'),
    );
    expect(box.value, isTrue);

    // Every step is in the same column, no paging.
    expect(find.text('Chop everything.'), findsOneWidget);
    expect(find.text('Simmer for 30 minutes.'), findsOneWidget);

    await tester.tap(find.text('Simmer for 30 minutes.'));
    await tester.pump();
    final step = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Step 2'),
    );
    expect(step.value, isTrue);
    final text = tester.widget<Text>(find.text('Simmer for 30 minutes.'));
    expect(text.style?.decoration, TextDecoration.lineThrough);

    await tester.pumpWidget(const SizedBox());
    expect(awake, [true, false]);
  });

  testWidgets('ticking a step slides the next one near the top, in full', (
    tester,
  ) async {
    final long = 'Stir well and keep going. ' * 12;
    final r = Recipe(
      id: '9',
      title: 'Long one',
      ingredients: [for (var i = 1; i <= 8; i++) '$i cups of thing $i'],
      stepGroups: [
        StepGroup(steps: [for (var i = 1; i <= 6; i++) 'Step text $i. $long']),
      ],
      savedAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CookingModeScreen(recipe: r, keepAwake: (_) {}),
      ),
    );
    final screen = tester.getRect(find.byType(SingleChildScrollView));

    // Ticking every ingredient goes to the first step.
    expect(screen.contains(tester.getCenter(find.text('Step 1'))), isFalse);
    for (var i = 1; i <= 8; i++) {
      final item = find.text('$i cups of thing $i');
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      await tester.tap(item);
      await tester.pumpAndSettle();
    }
    expect(
      tester.getRect(find.text('Step 1')).top,
      lessThan(screen.height / 3),
    );

    // Ticking step 1 brings all of step 2 into view, near the top.
    await tester.tap(find.text('Step 1'));
    await tester.pumpAndSettle();
    final step2 = tester.getRect(find.textContaining('Step text 2.'));
    expect(
      tester.getRect(find.text('Step 2')).top,
      lessThan(screen.height / 3),
    );
    expect(step2.top, greaterThanOrEqualTo(screen.top));
    expect(step2.bottom, lessThanOrEqualTo(screen.bottom));
  });
}
