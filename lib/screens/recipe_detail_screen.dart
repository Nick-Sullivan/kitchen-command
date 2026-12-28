import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../recipes/recipe.dart';
import '../recipes/recipe_markdown.dart';
import '../recipes/recipe_store.dart';
import '../widgets/folder_name_dialog.dart';
import '../widgets/ingredient_picker.dart';
import '../widgets/note_dialog.dart';
import '../widgets/recipe_image.dart';
import '../widgets/side_picker.dart';
import '../widgets/step_text.dart';
import 'combined_cook_screen.dart';
import 'cooking_mode_screen.dart';
import 'recipe_edit_screen.dart';

class RecipeDetailScreen extends StatelessWidget {
  const RecipeDetailScreen({
    super.key,
    required this.recipe,
    required this.store,
  });

  final Recipe recipe;
  final RecipeStore store;

  static Route<void> route(Recipe recipe, RecipeStore store) =>
      MaterialPageRoute(
        builder: (_) => RecipeDetailScreen(recipe: recipe, store: store),
      );

  Future<void> _addSides(
    BuildContext context,
    Recipe r,
    List<Recipe> others,
  ) async {
    final picked = await pickSides(context, others);
    if (picked == null) return;
    final latest = store.byId(r.id) ?? r;
    await store.update(
      latest.copyWith(
        sides: [...latest.sides, for (final p in picked) RecipeSide(p.id)],
      ),
    );
  }

