import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../cooking_timer.dart' as cooking_timer;
import '../recipes/recipe.dart';
import '../recipes/recipe_store.dart';
import '../recipes/step_times.dart';
import '../widgets/recipe_image.dart';
import '../widgets/step_text.dart';

/// Up to three recipes being cooked at once, side by side to swipe between.
/// The screen stays on while it's open.
class CookingModeScreen extends StatefulWidget {
  const CookingModeScreen({
    super.key,
    required this.recipe,
    required this.store,
    this.keepAwake,
    this.startTimer = cooking_timer.startTimer,
  });

  /// The first recipe; others are added from [store].
  final Recipe recipe;
  final RecipeStore store;

  /// Turns the screen-on lock on or off; replaced in tests.
  final void Function(bool on)? keepAwake;

  /// Starts a timer, or returns false if it can't; replaced in tests.
  final Future<bool> Function(Duration length, String label) startTimer;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen>
    with TickerProviderStateMixin {
  static const _maxRecipes = 3;

  late final _cooking = [widget.recipe];
  late var _tabs = TabController(length: 1, vsync: this);

  /// By recipe id. Global, because TabBarView tracks its pages by position:
  /// other keys would lose a page's ticks when one before it is removed.
  final _pageKeys = <String, GlobalKey>{};

  /// Saved recipes that could be cooked alongside the ones already open.
  List<Recipe> get _others => [
    for (final r in widget.store.recipes)
      if (r.isComplete && !_cooking.any((c) => c.id == r.id)) r,
  ];

  Future<void> _addRecipe() async {
    final others = _others;
    final picked = await showModalBottomSheet<Recipe>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: others.length,
          itemBuilder: (context, i) => ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox.square(
                dimension: 64,
                child: RecipeImage(others[i]),
              ),
            ),
            title: Text(others[i].title),
            onTap: () => Navigator.pop(context, others[i]),
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _cooking.add(picked);
    _resetTabs(_cooking.length - 1);
  }

  Future<void> _recipeMenu(Recipe recipe) async {
    final stop = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.close),
              title: Text('Stop cooking ${recipe.title}'),
              onTap: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (stop != true || !mounted) return;
    final removed = _cooking.indexOf(recipe);
    final showing = _tabs.index;
    _cooking.removeAt(removed);
    // Stay on the recipe showing; if it's the one removed, go to the next.
    final index = removed < showing ? showing - 1 : showing;
    _resetTabs(index.clamp(0, _cooking.length - 1));
  }

  /// Matches the tabs to [_cooking] and shows the one at [index]. A
  /// controller's length is fixed, so this needs a new one.
  void _resetTabs(int index) {
    final old = _tabs;
    setState(() {
      _tabs = TabController(
        length: _cooking.length,
        initialIndex: index,
        vsync: this,
      );
    });
    // The tab widgets let go of the old one during the next build.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _keepAwake(bool on) =>
      (widget.keepAwake ?? (on) => WakelockPlus.toggle(enable: on))(on);

  Future<void> _startTimer(Duration length, String label) async {
    final started = await widget.startTimer(length, label);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            started
                ? '${formatDuration(length)} timer started'
                : 'No clock app found',
          ),
        ),
      );
  }

  @override
  void initState() {
    super.initState();
    _keepAwake(true);
  }

  @override
  void dispose() {
    _keepAwake(false);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final several = _cooking.length > 1;
    return Scaffold(
      appBar: AppBar(
        title: several ? null : Text(_cooking.single.title),
        actions: [
          if (_cooking.length < _maxRecipes && _others.isNotEmpty)
            IconButton(
              tooltip: 'Cook another recipe',
              icon: const Icon(Icons.add),
              onPressed: _addRecipe,
            ),
        ],
        bottom: several ? _titles(context) : null,
      ),
      // Used even for one recipe, so adding another keeps the first's ticks.
      body: TabBarView(
        controller: _tabs,
        children: [
          for (final r in _cooking)
            _RecipePage(
              key: _pageKeys.putIfAbsent(r.id, GlobalKey.new),
              recipe: r,
              startTimer: _startTimer,
            ),
        ],
      ),
    );
  }

  TabBar _titles(BuildContext context) => TabBar(
    controller: _tabs,
    labelPadding: const EdgeInsets.symmetric(horizontal: 8),
    tabs: [
      for (final r in _cooking)
        Tab(
          // Room for two lines at the phone's text size.
          height: MediaQuery.textScalerOf(context).scale(40) + 12,
          // Fills the tab, so a long press works beside a short title too.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onLongPress: () => _recipeMenu(r),
            child: SizedBox.expand(
              child: Center(
                child: Text(
                  r.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The ingredients and every step in one column of large text. Ticking one
/// crosses it out, so the eye goes straight to the next.
class _RecipePage extends StatefulWidget {
  const _RecipePage({
    super.key,
    required this.recipe,
    required this.startTimer,
  });

  final Recipe recipe;
  final void Function(Duration length, String label) startTimer;

  @override
  State<_RecipePage> createState() => _RecipePageState();
}

class _RecipePageState extends State<_RecipePage>
    with AutomaticKeepAliveClientMixin {
  /// Keeps the ticks and scroll position while another recipe is showing.
  @override
  bool get wantKeepAlive => true;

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
      // Only this recipe's own scrolling: Scrollable.ensureVisible would also
      // move the sideways swipe between recipes.
      Scrollable.of(context).position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.15,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    // Not a lazy ListView: every step must be built to slide to it.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        // Room below the last step, so it too can slide up to the top.
        padding: EdgeInsets.only(bottom: box.maxHeight * 0.6),
        child: _column(theme, widget.recipe),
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
    ingredients: widget.recipe.ingredients,
    done: _stepsDone[i],
    onChanged: (v) => _tickStep(i, v),
    times: findStepTimes(text),
    onStartTimer: (time) =>
        widget.startTimer(time, '${widget.recipe.title}, step ${i + 1}'),
  );
}

class _Item extends StatelessWidget {
  const _Item({
    super.key,
    this.label,
    required this.text,
    required this.done,
    required this.onChanged,
    this.ingredients = const [],
    this.times = const [],
    this.onStartTimer,
  });

  final String? label;
  final String text;
  final List<String> ingredients;
  final bool done;
  final ValueChanged<bool> onChanged;

  /// Each gets a button that calls [onStartTimer].
  final List<Duration> times;
  final ValueChanged<Duration>? onStartTimer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    TextStyle? crossed(TextStyle? s) => done
        ? s?.copyWith(
            decoration: TextDecoration.lineThrough,
            color: theme.disabledColor,
          )
        : s;
    final style = crossed(theme.textTheme.titleLarge?.copyWith(height: 1.4));
    final body = label == null
        ? Text(text, style: style)
        : StepText(
            text,
            ingredients: ingredients,
            style: style,
            crossedOut: done,
          );
    final tile = CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      value: done,
      onChanged: (v) => onChanged(v ?? false),
      title: label == null
          ? body
          : Text(label!, style: crossed(theme.textTheme.labelLarge)),
      subtitle: label == null ? null : body,
    );
    if (times.isEmpty) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tile,
        // Below the tile, not in it: a tile is one button to a screen reader.
        Padding(
          // Lines up with the tile's text.
          padding: const EdgeInsets.only(left: 68, right: 12),
          child: Wrap(
            spacing: 8,
            children: [
              for (final time in times)
                ActionChip(
                  avatar: const Icon(Icons.timer_outlined),
                  label: Text(formatDuration(time)),
                  tooltip: 'Start timer',
                  onPressed: () => onStartTimer?.call(time),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
