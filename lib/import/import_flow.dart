import 'package:flutter/material.dart';

import '../loading_cover.dart';
import '../recipes/recipe.dart';
import '../recipes/recipe_markdown.dart';
import '../recipes/recipe_store.dart';
import '../screens/recipe_detail_screen.dart';
import 'recipe_importer.dart';
import 'recipe_parser.dart';
import 'webview_import_screen.dart';

/// Saves the recipe written out in [text] (e.g. a reply copied from an
/// LLM), or else the recipe at the link in [text], and opens it. If the page
/// loads without the full recipe, opens it in the in-app browser instead.
Future<void> importAndOpen(
  BuildContext context, {
  required String text,
  required RecipeStore store,
  required RecipeImporter importer,
}) async {
  final written = markdownToRecipes(text);
  if (written.isNotEmpty) {
    await _saveWritten(context, written, store);
    return;
  }

  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final url = findUrl(text);
  if (url == null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('No link or recipe found to save.')),
    );
    return;
  }

  final existing = store.byUrl(url);
  if (existing != null) {
    navigator.push(RecipeDetailScreen.route(existing, store));
    return;
  }

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LoadingPancakes(size: 144),
            SizedBox(height: 16),
            Text('Saving recipe…'),
          ],
        ),
      ),
    ),
  );

  Recipe? recipe;
  var openBrowser = false;
  try {
    recipe = await importer.fromUrl(url);
  } on IncompleteRecipeException {
    openBrowser = true;
  } on ImportException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } finally {
    navigator.pop(); // the progress dialog
  }

  if (openBrowser) {
    recipe = await navigator.push<Recipe>(
      MaterialPageRoute(
        builder: (_) => WebViewImportScreen(url: url, importer: importer),
      ),
    );
  }
  if (recipe != null) {
    navigator.push(RecipeDetailScreen.route(recipe, store));
  }
}

Future<void> _saveWritten(
  BuildContext context,
  List<Recipe> recipes,
  RecipeStore store,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  if (recipes.length > 1) {
    final added = await store.addMissing(recipes);
    final skipped = recipes.length - added.length;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            'Saved ${_count(added.length)}.',
            if (skipped > 0) '${_count(skipped)} already saved.',
          ].join(' '),
        ),
      ),
    );
    return;
  }

  final recipe = recipes.single;
  final match = matchingRecipe(recipe, store);
  final Recipe saved;
  if (match == null) {
    saved = await store.add(recipe);
  } else {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Replace ${match.title}?'),
        content: recipe.title == match.title
            ? null
            : Text('With ${recipe.title}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const Text('Save as new'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'replace'),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    if (choice == 'replace') {
      saved = replaceRecipe(match, recipe);
      await store.update(saved);
    } else {
      saved = await store.add(recipe, replaceSamePage: false);
    }
  }
  // From the list, so Back doesn't lead to the recipe it replaced.
  navigator.popUntil((route) => route.isFirst);
  navigator.push(RecipeDetailScreen.route(saved, store));
}

String _count(int n) => n == 1 ? '1 recipe' : '$n recipes';

/// The saved recipe that [recipe] is a changed copy of: the same page, the
/// same title, or else the one last shared.
Recipe? matchingRecipe(Recipe recipe, RecipeStore store) {
  final url = recipe.sourceUrl;
  final byUrl = url == null ? null : store.byUrl(url);
  if (byUrl != null) return byUrl;
  final title = recipe.title.trim().toLowerCase();
  for (final r in store.recipes) {
    if (r.title.trim().toLowerCase() == title) return r;
  }
  final shared = store.lastSharedId;
  return shared == null ? null : store.byId(shared);
}

/// [old] with the contents of [edited]. Keeps what text can't carry (its
/// photo, sides, when it was saved) and anything [edited] left out.
Recipe replaceRecipe(Recipe old, Recipe edited) => Recipe(
  id: old.id,
  sourceUrl: edited.sourceUrl ?? old.sourceUrl,
  title: edited.title,
  author: edited.author ?? old.author,
  description: edited.description ?? old.description,
  yield: edited.yield ?? old.yield,
  totalTime: edited.totalTime ?? old.totalTime,
  prepTime: edited.prepTime ?? old.prepTime,
  cookTime: edited.cookTime ?? old.cookTime,
  ingredients: edited.ingredients,
  stepGroups: edited.stepGroups,
  imageUrl: edited.imageUrl ?? old.imageUrl,
  imagePath: old.imagePath,
  savedAt: old.savedAt,
  folders: edited.folders.isEmpty ? old.folders : edited.folders,
  notes: edited.notes.isEmpty ? old.notes : edited.notes,
  sides: old.sides,
  stepOrder: old.stepOrder,
);
