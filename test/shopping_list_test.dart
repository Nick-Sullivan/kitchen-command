import 'dart:io';

import 'package:cooking_app/recipes/shopping_list.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('shopping'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('adds names once and keeps them when reopened', () async {
    final list = ShoppingList(dir);
    expect(list.addIngredients(['2 tbsp olive oil, divided', '1 onion']), 2);
    // From another recipe.
    expect(list.addIngredients(['1 cup olive oil', 'Salt, to taste']), 1);
    await list.saved;
    expect(ShoppingList(dir).items, ['olive oil', 'onion', 'salt']);
  });

  test('a line with no name is added whole', () async {
    final list = ShoppingList(dir)..addIngredients(['2 cups']);
    await list.saved;
    expect(list.items, ['2 cups']);
  });

  test('quick changes are all saved', () async {
    final list = ShoppingList(dir)
      ..addIngredients(['1 onion', '2 carrots', '3 leeks'])
      ..remove('onion')
      ..remove('leeks');
    await list.saved;
    expect(ShoppingList(dir).items, ['carrots']);

    list.clear();
    await list.saved;
    expect(ShoppingList(dir).items, isEmpty);
  });

  test('a corrupt file is set aside', () {
    File('${dir.path}/shopping_list.json').writeAsStringSync('[oops');
    expect(ShoppingList(dir).items, isEmpty);
    expect(File('${dir.path}/shopping_list.json.bad').existsSync(), isTrue);
  });
}
