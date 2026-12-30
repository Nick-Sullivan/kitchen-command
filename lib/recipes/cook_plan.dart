/// Puts the steps of several recipes in one order, with how long to wait in
/// between, so they all finish together.
library;

import 'recipe.dart';
import 'step_times.dart';

/// Something in a combined cook: a [CookStep] to do or a [CookWait] after one.
sealed class CookItem {
  const CookItem(this.left);

  /// How long before everything's ready it's done or over.
  final Duration left;
}

/// One recipe's step, by its place from 0.
typedef CookPart = ({Recipe recipe, int index});

/// Usually one recipe's step, but several that go in together, such as on the
/// same tray, are one.
class CookStep extends CookItem {
  const CookStep(this.parts, {required Duration left}) : super(left);

  final List<CookPart> parts;

  String get title => parts.map((p) => p.recipe.title).join(', ');
  String get text => _textOf(parts.first);

  /// What to do, without how long it then takes if [timers] says.
  String get action => startOfStep(text);
  List<String> get ingredients => [
    for (final p in parts) ...p.recipe.ingredients,
  ];

  /// For the times it gives. They're the same wherever the step is.
  List<StepTimer> get timers => findStepTimers(text);
}

/// The wait until the next step.
class CookWait extends CookItem {
  const CookWait(this.length, {required Duration left, required this.next})
    : super(left);

  final Duration length;

  /// What to do when it's over.
  final List<CookStep> next;
}

String _textOf(CookPart part) => part.recipe.allSteps[part.index];

Duration _lengthOf(CookPart part) =>
    findStepTimes(_textOf(part)).fold(Duration.zero, (a, b) => a + b);

bool _isTimed(CookPart part) => _lengthOf(part) > Duration.zero;

/// Whether [a] comes before [b] in the same recipe.
bool _leadsTo(CookPart a, CookPart b) =>
    a.recipe.id == b.recipe.id && a.index < b.index;

