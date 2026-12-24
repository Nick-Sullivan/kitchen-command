/// Finds where a step mentions its ingredients, so the step can show how
/// much of each ("Add the salt (1 tsp)") without scrolling up to the list.
library;

/// An ingredient line split into how much and what: "2 tbsp olive oil,
/// divided" is "2 tbsp" of "olive oil". [amount] is empty when the line
/// has none ("Salt, to taste").
typedef Ingredient = ({String amount, String name});

/// Where a step mentions an ingredient: the mention ends at [end], and
/// [amount] belongs after it.
typedef IngredientUse = ({int start, int end, String amount});

const _fractions = '¼½¾⅓⅔⅛⅜⅝⅞⅕⅖⅗⅘⅙⅚';
const _units =
    'teaspoons?|tsps?|tablespoons?|tbsps?|tbs|cups?|c|grams?|g|kilograms?|kg|'
    'mg|millilit(?:er|re)s?|ml|lit(?:er|re)s?|l|ounces?|oz|pounds?|lbs?|'
    'pinch(?:es)?|dash(?:es)?|cloves?|cans?|tins?|jars?|packages?|pkgs?|'
    'sticks?|slices?|bunch(?:es)?|handfuls?|sprigs?|heads?|stalks?|pieces?|'
    'cm|mm|inch(?:es)?|fl\\.?\\s?oz';

/// One measure: "1 1/2 cups", "2 (14-oz) cans", "5cm piece", "½ a bunch".
const _measure =
    '(?:(?:\\d+(?:[.,/]\\d+)?|[$_fractions])\\s*'
    '(?:(?:-|–|to)\\s*(?=[\\d$_fractions]))?)+'
    '(?:["”″]\\s*)?' // inches: 1" piece
    r'(?:\([^)]*\)\s*)?'
    r'(?:an?\s+)?'
    '(?:(?:$_units)\\b\\.?\\s*){0,2}';

/// A measure, then any more joined on: "1 cup plus 2 tbsp", "225g/8oz".
final _amount = RegExp(
  '^$_measure(?:(?:plus|minus|\\+|/)\\s*$_measure)*(?:of\\s+)?',
  caseSensitive: false,
);

Ingredient splitIngredient(String line) {
  final text = line.trim();
  final m = _amount.firstMatch(text);
  final amount = m == null
      ? ''
      : text
            .substring(0, m.end)
            .replaceFirst(RegExp(r'\s*\bof\s*$', caseSensitive: false), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
  var name = m == null ? text : text.substring(m.end);
  // Brackets first, as they can hold commas: "(1½ sticks; 169 g) butter".
  for (var was = ''; was != name;) {
    was = name;
    name = name.replaceAll(RegExp(r'\([^()]*\)'), ' ');
  }
  // "onion, chopped", "butter plus more for the pan", "salt / kosher salt",
  // but not "long- or short-grain rice".
  final parts = name.split(RegExp(r',|;|\s/\s|\bplus\b|(?<!-)\s+or\b'));
  name = parts.first;
  // "3 large or 4 medium aubergines" is aubergines.
  if (_sizeOnly.hasMatch(name.trim()) && parts.length > 1) {
    name = splitIngredient(parts[1]).name;
  }
  name = name.replaceAll(RegExp(r'[()*]'), ' ');
  name = name.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  return (amount: amount, name: name);
}

final _sizeOnly = RegExp(
  r'^(small|medium|large|big|extra[- ]large)$',
  caseSensitive: false,
);

/// Every ingredient [step] mentions, in order, each at its first mention.
/// A full name ("olive oil") is tried before its last word ("oil"), and a
/// last word shared by two ingredients isn't used, since it's ambiguous.
List<IngredientUse> findIngredientUses(String step, List<String> ingredients) {
  final parsed = [for (final line in ingredients) splitIngredient(line)];

  // Each candidate phrase, keyed by its singular form to spot clashes.
  final phrases = <(String key, String pattern, int ingredient)>[];
  for (var i = 0; i < parsed.length; i++) {
    final (:amount, :name) = parsed[i];
    if (amount.isEmpty || name.isEmpty) continue;
    final words = name.split(' ');
    phrases.add((_key(words), _pattern(words), i));
    // A last word like "1" or "a" isn't a mention of the ingredient.
    if (words.length > 1 && RegExp(r'^[a-z]{3,}$').hasMatch(words.last)) {
      phrases.add((_key([words.last]), _pattern([words.last]), i));
    }
  }
  final counts = <String, Set<int>>{};
  for (final (key, _, i) in phrases) {
    (counts[key] ??= {}).add(i);
  }
  final usable = [
    for (final p in phrases)
      if (counts[p.$1]!.length == 1) p,
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

  final uses = <IngredientUse>[];
  final used = <int>{};
  for (final (_, pattern, i) in usable) {
    if (used.contains(i)) continue;
    for (final m in RegExp(pattern, caseSensitive: false).allMatches(step)) {
      final overlaps = uses.any((u) => m.start < u.end && u.start < m.end);
      if (overlaps) continue;
      // "Put 100g flour in a bowl" already says how much.
      if (!_statesAmount(step.substring(0, m.start))) {
        uses.add((start: m.start, end: m.end, amount: parsed[i].amount));
      }
      used.add(i);
      break;
    }
  }
  return uses..sort((a, b) => a.start.compareTo(b.start));
}

/// Whether the few words just before a mention give an amount: "add 2
/// large", "½ cup (1 stick; 113 g)", "2 lb. medium". Stops at the end of a
/// sentence or list item, but not at an abbreviation such as "Tbsp.".
bool _statesAmount(String before) {
  final words = before.trim().split(RegExp(r'\s+')).reversed.take(4);
  for (final w in words) {
    if (_endsClause.hasMatch(w) && !_unitAbbreviation.hasMatch(w)) break;
    if (RegExp('[\\d$_fractions]').hasMatch(w) || _numberWord.hasMatch(w)) {
      return true;
    }
  }
  return false;
}

final _endsClause = RegExp(r'[.;:!?,]$');
final _numberWord = RegExp(
  r'\b(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|'
  r'half|quarter|dozen|pinch|dash|handful)\b',
  caseSensitive: false,
);
final _unitAbbreviation = RegExp('^\\(?(?:$_units)\\.\$', caseSensitive: false);

String _key(List<String> words) => words.map(_singular).join(' ');

/// The words as written in a step, including "chilli(es)".
String _pattern(List<String> words) =>
    '\\b${words.map(_wordPattern).join(r'\s+')}(?:\\(e?s\\)|\\b)';

/// The word without a plural ending: "tomatoes" is "tomato".
String _singular(String w) {
  if (w.endsWith('ies') && w.length > 4) {
    return '${w.substring(0, w.length - 3)}y';
  }
  if (RegExp(r'(oes|ches|shes|sses|xes)$').hasMatch(w)) {
    return w.substring(0, w.length - 2);
  }
  if (w.endsWith('s') && !w.endsWith('ss') && w.length > 3) {
    return w.substring(0, w.length - 1);
  }
  return w;
}

/// Matches the word as singular or plural.
String _wordPattern(String w) {
  final s = _singular(w);
  if (s.endsWith('y') && s.length > 2) {
    return '${RegExp.escape(s.substring(0, s.length - 1))}(?:y|ies)';
  }
  return '${RegExp.escape(s)}(?:e?s)?';
}
