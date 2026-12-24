import 'package:flutter/material.dart';

/// Asks which of [ingredients] to add to the shopping list. Returns the lines
/// ticked, or null if cancelled.
Future<List<String>?> pickIngredients(
  BuildContext context,
  List<String> ingredients,
) => showModalBottomSheet<List<String>>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _IngredientPicker(ingredients),
);

class _IngredientPicker extends StatefulWidget {
  const _IngredientPicker(this.ingredients);

  final List<String> ingredients;

  @override
  State<_IngredientPicker> createState() => _IngredientPickerState();
}

class _IngredientPickerState extends State<_IngredientPicker> {
  late final _ticked = List.filled(widget.ingredients.length, false);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            'Add to shopping list',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _ticked.length,
            itemBuilder: (context, i) => CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: Text(widget.ingredients[i]),
              value: _ticked[i],
              onChanged: (v) => setState(() => _ticked[i] = v ?? false),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: FilledButton(
            onPressed: _ticked.contains(true)
                ? () => Navigator.pop(context, [
                    for (final (i, line) in widget.ingredients.indexed)
                      if (_ticked[i]) line,
                  ])
                : null,
            child: const Text('Add'),
          ),
        ),
      ],
    ),
  );
}
