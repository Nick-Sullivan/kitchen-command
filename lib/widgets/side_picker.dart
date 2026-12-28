import 'package:flutter/material.dart';

import '../recipes/recipe.dart';
import 'recipe_image.dart';

/// Asks which of [recipes] to cook as sides. Null if cancelled.
Future<List<Recipe>?> pickSides(BuildContext context, List<Recipe> recipes) =>
    showModalBottomSheet<List<Recipe>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SidePicker(recipes),
    );

class _SidePicker extends StatefulWidget {
  const _SidePicker(this.recipes);

  final List<Recipe> recipes;

  @override
  State<_SidePicker> createState() => _SidePickerState();
}

class _SidePickerState extends State<_SidePicker> {
  final _ticked = <Recipe>[];

  /// The folder being shown; null for all recipes.
  String? _folder;

  late final _folders = {for (final r in widget.recipes) ...r.folders}.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final r in widget.recipes)
        if (_folder == null || r.folders.contains(_folder)) r,
    ];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Add sides',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (_folders.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  for (final f in <String?>[null, ..._folders])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f ?? 'All'),
                        selected: _folder == f,
                        onSelected: (_) => setState(() => _folder = f),
                      ),
                    ),
                ],
              ),
            ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: shown.length,
              itemBuilder: (context, i) {
                final r = shown[i];
                return CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  secondary: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox.square(
                      dimension: 64,
                      child: RecipeImage(r),
                    ),
                  ),
                  title: Text(r.title),
                  value: _ticked.contains(r),
                  onChanged: (on) => setState(
                    () => on == true ? _ticked.add(r) : _ticked.remove(r),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: FilledButton(
              onPressed: _ticked.isEmpty
                  ? null
                  : () => Navigator.pop(context, _ticked),
              child: const Text('Add'),
            ),
          ),
        ],
      ),
    );
  }
}
