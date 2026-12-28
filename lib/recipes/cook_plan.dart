/// Puts the steps of several recipes in one order, with the timers to set in
/// between, so they all finish together.
library;

import 'recipe.dart';
import 'step_times.dart';

/// Something in a combined cook: a [CookStep] to do or a [CookTimer] to set.
sealed class CookItem {
  const CookItem();
}

/// Usually one recipe's step, but several that go in together, such as on the
/// same tray, are one.
class CookStep extends CookItem {
  const CookStep(this.parts);

  /// Each recipe, and which of its steps, from 0.
  final List<({Recipe recipe, int index})> parts;

  String get title => parts.map((p) => p.recipe.title).join(', ');
  String get text => parts.first.recipe.allSteps[parts.first.index];
  List<String> get ingredients => [
    for (final p in parts) ...p.recipe.ingredients,
  ];
}

/// The same for "Bake for 25 mins" and "bake 25 minutes."
String _method(String step) => step
    .toLowerCase()
    .replaceAll(RegExp(r'\bmin(ute)?s?\b'), 'min')
    .replaceAll(RegExp(r'\b(hours?|hrs?)\b'), 'hr')
    .replaceAll(RegExp(r'\bfor\b|[.,!]+(?=\s|$)'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class CookTimer extends CookItem {
  const CookTimer(this.length, this.label);

  final Duration length;

  /// What to do when it goes off.
  final String label;
}

/// Plans [recipes], the main one first. Only times a recipe gives count: a
/// step without one takes no time. Those before a recipe's first timed step
/// come before any timer; the rest come when the step before them is up.
List<CookItem> planCook(List<Recipe> recipes) {
  final lengths = [
    for (final r in recipes)
      [
        for (final s in r.allSteps)
          findStepTimes(s).fold(Duration.zero, (a, b) => a + b),
      ],
  ];
  final totals = [
    for (final l in lengths) l.fold(Duration.zero, (a, b) => a + b),
  ];
  final finish = totals.reduce((a, b) => a > b ? a : b);

  final before = <CookStep>[];
  final following = <Duration, List<CookStep>>{};
  final starting = <Duration, List<CookStep>>{};
  for (final (r, recipe) in recipes.indexed) {
    var at = finish - totals[r];
    var timed = false;
    for (final (i, length) in lengths[r].indexed) {
      final step = CookStep([(recipe: recipe, index: i)]);
      if (length > Duration.zero) {
        final together = starting[at] ??= [];
        final same = together.indexWhere(
          (s) => _method(s.text) == _method(step.text),
        );
        if (same < 0) {
          together.add(step);
        } else {
          together[same] = CookStep([...together[same].parts, ...step.parts]);
        }
        at += length;
        timed = true;
      } else if (timed) {
        (following[at] ??= []).add(step);
      } else {
        before.add(step);
      }
    }
  }

  final times = {...following.keys, ...starting.keys, finish}.toList()..sort();
  final items = <CookItem>[...before];
  for (final (i, time) in times.indexed) {
    final steps = [...?following[time], ...?starting[time]];
    if (i > 0) {
      items.add(
        CookTimer(
          time - times[i - 1],
          // Everything comes out at the end, not just what has a step left.
          time == finish
              ? recipes.map((r) => r.title).join(', ')
              : steps.map((s) => '${s.title}: ${s.text}').join(', '),
        ),
      );
    }
    items.addAll(steps);
  }
  return items;
}
