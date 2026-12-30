import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../cooking_timer.dart' as cooking_timer;
import '../recipes/cook_plan.dart';
import '../recipes/recipe.dart';
import '../recipes/recipe_store.dart';
import '../widgets/cooking_item.dart';
import '../widgets/step_timers.dart';
import '../widgets/timer_message.dart';

/// A timer that's been started here. The clock app has the real one, but never
/// says if it's stopped there.
class _Running {
  _Running(this.choice, {required this.end, required this.lane});

  final TimerChoice choice;
  final DateTime end;
  final int lane;
  late final left = ValueNotifier(choice.length);
  final progress = ValueNotifier(0.0);

  void update(DateTime now) {
    final time = end.difference(now);
    // Rounded up, so it only says 0:00 when it's up.
    left.value = time.isNegative
        ? Duration.zero
        : Duration(seconds: (time.inMilliseconds / 1000).ceil());
    progress.value = 1 - time.inMilliseconds / choice.length.inMilliseconds;
  }
}

/// A recipe and the sides you pick as one list of steps, with the timers to
/// set. The screen stays on while it's open.
class CombinedCookScreen extends StatefulWidget {
  const CombinedCookScreen({
    super.key,
    required this.recipe,
    required this.store,
    this.keepAwake,
    this.startTimer = cooking_timer.startTimer,
    this.now = DateTime.now,
  });

  final Recipe recipe;
  final RecipeStore store;

  /// Turns the screen-on lock on or off; replaced in tests.
  final void Function(bool on)? keepAwake;

  /// Starts a timer, or returns false if it can't; replaced in tests.
  final Future<bool> Function(Duration length, String label) startTimer;

  /// Replaced in tests.
  final DateTime Function() now;

  @override
  State<CombinedCookScreen> createState() => _CombinedCookScreenState();
}

class _CombinedCookScreenState extends State<CombinedCookScreen> {
  /// Ticked off, as (recipe id, position). Kept when a side is taken out, in
  /// case it's put back.
  final _ingredientsDone = <(String, int)>{};
  final _stepsDone = <(String, int)>{};
  final _stepKeys = <(String, int), GlobalKey>{};

  /// Whether steps have handles to drag instead of timers.
  bool _reordering = false;

  final _stepsKey = GlobalKey();

  /// How far down the steps the middle of each is, and the end of them all.
  var _middles = <(String, int), double>{};
  var _bottom = 0.0;

  /// The step whose timers are there to choose from, and how far down they can
  /// go and still be seen.
  (String, int)? _open;
  var _openLimit = double.infinity;

  final _running = <(String, int), _Running>{};
  Timer? _ticker;

  /// The step to do now that its timer's up.
  (String, int)? _due;
  var _steps = <CookStep>[];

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
    _ticker?.cancel();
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

  void _moveStep(List<CookItem> plan, int from, int to) => setState(() {
    final main = _recipe;
    // [to] counts the step itself, if it's moving down.
    final order = moveStep(plan, from, to > from ? to - 1 : to, main.stepOrder);
    widget.store.update(main.copyWith(stepOrder: order));
  });

  Future<void> _startTimer((String, int) id, TimerChoice choice) async {
    final started = await widget.startTimer(choice.length, choice.label);
    if (!mounted) return;
    setState(() {
      _open = null;
      if (!started) return;
      final lanes = {for (final r in _running.values) r.lane};
      var lane = 0;
      while (lanes.contains(lane)) {
        lane++;
      }
      _run(
        id,
        _Running(choice, end: widget.now().add(choice.length), lane: lane),
      );
    });
    if (!started) showTimerMessage(context, choice.length, started);
  }

  void _run((String, int) id, _Running running) {
    if (_due == id) _due = null;
    _running[id] = running..update(widget.now());
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = widget.now();
    final up = <(String, int)>[];
    _running.forEach((id, r) {
      r.update(now);
      if (!now.isBefore(r.end)) up.add(id);
    });
    if (up.isEmpty) return;
    setState(() {
      for (final id in up) {
        final choice = _running.remove(id)!.choice;
        final i = _steps.indexWhere((s) => _ids(s).first == id);
        final next = i < 0 ? null : _stepAfter(i, choice.after);
        if (next != null && !_isDone(next)) _due = _ids(next).first;
      }
      _stopTicker();
    });
  }

