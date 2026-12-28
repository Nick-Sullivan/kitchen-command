import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'recipe.dart';
import 'shopping_list.dart';

/// Saved recipes, kept in `recipes.json` with photos in `images/`, both in
/// the app's documents folder.
class RecipeStore extends ChangeNotifier {
  RecipeStore(this.dir) : _file = File('${dir.path}/recipes.json') {
    _load();
  }

  static Future<RecipeStore> open() async =>
      RecipeStore(await getApplicationDocumentsDirectory());

  final Directory dir;
  final File _file;
  final List<Recipe> _recipes = [];

  late final shoppingList = ShoppingList(dir);

  Directory get imagesDir => Directory('${dir.path}/images');

  /// Newest first.
  List<Recipe> get recipes => List.unmodifiable(_recipes);

  Recipe? byUrl(String url) {
    final key = normalizeUrl(url);
    for (final r in _recipes) {
      if (r.sourceUrl != null && normalizeUrl(r.sourceUrl!) == key) return r;
    }
    return null;
  }

  /// Every folder a recipe is in, A to Z. A folder exists while it holds a
  /// recipe.
  List<String> get folders {
    final names = {for (final r in _recipes) ...r.folders}.toList();
    return names..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// Renames [from] to [to] in every recipe. Renaming onto an existing
  /// folder merges the two.
  Future<void> renameFolder(String from, String to) =>
      _editFolders((fs) => {for (final f in fs) f == from ? to : f}.toList());

  /// Takes every recipe out of [name]; the recipes stay saved.
  Future<void> deleteFolder(String name) => _editFolders(
    (fs) => [
      for (final f in fs)
        if (f != name) f,
    ],
  );

  Future<void> _editFolders(List<String> Function(List<String>) edit) async {
    var changed = false;
    for (var i = 0; i < _recipes.length; i++) {
      final before = _recipes[i].folders;
      final after = edit(before);
      if (after.length != before.length || !after.every(before.contains)) {
        _recipes[i] = _recipes[i].copyWith(folders: after);
        changed = true;
      }
    }
    if (!changed) return;
    await _save();
    notifyListeners();
  }

  Recipe? byId(String id) {
    for (final r in _recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// [recipe]'s sides that are still saved and can be cooked, and whether
  /// each was picked last time.
  List<({Recipe recipe, bool picked})> sidesOf(Recipe recipe) => [
    for (final s in recipe.sides)
      if (byId(s.id) case final side? when side.isComplete)
        (recipe: side, picked: s.picked),
  ];

  /// The recipe last sent out with Share, so a changed copy coming back
  /// (e.g. from an LLM that renamed it) can replace it. Not saved.
  String? lastSharedId;

  /// Adds [recipe], replacing an earlier save of the same page unless
  /// [replaceSamePage] is false.
  Future<Recipe> add(Recipe recipe, {bool replaceSamePage = true}) async {
    final url = recipe.sourceUrl;
    final existing = url == null || !replaceSamePage ? null : byUrl(url);
    var saved = recipe;
    if (existing != null) {
      _recipes.remove(existing);
      saved = recipe.copyWith(
        id: existing.id,
        // Saving the page again keeps it in its folders, and your notes
        // and sides.
        folders: recipe.folders.isEmpty ? existing.folders : recipe.folders,
        notes: recipe.notes.isEmpty ? existing.notes : recipe.notes,
        sides: recipe.sides.isEmpty ? existing.sides : recipe.sides,
        stepOrder: recipe.stepOrder.isEmpty
            ? existing.stepOrder
            : recipe.stepOrder,
      );
      if (existing.imagePath != null && existing.imagePath != saved.imagePath) {
        await _deleteFile(existing.imagePath!);
      }
    }
    _recipes.insert(0, saved);
    await _save();
    notifyListeners();
    return saved;
  }

  /// Adds the recipes not already saved: none from the same page, and, for
  /// recipes without a page, none with the same title. Keeps the list newest
  /// first. Returns the ones added.
  Future<List<Recipe>> addMissing(List<Recipe> recipes) async {
    String key(String title) => title.trim().toLowerCase();
    final titles = {for (final r in _recipes) key(r.title)};
    final added = <Recipe>[];
    for (final r in recipes) {
      final url = r.sourceUrl;
      if (url != null ? byUrl(url) != null : titles.contains(key(r.title))) {
        continue;
      }
      // Before the first one saved earlier, leaving the others' order alone.
      final i = _recipes.indexWhere((e) => e.savedAt.isBefore(r.savedAt));
      _recipes.insert(i < 0 ? _recipes.length : i, r);
      titles.add(key(r.title));
      added.add(r);
    }
    if (added.isEmpty) return added;
    await _save();
    notifyListeners();
    return added;
  }

  /// Saves an edited recipe in place. Deletes its old photo if it changed.
  Future<void> update(Recipe recipe) async {
    final i = _recipes.indexWhere((r) => r.id == recipe.id);
    if (i < 0) return;
    final oldPath = _recipes[i].imagePath;
    _recipes[i] = recipe;
    if (oldPath != null && oldPath != recipe.imagePath) {
      await _deleteFile(oldPath);
    }
    await _save();
    notifyListeners();
  }

  Future<void> delete(Recipe recipe) async {
    _recipes.removeWhere((r) => r.id == recipe.id);
    if (recipe.imagePath != null) await _deleteFile(recipe.imagePath!);
    await _save();
    notifyListeners();
  }

  void _load() {
    if (!_file.existsSync()) return;
    try {
      final list = jsonDecode(_file.readAsStringSync()) as List;
      _recipes.addAll(
        list.map((j) => Recipe.fromJson(j as Map<String, dynamic>)),
      );
    } on FormatException {
      // A corrupt file shouldn't stop the app opening; keep it for recovery.
      _file.renameSync('${_file.path}.bad');
    }
  }

  Future<void> _save() async {
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode([for (final r in _recipes) r.toJson()]));
    await tmp.rename(_file.path);
  }

  Future<void> _deleteFile(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}

/// Treats URLs that differ only by query string, fragment, scheme or a
/// trailing slash as the same page.
String normalizeUrl(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return url.trim();
  var path = u.path;
  if (path.endsWith('/')) path = path.substring(0, path.length - 1);
  return '${u.host.replaceFirst('www.', '')}$path'.toLowerCase();
}
