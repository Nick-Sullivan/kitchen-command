import 'package:flutter/material.dart';

import 'step_text.dart';

/// An ingredient or, with a [label], a step in large text. Ticking it crosses
/// it out.
class CookingItem extends StatelessWidget {
  const CookingItem({
    super.key,
    this.label,
    required this.text,
    required this.done,
    required this.onChanged,
    this.ingredients = const [],
    this.actions = const [],
    this.trailing,
  });

  final String? label;
  final String text;
  final List<String> ingredients;
  final bool done;
  final ValueChanged<bool> onChanged;

  /// Below the text.
  final List<Widget> actions;
  final Widget? trailing;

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
      secondary: trailing,
      onChanged: (v) => onChanged(v ?? false),
      title: label == null
          ? body
          : Text(label!, style: crossed(theme.textTheme.labelLarge)),
      subtitle: label == null ? null : body,
    );
    if (actions.isEmpty) return tile;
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
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ),
      ],
    );
  }
}
