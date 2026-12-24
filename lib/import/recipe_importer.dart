import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../recipes/recipe.dart';
import '../recipes/recipe_store.dart';
import 'recipe_parser.dart';

/// The page loaded, but without a full recipe (e.g. it needs a login).
/// Opening it in the in-app browser may get the rest.
class IncompleteRecipeException implements Exception {
  const IncompleteRecipeException(this.url);
  final String url;
}

/// Saving failed for a reason the in-app browser won't fix.
class ImportException implements Exception {
  const ImportException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class RecipeImporter {
  /// Downloads [url] and saves the recipe on it.
  Future<Recipe> fromUrl(String url);

  /// Saves the recipe from JSON-LD blocks already read from a loaded page.
  Future<Recipe> fromJsonLd(List<String> blocks, String url);

  /// Downloads the photos of saved [recipes] that have a photo link but no
  /// photo on the phone, e.g. after Restore.
  Future<void> downloadPhotos(List<Recipe> recipes);
}

class HttpRecipeImporter implements RecipeImporter {
  HttpRecipeImporter(this.store, {http.Client? client})
    : _client = client ?? http.Client();

  final RecipeStore store;
  final http.Client _client;

  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml',
  };

  @override
  Future<Recipe> fromUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const ImportException('That isn\'t a web link.');
    }
    final http.Response res;
    try {
      res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 20));
    } on SocketException {
      throw const ImportException(
        'Couldn\'t load the page. Check your connection.',
      );
    } on TimeoutException {
      throw const ImportException(
        'Couldn\'t load the page. Check your connection.',
      );
    } on Exception {
      // The site answered in a way this client can't read; a browser can.
      throw IncompleteRecipeException(url);
    }
    if (res.statusCode >= 400) throw IncompleteRecipeException(url);
    final recipe = parseRecipeHtml(_body(res), url);
    if (recipe == null || !recipe.isComplete) {
      throw IncompleteRecipeException(url);
    }
    return _save(recipe);
  }

  /// The page's text. Pages that don't name their character set are read as
  /// UTF-8, as browsers do, not Latin-1 (which turns "½" into "Â½").
  static String _body(http.Response res) {
    final type = res.headers['content-type'] ?? '';
    final charset = RegExp(
      r'charset=([\w-]+)',
      caseSensitive: false,
    ).firstMatch(type)?.group(1)?.toLowerCase();
    if (charset != null && charset != 'utf-8' && charset != 'utf8') {
      return res.body;
    }
    return utf8.decode(res.bodyBytes, allowMalformed: true);
  }

  @override
  Future<Recipe> fromJsonLd(List<String> blocks, String url) async {
    final recipe = parseRecipeJsonLd(blocks, url);
    if (recipe == null) {
      throw const ImportException('No recipe found on this page.');
    }
    return _save(recipe);
  }

  @override
  Future<void> downloadPhotos(List<Recipe> recipes) async {
    for (final r in recipes) {
      if (r.imagePath != null || r.imageUrl == null) continue;
      final path = await _downloadImage(r);
      final current = store.byId(r.id);
      if (path != null && current != null) {
        await store.update(current.copyWith(imagePath: path));
      }
    }
  }

  Future<Recipe> _save(Recipe recipe) async {
    final path = await _downloadImage(recipe);
    return store.add(path == null ? recipe : recipe.copyWith(imagePath: path));
  }

  /// Saves the photo next to the recipes. A missing photo isn't worth
  /// failing the save over, so errors return null.
  Future<String?> _downloadImage(Recipe recipe) async {
    final url = recipe.imageUrl;
    if (url == null) return null;
    try {
      final uri = Uri.parse(url);
      final res = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 30));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      await store.imagesDir.create(recursive: true);
      final ext = RegExp(
        r'\.(jpe?g|png|webp|gif)$',
        caseSensitive: false,
      ).firstMatch(uri.path)?.group(1)?.toLowerCase();
      final file = File('${store.imagesDir.path}/${recipe.id}.${ext ?? 'jpg'}');
      await file.writeAsBytes(res.bodyBytes);
      return file.path;
    } on Exception {
      return null;
    }
  }
}
