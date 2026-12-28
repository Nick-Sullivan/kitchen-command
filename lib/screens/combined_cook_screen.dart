import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../cooking_timer.dart' as cooking_timer;
import '../recipes/cook_plan.dart';
import '../recipes/recipe.dart';
import '../recipes/recipe_store.dart';
import '../widgets/cooking_item.dart';
import '../widgets/timer_message.dart';

/// A recipe and the sides you pick as one list of steps, with the timers to
/// set in between. The screen stays on while it's open.
class CombinedCookScreen extends StatefulWidget {
  const CombinedCookScreen({
    super.key,
    required this.recipe,
    required this.store,
    this.keepAwake,
    this.startTimer = cooking_timer.startTimer,
  });

  final Recipe recipe;
  final RecipeStore store;

  /// Turns the screen-on lock on or off; replaced in tests.
  final void Function(bool on)? keepAwake;

  /// Starts a timer, or returns false if it can't; replaced in tests.
  final Future<bool> Function(Duration length, String label) startTimer;

  @override
  State<CombinedCookScreen> createState() => _CombinedCookScreenState();
}

class _CombinedCookScreenState extends State<CombinedCookScreen> {
  /// Ticked off, as (recipe id, position). Kept when a side is taken out, in
  /// case it's put back.
  final _ingredientsDone = <(String, int)>{};
  final _stepsDone = <(String, int)>{};
  final _stepKeys = <(String, int), GlobalKey>{};

  Recipe get _recipe => widget.store.byId(widget.recipe.id) ?? widget.recipe;

  void _keepAwake(bool on) =>
      (widget.keepAwake ?? (on) => WakelockPlus.toggle(enable: on))(on);

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
  }

  @override
  void dispose() {
    _keepAwake(false);
    super.dispose();
  }

  /// Changes whether [side] is wanted, and remembers it for next time.
  void _pickSide(Recipe side, bool picked) => setState(() {
    final main = _recipe;
    widget.store.update(
      main.copyWith(
        sides: [
          for (final s in main.sides)
            s.id == side.id ? RecipeSide(s.id, picked: picked) : s,
        ],
      ),
    );
  });

  Future<void> _startTimer(CookTimer timer) async {
    final started = await widget.startTimer(timer.length, timer.label);
    if (mounted) showTimerMessage(context, timer.length, started);
  }

  static List<(String, int)> _ids(CookStep step) => [
    for (final p in step.parts) (p.recipe.id, p.index),
  ];

  bool _isDone(CookStep step) => _stepsDone.containsAll(_ids(step));

  void _tickStep(List<CookItem> plan, CookStep step, bool done) {
    setState(
      () => done
          ? _stepsDone.addAll(_ids(step))
          : _stepsDone.removeAll(_ids(step)),
    );
    if (!done) return;
    final next = plan
        .skip(plan.indexOf(step) + 1)
        .whereType<CookStep>()
        .where((s) => !_isDone(s))
        .firstOrNull;
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _stepKeys[_ids(next).first]?.currentContext;
      if (context == null || !mounted) return;
      // Leaves room above for the timer that comes before it.
      Scrollable.ensureVisible(
        context,
        alignment: 0.3,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sides = widget.store.sidesOf(_recipe);
    final recipes = [
      _recipe,
      for (final s in sides)
        if (s.picked) s.recipe,
    ];
    final plan = planCook(recipes);
    final count = recipes.length - 1;
    Widget heading(String text, TextStyle? style) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
      child: Text(text, style: style),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(
          [
            _recipe.title,
            if (count > 0) count == 1 ? '1 side' : '$count sides',
          ].join(' + '),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          // Room below the last step, so it too can slide up.
          padding: EdgeInsets.only(bottom: box.maxHeight * 0.6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading('Sides', theme.textTheme.titleLarge),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final s in sides)
                      FilterChip(
                        label: Text(s.recipe.title),
                        selected: s.picked,
                        // Always an icon, so no chip changes size and moves
                        // the others.
                        showCheckmark: false,
                        avatar: Icon(s.picked ? Icons.check : Icons.add),
                        onSelected: (on) => _pickSide(s.recipe, on),
                      ),
                  ],
                ),
              ),
              heading('Ingredients', theme.textTheme.titleLarge),
              for (final r in recipes) ...[
                heading(r.title, theme.textTheme.titleMedium),
                for (final (i, text) in r.ingredients.indexed)
                  CookingItem(
                    text: text,
                    done: _ingredientsDone.contains((r.id, i)),
                    onChanged: (on) => setState(
                      () => on
                          ? _ingredientsDone.add((r.id, i))
                          : _ingredientsDone.remove((r.id, i)),
                    ),
                  ),
              ],
              heading('Preparation', theme.textTheme.titleLarge),
              for (final item in plan)
                switch (item) {
                  CookStep() => CookingItem(
                    key: _stepKeys.putIfAbsent(_ids(item).first, GlobalKey.new),
                    label: item.title,
                    text: item.text,
                    ingredients: item.ingredients,
                    done: _isDone(item),
                    onChanged: (on) => _tickStep(plan, item, on),
                  ),
                  CookTimer() => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.timer_outlined),
                      label: Text(formatDuration(item.length)),
                      onPressed: () => _startTimer(item),
                    ),
                  ),
                },
            ],
          ),
        ),
      ),
    );
  }
}
