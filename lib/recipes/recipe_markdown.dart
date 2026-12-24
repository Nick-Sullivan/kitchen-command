import 'recipe.dart';

/// Recipes as Markdown: what Share sends, what Back up writes, and what an
/// LLM can read and send back.
///
/// ```
/// # Weeknight Soup
///
/// By: A. Cook
/// Source: https://example.com/recipes/1
/// Time: 40 min
///
/// A short description.
///
/// ## Ingredients
///
/// - 2 carrots
///
/// ## Preparation
///
/// 1. Chop everything.
///
/// ### To finish
///
/// 2. Simmer for 30 minutes.
///
/// ## Notes
///
/// ### 2026-03-04
///
/// Half the salt was plenty.
/// ```
String recipeToMarkdown(Recipe r) {
  final out = StringBuffer('# ${r.title}\n');
  final facts = [
    if (r.author != null) 'By: ${r.author}',
    if (r.sourceUrl != null) 'Source: ${r.sourceUrl}',
    if (r.imageUrl != null) 'Photo: ${r.imageUrl}',
    if (r.yield != null) 'Yield: ${r.yield}',
    if (r.totalTime != null) 'Time: ${formatDuration(r.totalTime!)}',
    if (r.prepTime != null) 'Prep: ${formatDuration(r.prepTime!)}',
    if (r.cookTime != null) 'Cook: ${formatDuration(r.cookTime!)}',
    if (r.folders.isNotEmpty) 'Folders: ${r.folders.join(', ')}',
    'Saved: ${isoDate(r.savedAt)}',
  ];
  out.write('\n${facts.join('\n')}\n');
  if (r.description != null) out.write('\n${r.description}\n');

  out.write('\n## Ingredients\n\n');
  for (final i in r.ingredients) {
    out.write('- $i\n');
  }

  out.write('\n## Preparation\n');
  var n = 0;
  for (final g in r.stepGroups) {
    if (g.name != null) out.write('\n### ${g.name}\n');
    out.write('\n');
    for (final s in g.steps) {
      out.write('${++n}. $s\n');
    }
  }

  if (r.notes.isNotEmpty) out.write('\n## Notes\n');
  for (final note in r.notes) {
    out.write('\n### ${isoDate(note.date)}\n\n${note.text}\n');
  }
  return out.toString();
}

/// Several recipes in one file, as Back up writes them.
String recipesToMarkdown(List<Recipe> recipes) =>
    recipes.map(recipeToMarkdown).join('\n---\n\n');

/// Reads every recipe in [text]: a `# ` heading starts one. Anything before
/// the first heading is ignored, as are code fences and rules, so a reply
/// pasted from an LLM still reads. A recipe needs a title and at least one
/// ingredient or step.
///
/// Text with no `# ` heading is read as one recipe whose title is the first
/// heading or bold line before its ingredients, as LLM replies often have.
List<Recipe> markdownToRecipes(String text, {DateTime? now}) {
  var lines = text.replaceAll('\r\n', '\n').split('\n');
  if (!lines.any((l) => _title.hasMatch(l.trim()))) {
    lines = _promoteTitle(lines);
  }
  final recipes = <Recipe>[];
  _RecipeReader? reader;
  final stamp = (now ?? DateTime.now());

  void finish() {
    final r = reader?.build(
      '${stamp.microsecondsSinceEpoch}_${recipes.length}',
    );
    if (r != null) recipes.add(r);
  }

  for (final raw in lines) {
    final line = raw.trim();
    if (line.startsWith('```') || _rule.hasMatch(line)) continue;
    final title = _title.firstMatch(line);
    if (title != null) {
      finish();
      reader = _RecipeReader(_plain(title.group(1)!), stamp);
      continue;
    }
    reader?.add(line);
  }
  finish();
  return recipes;
}

/// Turns the first heading or bold line before the ingredients or steps into
/// a `# ` title. Unchanged if there's none.
List<String> _promoteTitle(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    final h = _headingOf(lines[i].trim());
    if (h == null) continue;
    if (_isSection(h.name)) return lines;
    return [...lines.take(i), '# ${h.name}', ...lines.skip(i + 1)];
  }
  return lines;
}

/// A Markdown heading, a line that's all bold, or a bare section name such
/// as "Ingredients:". Trailing colons are dropped from the name.
({String name, int level})? _headingOf(String line) {
  final heading = _heading.firstMatch(line);
  final bold = heading == null ? _boldHeading.firstMatch(line) : null;
  if (heading != null || bold != null) {
    final name = _plain(
      heading?.group(2) ?? bold!.group(1)!,
    ).replaceFirst(RegExp(r':$'), '').trim();
    return (name: name, level: heading?.group(1)!.length ?? 2);
  }
  final bare = line.replaceFirst(RegExp(r':$'), '').trim();
  return _isSection(bare) ? (name: bare, level: 2) : null;
}

bool _isSection(String name) {
  final lower = name.toLowerCase();
  return _ingredientsHeading.hasMatch(lower) ||
      _preparationHeading.hasMatch(lower);
}

final _title = RegExp(r'^#\s+(.+)$');
final _heading = RegExp(r'^(#{2,})\s*(.+?)\s*#*$');
final _boldHeading = RegExp(r'^\*\*(.+?)\*\*:?$');
final _rule = RegExp(r'^([-*_]\s*){3,}$');
final _fact = RegExp(r'^\**([A-Za-z ]+?)\**:\**\s*(.+)$');
final _bullet = RegExp(r'^([-*•]|\d+[.)])\s+');

