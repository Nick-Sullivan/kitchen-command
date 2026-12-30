import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../recipes/recipe.dart';

/// A timer to choose. It's up [after] the step starts, and the clock app calls
/// it [label].
typedef TimerChoice = ({
  String name,
  Duration length,
  Duration after,
  String label,
});

const timerWidth = 88.0;
const timerHeight = 44.0;

/// Room at the edge of the screen for the bars of running timers.
const timerLanes = 36.0;

/// The least height that a choice fits in, below the button.
const _choiceHeight = 52.0;

/// The least height of a bar with [count] choices.
double leastBarHeight(int count) => timerHeight + count * _choiceHeight;

/// Moves [ends], how far down a bar each choice reaches, so they all have room
/// and, if it can be, none is past [limit].
List<double> fitBar(List<double> ends, double limit) {
  final result = [...ends];
  var most = limit;
  for (var i = ends.length - 1; i >= 0; i--) {
    if (result[i] > most) result[i] = most;
    most = result[i] - _choiceHeight;
  }
  var least = leastBarHeight(1);
  for (var i = 0; i < ends.length; i++) {
    if (result[i] < least) result[i] = least;
    least = result[i] + _choiceHeight;
  }
  return result;
}

String _countdown(Duration left) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = left.inHours;
  final m = left.inMinutes % 60;
  final s = two(left.inSeconds % 60);
  return h > 0 ? '$h:${two(m)}:$s' : '$m:$s';
}

/// Shows how long a step takes, if it says, or how long its timer has [left].
class StepTimerButton extends StatelessWidget {
  const StepTimerButton({
    super.key,
    this.length,
    this.left,
    required this.onPressed,
  });