  void _cook(BuildContext context, Recipe r) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => store.sidesOf(r).isEmpty
          ? CookingModeScreen(recipe: r, store: store)
          : CombinedCookScreen(recipe: r, store: store),
    ),
  );

  List<Widget> _sidesSection(BuildContext context, Recipe r) {
    final sides = store.sidesOf(r);
    final others = [
      for (final o in store.recipes)
        if (o.isComplete && o.id != r.id && !r.sides.any((s) => s.id == o.id))
          o,
    ];
    if (sides.isEmpty && others.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: Text('Sides', style: Theme.of(context).textTheme.titleLarge),
          ),
          if (others.isNotEmpty)
            IconButton(
              tooltip: 'Add sides',
              icon: const Icon(Icons.add),
              onPressed: () => _addSides(context, r, others),
            ),
        ],
      ),
      if (sides.isNotEmpty)
        Wrap(
          spacing: 8,
          children: [
            for (final (recipe: side, picked: _) in sides)
              InputChip(
                label: Text(side.title),
                onDeleted: () => store.update(
                  r.copyWith(
                    sides: [
                      for (final s in r.sides)
                        if (s.id != side.id) s,
                    ],
                  ),
                ),
              ),
          ],
        ),
    ];
  }

  Future<void> _edit(BuildContext context, Recipe r) async {
    final edited = await Navigator.of(context).push<Recipe>(
      MaterialPageRoute(
        builder: (_) => RecipeEditScreen(recipe: r, imagesDir: store.imagesDir),
      ),
    );
    if (edited != null) await store.update(edited);
  }

  /// Chips for every folder, selected for the ones this recipe is in.
  Future<void> _folders(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final r = store.byId(recipe.id) ?? recipe;
        Future<void> set(List<String> folders) =>
            store.update(r.copyWith(folders: folders));
        final names = {...store.folders, ...r.folders}.toList();
        return SafeArea(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Folders', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in names)
                      FilterChip(
                        label: Text(f),
                        selected: r.folders.contains(f),
                        onSelected: (on) => set(
                          on
                              ? [...r.folders, f]
                              : [
                                  for (final x in r.folders)
                                    if (x != f) x,
                                ],
                        ),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add),
                      label: const Text('New folder'),
                      onPressed: () async {
                        final name = await askFolderName(
                          context,
                          title: 'New folder',
                        );
                        if (name != null && !r.folders.contains(name)) {
                          await set([...r.folders, name]);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Future<void> _shop(BuildContext context, Recipe r) async {
    final lines = await pickIngredients(context, r.ingredients);
    if (lines == null) return;
    final added = store.shoppingList.addIngredients(lines);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(switch (added) {
            0 => 'Already on shopping list',
            1 => '1 item added to shopping list',
            _ => '$added items added to shopping list',
          }),
        ),
      );
  }

  /// Adds a note dated today, or edits or deletes [note].
  Future<void> _note(BuildContext context, Recipe r, [RecipeNote? note]) async {
    final change = await askNote(context, note: note);
    if (change == null) return;
    final latest = store.byId(r.id) ?? r;
    final notes = [...latest.notes];
    final i = note == null ? -1 : notes.indexOf(note);
    if (note == null) {
      notes.insert(0, RecipeNote(date: DateTime.now(), text: change.text));
    } else if (i < 0) {
      return;
    } else if (change.delete) {
      notes.removeAt(i);
    } else {
      notes[i] = RecipeNote(date: note.date, text: change.text);
    }
    await store.update(latest.copyWith(notes: notes));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    // Shows the latest saved version, so edits appear straight away.
    builder: (context, _) => _build(context, store.byId(recipe.id) ?? recipe),
  );

  Widget _build(BuildContext context, Recipe r) {
    final theme = Theme.of(context);
    final facts = [
      if (r.yield != null) ('Yield', r.yield!),
      if (r.totalTime != null) ('Time', formatDuration(r.totalTime!)),
      if (r.prepTime != null) ('Prep', formatDuration(r.prepTime!)),
      if (r.cookTime != null) ('Cook', formatDuration(r.cookTime!)),
    ];
    var stepNumber = 0;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Backs the icons so they're readable over any photo.
          IconButtonTheme(
            data: IconButtonThemeData(
              style: r.imagePath == null
                  ? null
                  : IconButton.styleFrom(
                      backgroundColor: theme.colorScheme.surface.withValues(
                        alpha: 0.8,
                      ),
                    ),
            ),
            child: SliverAppBar(
              pinned: true,
              expandedHeight: r.imagePath == null ? null : 260,
              flexibleSpace: r.imagePath == null
                  ? null
                  : FlexibleSpaceBar(background: RecipeImage(r)),
              actions: [
                IconButton(
                  tooltip: 'Folders',
                  icon: Icon(
                    r.folders.isEmpty ? Icons.folder_outlined : Icons.folder,
                  ),
                  onPressed: () => _folders(context),
                ),
                IconButton(
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () {
                    store.lastSharedId = r.id;
                    SharePlus.instance.share(
                      ShareParams(text: recipeToMarkdown(r), subject: r.title),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(context, r),
                ),
                if (r.sourceUrl != null)
                  IconButton(
                    tooltip: 'Open original',
                    icon: const Icon(Icons.open_in_new),
                    onPressed: () => launchUrl(
                      Uri.parse(r.sourceUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
            sliver: SliverList.list(
              children: [
                Text(r.title, style: theme.textTheme.headlineSmall),
                if (r.author != null) ...[
                  const SizedBox(height: 4),
                  Text(r.author!, style: theme.textTheme.titleSmall),
                ],
                if (facts.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    children: [
                      for (final (label, value) in facts)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: theme.textTheme.labelSmall),
                            Text(value, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                    ],
                  ),
                ],
                if (r.description != null) ...[
                  const SizedBox(height: 16),
                  Text(r.description!, style: theme.textTheme.bodyMedium),
                ],
                if (r.isComplete) ..._sidesSection(context, r),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Ingredients',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    if (r.ingredients.isNotEmpty) ...[
                      IconButton(
                        tooltip: 'Add to shopping list',
                        icon: const Icon(Icons.add_shopping_cart),
                        onPressed: () => _shop(context, r),
                      ),
                      IconButton(
                        tooltip: 'Share ingredients',
                        icon: const Icon(Icons.share_outlined),
                        // One per line, so a shopping list app such as
                        // OurGroceries adds each as an item.
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(
                            text: r.ingredients.join('\n'),
                            subject: r.title,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                for (final i in r.ingredients)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('•  '),
                        Expanded(child: Text(i)),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                Text('Preparation', style: theme.textTheme.titleLarge),
                for (final g in r.stepGroups) ...[
                  if (g.name != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(g.name!, style: theme.textTheme.titleMedium),
                    ),
                  for (final s in g.steps)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Step ${++stepNumber}',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 2),
                          StepText(
                            s,
                            ingredients: r.ingredients,
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text('Notes', style: theme.textTheme.titleLarge),
                    ),
                    IconButton(
                      tooltip: 'Add note',
                      icon: const Icon(Icons.add),
                      onPressed: () => _note(context, r),
                    ),
                  ],
                ),
                for (final n in r.notes)
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _note(context, r, n),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatDate(n.date),
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(n.text, style: theme.textTheme.bodyLarge),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: r.isComplete
          ? FloatingActionButton.extended(
              onPressed: () => _cook(context, r),
              icon: const Icon(Icons.soup_kitchen_outlined),
              label: const Text('Cook'),
            )
          : null,
    );
  }
}
