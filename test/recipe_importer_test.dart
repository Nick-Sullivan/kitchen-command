import 'dart:convert';
import 'dart:io';

import 'package:cooking_app/import/recipe_importer.dart';
import 'package:cooking_app/recipes/recipe_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _url = 'https://x.com/recipes/1';

String _page(String ingredient) =>
    '<html><head><script type="application/ld+json">'
    '${jsonEncode({
      '@type': 'Recipe',
      'name': 'Cake',
      'recipeIngredient': [ingredient],
      'recipeInstructions': ['Bake.'],
    })}'
    '</script></head></html>';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('importer_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  HttpRecipeImporter importer(MockClientHandler handler) =>
      HttpRecipeImporter(RecipeStore(dir), client: MockClient(handler));

  test('reads a page as UTF-8 when it names no character set', () async {
    final r = await importer(
      (_) async => http.Response.bytes(
        utf8.encode(_page('1½ tsp baking powder')),
        200,
        headers: {'content-type': 'text/html'},
      ),
    ).fromUrl(_url);
    expect(r.ingredients, ['1½ tsp baking powder']);
  });

  test('a page this client can\'t read goes to the in-app browser', () {
    expect(
      importer((_) => throw http.ClientException('bad HTTP')).fromUrl(_url),
      throwsA(isA<IncompleteRecipeException>()),
    );
  });

  test('no connection says so', () {
    expect(
      importer(
        (_) => throw const SocketException('Failed host lookup'),
      ).fromUrl(_url),
      throwsA(isA<ImportException>()),
    );
  });
}