  final Duration? length;
  final ValueListenable<Duration>? left;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      minimumSize: Size.zero,
    );
    return SizedBox(
      width: timerWidth,
      height: timerHeight,
      child: left == null
          ? FilledButton.tonal(
              style: style.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  Theme.of(context).colorScheme.primaryContainer,
                ),
                foregroundColor: WidgetStatePropertyAll(
                  Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
              onPressed: onPressed,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      size: 18,
                      semanticLabel: 'Start timer',
                    ),
                    if (length != null) ...[
                      const SizedBox(width: 6),
                      Text(formatDuration(length!)),
                    ],
                  ],
                ),
              ),
            )
          : FilledButton(
              style: style,
              onPressed: onPressed,
              child: ValueListenableBuilder(
                valueListenable: left!,
                builder: (context, left, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _countdown(left),
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Grows down from a [StepTimerButton] to the steps where its timers are up,
/// to choose one. With one running, it's a thin line that fills up. Goes in a
/// [Stack] over the steps.
class StepTimerBar extends StatefulWidget {
  const StepTimerBar({
    super.key,
    required this.top,
    required this.choices,
    required this.ends,
    required this.open,
    this.runningTo,
    this.lane = 0,
    this.progress,
    required this.onChosen,
    required this.onClose,
  });

  /// Where the button's top is.
  final double top;
  final List<TimerChoice> choices;

  /// How far down each choice reaches.
  final List<double> ends;
  final bool open;

  /// How far down the running timer reaches, if there is one.
  final double? runningTo;

  /// Which place at the edge it has while running.
  final int lane;

  /// From 0 to 1.
  final ValueListenable<double>? progress;
  final ValueChanged<TimerChoice> onChosen;
  final VoidCallback onClose;

  @override
  State<StepTimerBar> createState() => _StepTimerBarState();
}

class _StepTimerBarState extends State<StepTimerBar>
    with TickerProviderStateMixin {
  /// From the button's height to all of it.
  late final _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 220),
    value: widget.open || widget.runningTo != null ? 1 : 0,
  );

  /// From the button's width to a line at the edge.
  late final _thin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: widget.runningTo != null ? 1 : 0,
  );

  // Both ways it starts fast and slows to a stop.
  late final _height = CurvedAnimation(
    parent: _grow,
    curve: const Cubic(0.1, 0.75, 0.15, 1),
    reverseCurve: Curves.easeInCubic,
  );
  late final _width = CurvedAnimation(
    parent: _thin,
    curve: Curves.easeOutCubic,
  );

  /// Kept to shrink from once it's no longer running.
  late double _runningTo = widget.runningTo ?? timerHeight;

  @override
  void didUpdateWidget(StepTimerBar old) {
    super.didUpdateWidget(old);
    final running = widget.runningTo != null;
    final ran = old.runningTo != null;
    if (running) _runningTo = widget.runningTo!;
    if (running && !ran) {
      _grow.forward();
      _thin.forward();
    } else if (widget.open && !old.open) {
      _thin.value = 0;
      _grow.forward();
    } else if (!running && !widget.open && (ran || old.open)) {
      _grow.reverse().whenComplete(() {
        if (mounted && _grow.isDismissed) _thin.value = 0;
      });
    }
  }

  @override
  void dispose() {
    _height.dispose();
    _width.dispose();
    _grow.dispose();
    _thin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_grow, _thin]),
    builder: (context, _) {
      final thin = _width.value;
      double between(double a, double b, double t) => a + (b - a) * t;
      if (_grow.isDismissed) {
        return const Positioned(top: 0, right: 0, child: SizedBox.shrink());
      }
      final width = between(timerWidth, 6, thin);
      final colors = Theme.of(context).colorScheme;
      return Positioned(
        top: widget.top,
        right: between(timerLanes, 3 + 8.0 * widget.lane.clamp(0, 3), thin),
        width: width,
        height: between(
          timerHeight,
          between(widget.ends.last, _runningTo, thin),
          _height.value,
        ),
        child: Opacity(
          // The button shows through as it leaves and comes back.
          opacity: (_height.value * 5).clamp(0, 1),
          child: Material(
            color: colors.primaryContainer,
            elevation: 4 * (1 - thin),
            borderRadius: BorderRadius.circular(width / 4),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                if (widget.progress case final progress?)
                  ValueListenableBuilder(
                    valueListenable: progress,
                    builder: (context, progress, _) => FractionallySizedBox(
                      heightFactor: progress.clamp(0, 1),
                      widthFactor: 1,
                      alignment: Alignment.topCenter,
                      child: ColoredBox(color: colors.primary),
                    ),
                  ),
                if (thin < 1 && widget.choices.length > 1)
                  Positioned(
                    top: 0,
                    left: 0,
                    width: timerWidth,
                    height: widget.ends.last,
                    child: IgnorePointer(
                      ignoring: !widget.open,
                      child: Opacity(
                        opacity: 1 - thin,
                        child: _choices(context),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _choices(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final last = widget.choices.length - 1;
    return TapRegion(
      enabled: widget.open,
      onTapOutside: (_) => widget.onClose(),
      child: Stack(
        children: [
          // The last is behind, so the ones above can have rounded ends.
          for (var i = last; i >= 0; i--)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: widget.ends[i],
              child: Material(
                color: i == last ? colors.primaryContainer : colors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                  side: i > 0 && i < last
                      ? BorderSide(color: colors.primaryContainer)
                      : BorderSide.none,
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => widget.onChosen(widget.choices[i]),
                  child: DefaultTextStyle(
                    style: theme.textTheme.bodySmall!.copyWith(
                      color: i == last
                          ? colors.onPrimaryContainer
                          : colors.onPrimary,
                    ),
                    child: Container(
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: SizedBox(
                        height: _choiceHeight - 12,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            children: [
                              Text(
                                formatDuration(widget.choices[i].length),
                                style: theme.textTheme.titleMedium!.copyWith(
                                  color: i == last
                                      ? colors.onPrimaryContainer
                                      : colors.onPrimary,
                                ),
                              ),
                              Text(widget.choices[i].name),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Where the button was, to put it back.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: timerHeight,
            child: InkWell(
              onTap: widget.onClose,
              child: Icon(
                Icons.timer_outlined,
                size: 20,
                color: colors.onPrimary,
                semanticLabel: 'Close',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