  void _stopTicker() {
    if (_running.isNotEmpty) return;
    _ticker?.cancel();
    _ticker = null;
  }

  /// Takes a timer off the screen. Only you can stop it in the clock app.
  void _hideTimer((String, int) id) {
    final running = _running[id]!;
    setState(() {
      _running.remove(id);
      _stopTicker();
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Still set in the clock app'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (mounted) setState(() => _run(id, running));
            },
          ),
        ),
      );
  }

  /// The first step to do once [time] has passed since step [i], if any.
  CookStep? _stepAfter(int i, Duration time) => _steps
      .skip(i + 1)
      .where((s) => s.left <= _steps[i].left - time)
      .firstOrNull;

  /// The timers for step [i]: its own, and until the next step, unless its own
  /// already covers that.
  List<TimerChoice> _choices(List<CookItem> plan, int i) {
    final step = _steps[i];
    final own = step.timers;
    final next = plan.elementAtOrNull(plan.indexOf(step) + 1);
    var after = Duration.zero;
    return [
      for (final t in own)
        (
          name: t.name,
          length: t.length,
          after: after += t.length,
          label: '${step.title}: ${t.name}',
        ),
      if (next is CookWait &&
          !(own.length == 1 && own.single.length == next.length))
        (
          name: 'Next step',
          length: next.length,
          after: next.length,
          label: [
            for (final s in next.next) '${s.title}: ${s.action}',
          ].join(', '),
        ),
    ]..sort((a, b) => a.after.compareTo(b.after));
  }

  /// Notes where the steps are, for the bars to line up with.
  void _measure() {
    final box = _stepsKey.currentContext?.findRenderObject() as RenderBox?;
    if (!mounted || box == null) return;
    final middles = <(String, int), double>{};
    var bottom = 0.0;
    for (final s in _steps) {
      final id = _ids(s).first;
      final step = _stepKeys[id]?.currentContext?.findRenderObject();
      if (step is! RenderBox) return;
      final top = step.localToGlobal(Offset.zero, ancestor: box).dy;
      middles[id] = top + step.size.height / 2;
      bottom = top + step.size.height;
    }
    if (mapEquals(middles, _middles) && bottom == _bottom) return;
    setState(() {
      _middles = middles;
      _bottom = bottom;
    });
  }

  void _openTimers((String, int) id, int choices) {
    final box = _stepsKey.currentContext!.findRenderObject()! as RenderBox;
    final position = Scrollable.of(_stepsKey.currentContext!).position;
    final view =
        position.context.notificationContext!.findRenderObject()! as RenderBox;
    final top = _middles[id]! - timerHeight / 2;
    final least = leastBarHeight(choices);
    var limit =
        view.size.height -
        16 -
        MediaQuery.paddingOf(context).bottom -
        box.localToGlobal(Offset(0, top), ancestor: view).dy;
    if (limit < least) {
      position.animateTo(
        position.pixels + least - limit,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
      limit = least;
    }
    setState(() {
      _open = id;
      _openLimit = limit;
    });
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
    if (_due != null && _ids(step).contains(_due)) _due = null;
    final next = plan
        .skip(plan.indexOf(step) + 1)
        .whereType<CookStep>()
        .where((s) => !_isDone(s))
        .firstOrNull;
    if (next == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _stepKeys[_ids(next).first]?.currentContext;
      if (context == null || !mounted) return;
      // Leaves the step before it, and its timers, in view.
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
    final plan = planCook(recipes, order: _recipe.stepOrder);
    final steps = _steps = plan.whereType<CookStep>().toList();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final count = recipes.length - 1;
    Widget heading(String text, TextStyle? style) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
      child: Text(text, style: style),
    );
    return PopScope(
      // Back closes the timers first.
      canPop: _open == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _open = null);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            [
              _recipe.title,
              if (count > 0) count == 1 ? '1 side' : '$count sides',
            ].join(' + '),
          ),
        ),
        body: LayoutBuilder(
          builder: (context, box) => CustomScrollView(
            // Every step has to be built to slide to it.
            cacheExtent: 10000,
            slivers: [
              SliverList.list(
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
                  Row(
                    children: [
                      Expanded(
                        child: heading(
                          'Preparation',
                          theme.textTheme.titleLarge,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 20, right: 12),
                        child: _reorderButton(),
                      ),
                    ],
                  ),
                ],
              ),
              if (_reordering)
                SliverReorderableList(
                  itemCount: steps.length,
                  onReorder: (from, to) => _moveStep(plan, from, to),
                  proxyDecorator: (child, _, _) =>
                      Material(elevation: 6, child: child),
                  itemBuilder: (context, i) => _step(plan, i),
                )
              else
                SliverToBoxAdapter(
                  child: _stepsWithTimers(plan, box.maxHeight * 0.6),
                ),
              // As much room as before the timers went, or the page would jump.
              if (_reordering)
                SliverPadding(padding: EdgeInsets.only(bottom: box.maxHeight)),
            ],
          ),
        ),
      ),
    );
  }

  /// The steps, with their timers over them. There's [room] below the last, so
  /// it too can slide up, and for its timers.
  Widget _stepsWithTimers(List<CookItem> plan, double room) {
    final bars = [
      for (var i = 0; i < _steps.length; i++)
        if (_middles.containsKey(_ids(_steps[i]).first)) _bar(plan, i),
    ];
    // The open one goes over the rest.
    final open = bars.indexWhere((b) => b.open);
    if (open >= 0) bars.add(bars.removeAt(open));
    return Stack(
      key: _stepsKey,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: room),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (var i = 0; i < _steps.length; i++) _step(plan, i)],
          ),
        ),
        ...bars,
      ],
    );
  }

  StepTimerBar _bar(List<CookItem> plan, int i) {
    final id = _ids(_steps[i]).first;
    final top = _middles[id]! - timerHeight / 2;
    final choices = _choices(plan, i);
    // Level with the step to do then, or the end of the last.
    double reach(TimerChoice choice) {
      final next = _stepAfter(i, choice.after);
      return (next == null
              ? _bottom
              : _middles[_ids(next).first]! + timerHeight / 2) -
          top;
    }

    final open = _open == id;
    final running = _running[id];
    return StepTimerBar(
      key: ValueKey(id),
      top: top,
      choices: choices,
      ends: choices.isEmpty
          ? const [timerHeight]
          : fitBar(
              choices.map(reach).toList(),
              open ? _openLimit : double.infinity,
            ),
      open: open,
      runningTo: running == null ? null : reach(running.choice),
      lane: running?.lane ?? 0,
      progress: running?.progress,
      onChosen: (choice) => _startTimer(id, choice),
      onClose: () => setState(() => _open = null),
    );
  }

  /// As wide for either label, so it doesn't change size when tapped.
  Widget _reorderButton() => TextButton(
    onPressed: () => setState(() {
      _reordering = !_reordering;
      _open = null;
    }),
    child: Stack(
      alignment: Alignment.centerRight,
      children: [
        for (final (text, shown) in [
          ('Reorder steps', !_reordering),
          ('Done', _reordering),
        ])
          Visibility(
            visible: shown,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: Text(text),
          ),
      ],
    ),
  );

  Widget _step(List<CookItem> plan, int i) {
    final step = _steps[i];
    final id = _ids(step).first;
    final choices = _choices(plan, i);
    final own = step.timers;
    final length = own.length == 1 ? own.single.length : null;
    final running = _running[id];
    final item = CookingItem(
      key: _stepKeys.putIfAbsent(id, GlobalKey.new),
      label: [
        step.title,
        if (_reordering && length != null) formatDuration(length),
      ].join(' · '),
      text: step.action,
      ingredients: step.ingredients,
      done: _isDone(step),
      onChanged: (on) => _tickStep(plan, step, on),
      trailing: _reordering
          ? ReorderableDragStartListener(
              index: i,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.drag_handle, semanticLabel: 'Move'),
              ),
            )
          : choices.isEmpty && running == null
          ? null
          : StepTimerButton(
              length: length,
              left: running?.left,
              onPressed: () => running != null
                  ? _hideTimer(id)
                  : choices.length == 1
                  ? _startTimer(id, choices.single)
                  : _openTimers(id, choices.length),
            ),
    );
    return Material(
      key: ValueKey(id),
      color: _due == id
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : Colors.transparent,
      child: _reordering
          ? item
          : Padding(
              // With the item's own, leaves the edge clear for the bars.
              padding: const EdgeInsets.only(right: timerLanes - 12),
              child: item,
            ),
    );
  }
}