enum _Section { header, ingredients, preparation, notes, other }

class _RecipeReader {
  _RecipeReader(this.title, this.now);

  final String title;
  final DateTime now;
  var _section = _Section.header;
  final _facts = <String, String>{};
  final _description = <String>[];
  final _ingredients = <String>[];
  final _groups = <StepGroup>[];
  String? _groupName;
  var _steps = <String>[];
  var _lastWasStep = false;
  final _notes = <({DateTime date, List<String> lines})>[];

  void add(String line) {
    final heading = _headingOf(line);
    if (heading != null) {
      _onHeading(heading.name, heading.level);
      return;
    }
    if (_section == _Section.notes) {
      _notes.lastOrNull?.lines.add(line);
      return;
    }
    if (line.isEmpty) {
      _lastWasStep = false;
      if (_section == _Section.header && _description.isNotEmpty) {
        _description.add('');
      }
      return;
    }
    switch (_section) {
      case _Section.header:
        final fact = _fact.firstMatch(line);
        final key = fact?.group(1)!.trim().toLowerCase();
        if (key != null && _factKeys.containsKey(key)) {
          _facts[_factKeys[key]!] = fact!.group(2)!.trim();
        } else {
          _description.add(line);
        }
      case _Section.ingredients:
        _ingredients.add(line.replaceFirst(_bullet, ''));
      case _Section.preparation:
        final isNew = _bullet.hasMatch(line) || !_lastWasStep;
        final text = line.replaceFirst(_bullet, '');
        if (isNew || _steps.isEmpty) {
          _steps.add(text);
        } else {
          _steps[_steps.length - 1] = '${_steps.last} $text';
        }
        _lastWasStep = true;
      case _Section.notes:
      case _Section.other:
        break;
    }
  }

  void _onHeading(String name, int level) {
    _lastWasStep = false;
    final lower = name.toLowerCase();
    if (_ingredientsHeading.hasMatch(lower)) {
      _flushSteps();
      _section = _Section.ingredients;
    } else if (_preparationHeading.hasMatch(lower)) {
      _flushSteps();
      _section = _Section.preparation;
      _groupName = null;
    } else if (lower == 'notes') {
      _flushSteps();
      _section = _Section.notes;
    } else if (_section == _Section.notes && level >= 3) {
      final date = DateTime.tryParse(name);
      if (date != null) _notes.add((date: date, lines: []));
    } else if (_section == _Section.preparation && level >= 3) {
      _flushSteps();
      _groupName = name;
    } else if (_section == _Section.ingredients && level >= 3) {
      // Ingredient groups ("For the sauce") aren't kept: ingredients are
      // one list.
    } else {
      _flushSteps();
      _section = _Section.other;
    }
  }

  void _flushSteps() {
    if (_steps.isNotEmpty) {
      _groups.add(StepGroup(name: _groupName, steps: _steps));
    }
    _steps = [];
  }

  Recipe? build(String id) {
    _flushSteps();
    if (title.isEmpty || (_ingredients.isEmpty && _groups.isEmpty)) {
      return null;
    }
    final description = _description.join('\n').trim();
    return Recipe(
      id: id,
      sourceUrl: _facts['source'],
      title: title,
      author: _facts['author'],
      description: description.isEmpty ? null : description,
      yield: _facts['yield'],
      totalTime: parseDuration(_facts['time']),
      prepTime: parseDuration(_facts['prep']),
      cookTime: parseDuration(_facts['cook']),
      ingredients: _ingredients,
      stepGroups: _groups,
      imageUrl: _facts['photo'],
      savedAt: DateTime.tryParse(_facts['saved'] ?? '') ?? now,
      folders: [
        for (final f in (_facts['folders'] ?? '').split(','))
          if (f.trim().isNotEmpty) f.trim(),
      ],
      notes: [
        for (final n in _notes)
          if (n.lines.join('\n').trim() case final text when text.isNotEmpty)
            RecipeNote(date: n.date, text: text),
      ]..sort((a, b) => b.date.compareTo(a.date)),
    );
  }
}

const _factKeys = {
  'by': 'author',
  'author': 'author',
  'source': 'source',
  'photo': 'photo',
  'yield': 'yield',
  'serves': 'yield',
  'servings': 'yield',
  'time': 'time',
  'total time': 'time',
  'prep': 'prep',
  'prep time': 'prep',
  'cook': 'cook',
  'cook time': 'cook',
  'saved': 'saved',
  'folders': 'folders',
};

final _ingredientsHeading = RegExp(r'^ingredients?$');
final _preparationHeading = RegExp(
  r'^(preparation|instructions|method|directions|steps)$',
);

/// Without Markdown emphasis.
String _plain(String s) => s.replaceAll('**', '').replaceAll('__', '').trim();

/// "2026-03-04".
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The reverse of [formatDuration], also reading "1 hour 30 minutes" and
/// "90 mins". Null if [text] has no hours or minutes in it.
Duration? parseDuration(String? text) {
  if (text == null) return null;
  final t = text.toLowerCase();
  final h = RegExp(r'(\d+)\s*(h|hr|hrs|hour|hours)\b').firstMatch(t);
  final m = RegExp(r'(\d+)\s*(m|min|mins|minute|minutes)\b').firstMatch(t);
  if (h == null && m == null) return null;
  return Duration(
    hours: int.parse(h?.group(1) ?? '0'),
    minutes: int.parse(m?.group(1) ?? '0'),
  );
}