/// The same for "Bake for 25 mins" and "bake 25 minutes."
String _method(String step) => step
    .toLowerCase()
    .replaceAll(RegExp(r'\bmin(ute)?s?\b'), 'min')
    .replaceAll(RegExp(r'\b(hours?|hrs?)\b'), 'hr')
    .replaceAll(RegExp(r'\bfor\b|[.,!]+(?=\s|$)'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Plans [recipes], the main one first. Only times a recipe gives count: a
/// step without one takes no time.
///
/// Steps stay in [order], and the waits are worked out from it. Without one,
/// what comes before a recipe's first timed step comes before any wait, and
/// the rest when the step before it is up.
List<CookItem> planCook(
  List<Recipe> recipes, {
  List<StepPlace> order = const [],
}) {
  final parts = _place(_usual(recipes), order);
  final steps = _together(parts, _schedule(parts));
  return [
    for (final (i, step) in steps.indexed) ...[
      step,
      if (i + 1 < steps.length && steps[i + 1].left < step.left)
        CookWait(
          step.left - steps[i + 1].left,
          left: steps[i + 1].left,
          next: [
            for (final s in steps)
              if (s.left == steps[i + 1].left) s,
          ],
        ),
    ],
  ];
}

/// How long before the end each of [parts] is done, in that order. Each
/// starts as late as it can, so that everything finishes together, but a step
/// without a time comes as soon as what it follows in its recipe is up.
List<Duration> _schedule(List<CookPart> parts) {
  Duration later(Duration a, Duration b) => a < b ? a : b;
  Duration earlier(Duration a, Duration b) => a > b ? a : b;

  final lefts = List.filled(parts.length, Duration.zero);
  for (var i = parts.length - 1; i >= 0; i--) {
    var next = Duration.zero;
    for (var j = i + 1; j < parts.length; j++) {
      if (_leadsTo(parts[i], parts[j])) next = earlier(next, lefts[j]);
    }
    lefts[i] = next + _lengthOf(parts[i]);
    if (i + 1 < parts.length) lefts[i] = earlier(lefts[i], lefts[i + 1]);
  }
  for (final (i, part) in parts.indexed) {
    if (_isTimed(part)) continue;
    final before = [
      for (var j = 0; j < i; j++)
        if (_leadsTo(parts[j], part)) j,
    ];
    if (!before.any((j) => _isTimed(parts[j]))) continue;
    final ready = before
        .map((j) => lefts[j] - _lengthOf(parts[j]))
        .reduce(later);
    lefts[i] = earlier(lefts[i], later(ready, lefts[i - 1]));
  }
  return lefts;
}

/// Every step in its usual order, with how long before the end it's done.
List<(CookPart, Duration)> _usual(List<Recipe> recipes) {
  final before = <(CookPart, Duration)>[];
  final following = <(CookPart, Duration)>[];
  final starting = <(CookPart, Duration)>[];
  for (final recipe in recipes) {
    final parts = [
      for (var i = 0; i < recipe.allSteps.length; i++)
        (recipe: recipe, index: i),
    ];
    final lefts = _schedule(parts);
    var started = false;
    for (final (i, part) in parts.indexed) {
      final timed = _isTimed(part);
      started = started || timed;
      (timed
              ? starting
              : started
              ? following
              : before)
          .add((part, lefts[i]));
    }
  }
  final rest = [...following, ...starting];
  final times = {for (final (_, left) in rest) left}.toList()
    ..sort((a, b) => b.compareTo(a));
  return [...before, for (final t in times) ...rest.where((s) => s.$2 == t)];
}

/// Puts [steps] in [order]. Those not in it, such as a new side's, go in at
/// their usual time.
List<CookPart> _place(List<(CookPart, Duration)> steps, List<StepPlace> order) {
  final missing = [...steps];
  final result = <CookPart>[];
  for (final place in order) {
    final found = missing
        .where((s) => s.$1.recipe.id == place.id && _textOf(s.$1) == place.step)
        .firstOrNull;
    if (found == null) continue;
    missing.remove(found);
    result.add(found.$1);
  }
  if (result.isEmpty) return [for (final (part, _) in steps) part];
  for (final (part, left) in missing) {
    final lefts = _schedule(result);
    var at = result.lastIndexWhere((p) => _leadsTo(p, part)) + 1;
    final started =
        _isTimed(part) || result.any((p) => _isTimed(p) && _leadsTo(p, part));
    while (started &&
        at < result.length &&
        (lefts[at] > left ||
            lefts[at] == left && (_isTimed(part) || !_isTimed(result[at])))) {
      at++;
    }
    result.insert(at, part);
  }
  return result;
}

/// Makes one step of those with the same method and time that start together.
List<CookStep> _together(List<CookPart> parts, List<Duration> lefts) {
  final result = <CookStep>[];
  for (final (i, part) in parts.indexed) {
    final same = result.indexWhere(
      (s) =>
          s.left == lefts[i] &&
          _isTimed(part) &&
          _method(s.text) == _method(_textOf(part)),
    );
    if (same < 0) {
      result.add(CookStep([part], left: lefts[i]));
    } else {
      result[same] = CookStep([...result[same].parts, part], left: lefts[i]);
    }
  }
  return result;
}

/// Moves a step of [plan], counting only its steps, from [from] to [to], and
/// returns the order to give [planCook] from then on. No other step moves.
///
/// Keeps the places in [previous] of steps that aren't in the plan, such as a
/// side's left out this time.
List<StepPlace> moveStep(
  List<CookItem> plan,
  int from,
  int to,
  List<StepPlace> previous,
) {
  final steps = plan.whereType<CookStep>().toList();
  steps.insert(to, steps.removeAt(from));
  return _withMissing([
    for (final s in steps)
      for (final p in s.parts) StepPlace(id: p.recipe.id, step: _textOf(p)),
  ], previous);
}

/// Adds the places in [previous] of recipes that [order] has none of.
List<StepPlace> _withMissing(List<StepPlace> order, List<StepPlace> previous) {
  final ids = {for (final o in order) o.id};
  var at = 0;
  for (final p in previous) {
    if (ids.contains(p.id)) {
      final i = order.indexWhere((o) => o.id == p.id && o.step == p.step);
      if (i >= 0) at = i + 1;
    } else {
      order.insert(at++, p);
    }
  }
  return order;
}
