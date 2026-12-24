import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'ingredient_match.dart';

/// What to buy, added from any number of recipes. Kept in
/// `shopping_list.json` in the app's documents folder.
class ShoppingList extends ChangeNotifier {
  ShoppingList(Directory dir) : _file = File('${dir.path}/shopping_list.json') {
    _load();
  }

  final File _file;
  final List<String> _items = [];
  Future<void> _saved = Future.value();

  /// In the order they were added.
  List<String> get items => List.unmodifiable(_items);

  /// Adds the name of each ingredient line ("2 tbsp olive oil, divided" adds
  /// "olive oil") unless it's already there. Returns how many were added.
  int addIngredients(Iterable<String> lines) {
    final before = _items.length;
    for (final line in lines) {
      final name = splitIngredient(line).name;
      final item = name.isEmpty ? line.trim() : name;
      if (item.isNotEmpty && !_items.contains(item)) _items.add(item);
    }
    final added = _items.length - before;
    if (added > 0) _changed();
    return added;
  }

  void remove(String item) {
    if (_items.remove(item)) _changed();
  }

  void clear() {
    _items.clear();
    _changed();
  }

  /// Done when every change so far is saved.
  Future<void> get saved => _saved;

  void _changed() {
    // One at a time, so quick changes don't write the file at once.
    _saved = _saved.catchError((_) {}).then((_) => _save());
    notifyListeners();
  }

  void _load() {
    if (!_file.existsSync()) return;
    try {
      _items.addAll(
        List<String>.from(jsonDecode(_file.readAsStringSync()) as List),
      );
    } on FormatException {
      // A corrupt file shouldn't stop the app opening; keep it for recovery.
      _file.renameSync('${_file.path}.bad');
    }
  }

  Future<void> _save() async {
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(jsonEncode(_items));
    await tmp.rename(_file.path);
  }
}
