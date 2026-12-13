import 'recipe.dart';

const _heading = '# ';

/// Steps as editable text: one step per line, with `# ` before a section
/// heading.
String stepsToText(List<StepGroup> groups) => [
  for (final g in groups) ...[
    if (g.name != null) '$_heading${g.name}',
    ...g.steps,
  ],
].join('\n');

/// The reverse of [stepsToText]. Blank lines are ignored, and a heading with
/// no steps under it is dropped.
List<StepGroup> textToSteps(String text) {
  final groups = <StepGroup>[];
  String? name;
  var steps = <String>[];

  void flush() {
    if (steps.isNotEmpty) groups.add(StepGroup(name: name, steps: steps));
    steps = [];
  }

  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#')) {
      flush();
      final heading = line.replaceFirst(RegExp(r'^#+\s*'), '');
      name = heading.isEmpty ? null : heading;
    } else {
      steps.add(line);
    }
  }
  flush();
  return groups;
}

/// Non-blank lines, trimmed.
List<String> textToLines(String text) => [
  for (final l in text.split('\n'))
    if (l.trim().isNotEmpty) l.trim(),
];
