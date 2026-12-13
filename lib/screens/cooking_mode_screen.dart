import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../recipes/recipe.dart';

/// The ingredients and every step in one column of large text. Ticking one
/// crosses it out, so the eye goes straight to the next. The screen stays
/// on while it's open.
class CookingModeScreen extends StatefulWidget {
  const CookingModeScreen({super.key, required this.recipe, this.keepAwake});

  final Recipe recipe;

  /// Turns the screen-on lock on or off; replaced in tests.
  final void Function(bool on)? keepAwake;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen> {
  late final _ingredientsDone = List.filled(
    widget.recipe.ingredients.length,
    false,
  );
  late final _stepsDone = List.filled(widget.recipe.allSteps.length, false);
  late final _stepKeys = [for (final _ in _stepsDone) GlobalKey()];

  void _tickIngredient(int i, bool done) {
    setState(() => _ingredientsDone[i] = done);
    if (done && !_ingredientsDone.contains(false)) _focusStepAfter(-1);
  }

  void _tickStep(int i, bool done) {
    setState(() => _stepsDone[i] = done);
    if (done) _focusStepAfter(i);
  }

  /// Slides the first unticked step after [i] near the top, leaving a little
  /// of the one before in view. A step is never cut off if it fits on the
  /// screen.
  void _focusStepAfter(int i) {
    final next = _stepsDone.indexOf(false, i + 1);
    if (next < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _stepKeys[next].currentContext;
      if (context == null || !mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.15,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = widget.recipe;
    return Scaffold(
      appBar: AppBar(title: Text(r.title)),
      // Not a lazy ListView: every step must be built to slide to it.
      body: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          // Room below the last step, so it too can slide up to the top.
          padding: EdgeInsets.only(bottom: box.maxHeight * 0.6),
          child: _column(theme, r),
        ),
      ),
    );
  }

  Widget _column(ThemeData theme, Recipe r) {
    var step = 0;
    Widget heading(String text, TextStyle? style) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
      child: Text(text, style: style),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading('Ingredients', theme.textTheme.titleLarge),
        for (var i = 0; i < r.ingredients.length; i++)
          _Item(
            text: r.ingredients[i],
            done: _ingredientsDone[i],
            onChanged: (v) => _tickIngredient(i, v),
          ),
        heading('Preparation', theme.textTheme.titleLarge),
        for (final g in r.stepGroups) ...[
          if (g.name != null) heading(g.name!, theme.textTheme.titleMedium),
          for (final s in g.steps) _stepItem(s, step++),
        ],
      ],
    );
  }

  Widget _stepItem(String text, int i) => _Item(
    key: _stepKeys[i],
    label: 'Step ${i + 1}',
    text: text,
    done: _stepsDone[i],
    onChanged: (v) => _tickStep(i, v),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    this.label,
    required this.text,
    required this.done,
    required this.onChanged,
  });

  final String? label;
  final String text;
  final bool done;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    TextStyle? crossed(TextStyle? s) => done
        ? s?.copyWith(
            decoration: TextDecoration.lineThrough,
            color: theme.disabledColor,
          )
        : s;
    final body = Text(
      text,
      style: crossed(theme.textTheme.titleLarge?.copyWith(height: 1.4)),
    );
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      value: done,
      onChanged: (v) => onChanged(v ?? false),
      title: label == null
          ? body
          : Text(label!, style: crossed(theme.textTheme.labelLarge)),
      subtitle: label == null ? null : body,
    );
  }
}
