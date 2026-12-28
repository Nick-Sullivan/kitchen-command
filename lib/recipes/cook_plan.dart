/// Puts the steps of several recipes in one order, with the timers to set in
/// between, so they all finish together.
library;

import 'recipe.dart';
import 'step_times.dart';

/// Something in a combined cook: a [CookStep] to do or a [CookTimer] to set.
sealed class CookItem {
  const CookItem(this.left);

  /// How long before everything's ready it's done or goes off. Below zero if
  /// you've moved a step so late that the cook takes longer.
  final Duration left;
}

/// Usually one recipe's step, but several that go in together, such as on the
/// same tray, are one.
class CookStep extends CookItem {
  const CookStep(this.parts, {required Duration left, required this.length})
    : super(left);

  /// Each recipe, and which of its steps, from 0.
  final List<({Recipe recipe, int index})> parts;

  /// The time it gives, or zero.
  final Duration length;

  bool get timed => length > Duration.zero;
  Duration get end => left - length;

  String get title => parts.map((p) => p.recipe.title).join(', ');
  String get text => parts.first.recipe.allSteps[parts.first.index];
  List<String> get ingredients => [
    for (final p in parts) ...p.recipe.ingredients,
  ];

  CookStep at(Duration left) => CookStep(parts, left: left, length: length);
}

class CookTimer extends CookItem {
  const CookTimer(
    this.length, {
    required Duration left,
    required this.label,
    this.finished = const [],
  }) : super(left);

  final Duration length;

  /// What to do when it goes off.
  final String label;

  /// Recipes with something done when it goes off, but no step then to say so.
  final List<String> finished;
}

