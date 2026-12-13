import 'dart:convert';

import 'package:html/parser.dart' as html_parser;

import '../recipes/recipe.dart';

/// The text of every `<script type="application/ld+json">` block in [html].
List<String> extractJsonLdBlocks(String html) {
  final doc = html_parser.parse(html);
  return [
    for (final s in doc.querySelectorAll('script[type="application/ld+json"]'))
      s.text,
  ];
}

/// Finds the schema.org Recipe in a page's HTML. Returns null if the page
/// has none.
Recipe? parseRecipeHtml(String html, String url, {DateTime? now}) =>
    parseRecipeJsonLd(extractJsonLdBlocks(html), url, now: now);

/// Finds the schema.org Recipe among JSON-LD blocks. Returns null if none of
/// them describe a recipe.
Recipe? parseRecipeJsonLd(List<String> blocks, String url, {DateTime? now}) {
  for (final block in blocks) {
    Object? json;
    try {
      json = jsonDecode(block.trim());
    } on FormatException {
      continue;
    }
    final node = _findRecipe(json);
    if (node != null) return _toRecipe(node, url, now ?? DateTime.now());
  }
  return null;
}

Map<String, dynamic>? _findRecipe(Object? json) {
  if (json is List) {
    for (final item in json) {
      final found = _findRecipe(item);
      if (found != null) return found;
    }
  } else if (json is Map<String, dynamic>) {
    if (_hasType(json, 'Recipe')) return json;
    final graph = json['@graph'];
    if (graph != null) return _findRecipe(graph);
  }
  return null;
}

bool _hasType(Map<String, dynamic> node, String type) {
  final t = node['@type'];
  return t == type || (t is List && t.contains(type));
}

Recipe _toRecipe(Map<String, dynamic> node, String url, DateTime now) {
  return Recipe(
    id: now.microsecondsSinceEpoch.toString(),
    sourceUrl: url,
    title: _text(node['name']) ?? 'Untitled recipe',
    author: _author(node['author']),
    description: _text(node['description']),
    yield: _yield(node['recipeYield']),
    totalTime: parseIsoDuration(node['totalTime']),
    prepTime: parseIsoDuration(node['prepTime']),
    cookTime: parseIsoDuration(node['cookTime']),
    ingredients: [
      for (final i in _asList(node['recipeIngredient']))
        if (_text(i) case final t?) t,
    ],
    stepGroups: _stepGroups(node['recipeInstructions']),
    imageUrl: _image(node['image']),
    savedAt: now,
  );
}

List<Object?> _asList(Object? v) => v == null
    ? const []
    : v is List
    ? v
    : [v];

/// Plain text with HTML tags and entities removed, or null if empty.
String? _text(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toString();
  if (v is! String) return null;
  final plain = html_parser.parseFragment(v).text ?? v;
  final collapsed = plain.replaceAll(RegExp(r'\s+'), ' ').trim();
  return collapsed.isEmpty ? null : collapsed;
}

String? _author(Object? v) {
  final names = [
    for (final a in _asList(v))
      if (a is Map) _text(a['name']) else _text(a),
  ].whereType<String>().toList();
  return names.isEmpty ? null : names.join(', ');
}

/// recipeYield is often given twice, e.g. ["4", "4 servings"]; the longest
/// value is the most descriptive.
String? _yield(Object? v) {
  final values = _asList(v).map(_text).whereType<String>().toList();
  if (values.isEmpty) return null;
  values.sort((a, b) => b.length.compareTo(a.length));
  return values.first;
}

/// Picks the widest image when several sizes are listed.
String? _image(Object? v) {
  String? best;
  var bestWidth = -1;
  for (final item in _asList(v)) {
    String? url;
    var width = 0;
    if (item is String) {
      url = item;
    } else if (item is Map) {
      url = item['url'] as String? ?? item['contentUrl'] as String?;
      final w = item['width'];
      width = w is num ? w.toInt() : int.tryParse('$w') ?? 0;
    }
    if (url != null && url.isNotEmpty && width > bestWidth) {
      best = url;
      bestWidth = width;
    }
  }
  return best;
}

List<StepGroup> _stepGroups(Object? v) {
  final groups = <StepGroup>[];
  var loose = <String>[];

  void flushLoose() {
    if (loose.isNotEmpty) groups.add(StepGroup(steps: loose));
    loose = [];
  }

  for (final item in _asList(v)) {
    if (item is Map<String, dynamic> && _hasType(item, 'HowToSection')) {
      flushLoose();
      final steps = _steps(item['itemListElement']);
      if (steps.isNotEmpty) {
        groups.add(StepGroup(name: _text(item['name']), steps: steps));
      }
    } else {
      loose.addAll(_steps(item));
    }
  }
  flushLoose();
  return groups;
}

List<String> _steps(Object? v) {
  final steps = <String>[];
  for (final item in _asList(v)) {
    if (item is String) {
      // A single string may hold every step on its own line.
      steps.addAll(item.split(RegExp(r'\n+')).map(_text).whereType<String>());
    } else if (item is Map) {
      if (_text(item['text']) case final t?) {
        steps.add(t);
      } else if (item['itemListElement'] != null) {
        steps.addAll(_steps(item['itemListElement']));
      } else if (_text(item['name']) case final t?) {
        steps.add(t);
      }
    }
  }
  return steps;
}

/// Parses ISO-8601 durations such as "PT1H15M" or "P0DT45M". Returns null
/// for missing, malformed or zero values.
Duration? parseIsoDuration(Object? v) {
  if (v is! String) return null;
  final m = RegExp(
    r'^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+(?:\.\d+)?)S)?)?$',
  ).firstMatch(v.trim().toUpperCase());
  if (m == null) return null;
  int part(int i) => int.tryParse(m.group(i) ?? '') ?? 0;
  final d = Duration(days: part(1), hours: part(2), minutes: part(3));
  return d == Duration.zero ? null : d;
}

/// The first http(s) link in shared text, e.g. "Pasta https://… via NYT".
String? findUrl(String text) =>
    RegExp(r'https?://[^\s<>"]+').firstMatch(text)?.group(0);
