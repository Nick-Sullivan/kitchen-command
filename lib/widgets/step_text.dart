import 'package:flutter/material.dart';

import '../recipes/ingredient_match.dart';

/// A step with each ingredient's amount after its mention: "Add the salt
/// (1 tsp)". The amounts are in the primary colour unless [crossedOut].
class StepText extends StatelessWidget {
  const StepText(
    this.text, {
    super.key,
    required this.ingredients,
    this.style,
    this.crossedOut = false,
  });

  final String text;
  final List<String> ingredients;
  final TextStyle? style;
  final bool crossedOut;

  @override
  Widget build(BuildContext context) {
    final amountStyle = crossedOut
        ? null
        : TextStyle(color: Theme.of(context).colorScheme.primary);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final u in findIngredientUses(text, ingredients)) {
      spans
        ..add(TextSpan(text: text.substring(at, u.end)))
        ..add(TextSpan(text: ' (${u.amount})', style: amountStyle));
      at = u.end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(children: spans), style: style);
  }
}