/// The same for "Bake for 25 mins" and "bake 25 minutes."
String _method(String step) => step
    .toLowerCase()
    .replaceAll(RegExp(r'\bmin(ute)?s?\b'), 'min')
    .replaceAll(RegExp(r'\b(hours?|hrs?)\b'), 'hr')
    .replaceAll(RegExp(r'\bfor\b|[.,!]+(?=\s|$)'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

Duration _lengthOf(Recipe recipe, int index) =>
    findStepTimes(recipe.allSteps[index]).fold(Duration.zero, (a, b) => a + b);

/// How long before the end step [index] starts, if its recipe ends then.
Duration _usualLeft(Recipe recipe, int index) => [
  for (var i = index; i < recipe.allSteps.length; i++) _lengthOf(recipe, i),
].fold(Duration.zero, (a, b) => a + b);

/// Plans [recipes], the main one first. Only times a recipe gives count: a
/// step without one takes no time. Those before a recipe's first timed step
/// come before any timer; the rest come when the step before them is up.
/// Steps in [order] go where you put them instead, and the timers fit around
/// them. A timer always comes straight after the last timed step before it.
List<CookItem> planCook(
  List<Recipe> recipes, {
  List<StepPlace> order = const [],
}) {
  final slots = _slots(_place(_usual(recipes), order));
  return [
    for (final (i, slot) in slots.indexed) ...[
      if (i > 0)
        CookTimer(
          slots[i - 1].left - slot.left,
          left: slot.left,
          // Everything comes out at the end, not just what has a step left.
          label: i == slots.length - 1
              ? recipes.map((r) => r.title).join(', ')
              : [
                  ...slot.finished,
                  for (final s in slot.steps) '${s.title}: ${s.text}',
                ].join(', '),
          finished: i == slots.length - 1 ? const [] : slot.finished,
        ),
      ...slot.steps,
    ],
  ];
}

/// Every step at its usual time, in order.
List<CookStep> _usual(List<Recipe> recipes) {
  final before = <CookStep>[];
  final following = <CookStep>[];
  final starting = <CookStep>[];
  final start = recipes
      .map((r) => _usualLeft(r, 0))
      .reduce((a, b) => a > b ? a : b);
  for (final recipe in recipes) {
    var started = false;
    for (var i = 0; i < recipe.allSteps.length; i++) {
      final length = _lengthOf(recipe, i);
      final timed = length > Duration.zero;
      started = started || timed;
      (timed
              ? starting
              : started
              ? following
              : before)
          .add(
            CookStep(
              [(recipe: recipe, index: i)],
              left: started ? _usualLeft(recipe, i) : start,
              length: length,
            ),
          );
    }
  }
  final steps = [...before, ...following, ...starting];
  final times = {for (final s in steps) s.left}.toList()
    ..sort((a, b) => b.compareTo(a));
  return [for (final t in times) ...steps.where((s) => s.left == t)];
}

/// Moves [steps] to their places in [order]. Those not in it, such as a new
/// side's, stay after the step they'd follow anyway.
List<CookStep> _place(List<CookStep> steps, List<StepPlace> order) {
  final unused = [...order.indexed];
  final ranks = <int, CookStep>{};
  final places = <CookStep, CookStep>{};
  for (final step in steps) {
    final (:recipe, :index) = step.parts.single;
    final found = unused
        .where(
          (e) => e.$2.id == recipe.id && e.$2.step == recipe.allSteps[index],
        )
        .firstOrNull;
    if (found == null) continue;
    unused.remove(found);
    ranks[found.$1] = places[step] = step.at(found.$2.left);
  }
  final result = [for (final r in ranks.keys.toList()..sort()) ranks[r]!];
  // The rest finish with everything else, however late that now is.
  final end = result
      .where((s) => s.timed)
      .map((s) => s.end)
      .fold(Duration.zero, (a, b) => a < b ? a : b);
  for (final (i, step) in steps.indexed) {
    if (places.containsKey(step)) continue;
    final (:recipe, :index) = step.parts.single;
    final earlier = result
        .where(
          (s) =>
              s.parts.single.recipe.id == recipe.id &&
              s.parts.single.index == index - 1,
        )
        .firstOrNull;
    final placed = step.at(
      step.timed || earlier == null ? step.left + end : earlier.end,
    );
    final previous = i == 0 ? null : places[steps[i - 1]];
    result.insert(
      previous?.left == placed.left ? result.indexOf(previous!) + 1 : 0,
      placed,
    );
    places[step] = placed;
  }
  return result;
}

/// Steps to do at one time, and the recipes with something done by then but
/// no step to say so.
typedef _Slot = ({Duration left, List<CookStep> steps, List<String> finished});

/// Groups [steps] by when they're done. There's one each time a timed step
/// starts or ends, and no wait while nothing's cooking.
List<_Slot> _slots(List<CookStep> steps) {
  final timed = steps.where((s) => s.timed).toList();
  final times = {
    for (final s in timed) ...[s.left, s.end],
  }.toList()..sort((a, b) => b.compareTo(a));
  if (times.isEmpty) times.add(Duration.zero);
  // An untimed step waits for no timer of its own, so is done at the last one
  // to have gone off by its time.
  Duration timeOf(CookStep s) =>
      times.lastWhere((t) => t >= s.left, orElse: () => times.first);

  final groups = <({Duration left, List<CookStep> steps, Set<String> ended})>[];
  var idle = Duration.zero;
  for (final (i, time) in times.indexed.toList().reversed) {
    final here = steps.where((s) => timeOf(s) == time);
    final ended = {
      for (final s in timed)
        if (s.end == time)
          for (final p in s.parts) p.recipe.title,
    };
    if (i < times.length - 1 &&
        !timed.any((s) => s.left >= time && s.end <= times[i + 1])) {
      idle += time - times[i + 1];
      groups.first.steps.insertAll(0, here);
      groups.first.ended.addAll(ended);
    } else {
      groups.insert(0, (left: time - idle, steps: [...here], ended: ended));
    }
  }
  return [
    for (final g in groups)
      (
        left: g.left,
        steps: _together(g.steps, g.left),
        finished: [
          for (final title in g.ended)
            if (!g.steps.any((s) => s.parts.single.recipe.title == title))
              title,
        ],
      ),
  ];
}

/// Makes one step of those with the same method and time, and puts a timed one
/// last, if there is one, for its timer to follow.
List<CookStep> _together(List<CookStep> steps, Duration left) {
  final result = <CookStep>[];
  for (final step in steps) {
    final same = result.indexWhere(
      (s) => s.timed && step.timed && _method(s.text) == _method(step.text),
    );
    if (same < 0) {
      result.add(step.at(left));
    } else {
      result[same] = CookStep(
        [...result[same].parts, ...step.parts],
        left: left,
        length: step.length,
      );
    }
  }
  final last = result.lastIndexWhere((s) => s.timed);
  if (last >= 0) result.add(result.removeAt(last));
  return result;
}

/// Moves a step of [plan], counting only its steps, from [from] to [to], and
/// returns the order to give [planCook] from then on. A timed step starts when
/// it's put, and what follows it in its recipe waits for it.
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
  final step = steps.removeAt(from);
  final others = [...plan]..remove(step);
  // After the timers of the step it's put below.
  var at = to == 0 ? 0 : others.indexOf(steps[to - 1]) + 1;
  while (to > 0 && at < others.length && others[at] is CookTimer) {
    at++;
  }
  final timer = others.take(at).whereType<CookTimer>().lastOrNull;
  var left = timer?.left ?? _startOf(plan);
  if (step.timed && timer != null && others[at - 1] == timer) {
    final part = step.parts.first;
    final end = steps.where((s) => s.timed).map((s) => s.end);
    final usual =
        _usualLeft(part.recipe, part.index) +
        end.fold(end.firstOrNull ?? Duration.zero, (a, b) => a < b ? a : b);
    // Its usual start is during that wait: go back to finishing with the rest.
    final start = timer.left + timer.length;
    if (usual > timer.left && usual <= start && usual != step.left) {
      left = usual;
    }
  }
  steps.insert(to, step);

  final lefts = {
    for (final s in steps)
      for (final p in s.parts) (p.recipe.id, p.index): s.left,
  };
  void start(Recipe recipe, int index, Duration left) {
    final oldEnd = lefts[(recipe.id, index)]! - _lengthOf(recipe, index);
    final end = left - _lengthOf(recipe, index);
    lefts[(recipe.id, index)] = left;
    for (var i = index + 1; i < recipe.allSteps.length; i++) {
      final now = lefts[(recipe.id, i)]!;
      final timed = _lengthOf(recipe, i) > Duration.zero;
      // You've put it earlier yourself.
      if (now > oldEnd) continue;
      if (timed) {
        if (now > end) start(recipe, i, end);
        return;
      }
      if (now == oldEnd || now > end) lefts[(recipe.id, i)] = end;
    }
  }

  for (final p in step.parts) {
    if (step.timed) {
      start(p.recipe, p.index, left);
    } else {
      lefts[(p.recipe.id, p.index)] = left;
    }
  }
  return _withMissing([
    for (final s in steps)
      for (final p in s.parts)
        StepPlace(
          id: p.recipe.id,
          step: p.recipe.allSteps[p.index],
          left: lefts[(p.recipe.id, p.index)]!,
        ),
  ], previous);
}

Duration _startOf(List<CookItem> plan) => switch (plan.first) {
  final CookTimer t => t.left + t.length,
  final CookStep s => s.left,
};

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
