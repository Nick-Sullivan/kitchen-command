import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../import/import_flow.dart';
import '../import/recipe_importer.dart';
import '../recipes/recipe.dart';
import '../recipes/recipe_markdown.dart';
import '../recipes/recipe_store.dart';
import '../widgets/folder_name_dialog.dart';
import '../widgets/recipe_image.dart';
import 'recipe_detail_screen.dart';
import 'recipe_edit_screen.dart';
import 'shopping_list_screen.dart';

class RecipeListScreen extends StatefulWidget {
  const RecipeListScreen({
    super.key,
    required this.store,
    required this.importer,
  });

  final RecipeStore store;
  final RecipeImporter importer;

  @override
  State<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends State<RecipeListScreen> {
  RecipeStore get store => widget.store;
  RecipeImporter get importer => widget.importer;

  /// The folder being shown; null for all recipes.
  String? _folder;

  Future<void> _folderMenu(String folder) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename folder'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Delete folder'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'rename') {
      final name = await askFolderName(
        context,
        title: 'Rename folder',
        initial: folder,
      );
      if (name == null || name == folder) return;
      await store.renameFolder(folder, name);
      if (_folder == folder) setState(() => _folder = name);
    } else if (choice == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Delete $folder?'),
          content: const Text('Its recipes stay saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await store.deleteFolder(folder);
      if (_folder == folder) setState(() => _folder = null);
    }
  }

  Widget _folderChips(List<String> folders) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Row(
      children: [
        for (final f in <String?>[null, ...folders])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onLongPress: f == null ? null : () => _folderMenu(f),
              child: ChoiceChip(
                label: Text(f ?? 'All'),
                selected: _folder == f,
                onSelected: (_) => setState(() => _folder = f),
              ),
            ),
          ),
      ],
    ),
  );

  Future<void> _add(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('Paste link or recipe'),
              onTap: () => Navigator.pop(context, 'link'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Write recipe'),
              onTap: () => Navigator.pop(context, 'write'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'link') {
      await _addByLink(context);
    } else if (choice == 'write') {
      await _write(context);
    }
  }

  Future<void> _write(BuildContext context) async {
    final navigator = Navigator.of(context);
    final recipe = await navigator.push<Recipe>(
      MaterialPageRoute(
        builder: (_) => RecipeEditScreen(imagesDir: store.imagesDir),
      ),
    );
    if (recipe == null) return;
    final saved = await store.add(recipe);
    navigator.push(RecipeDetailScreen.route(saved, store));
  }

  Future<void> _addByLink(BuildContext context) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _AddLinkDialog(),
    );
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    await importAndOpen(context, text: text, store: store, importer: importer);
  }

  /// Writes every recipe to one Markdown file and opens the Share menu, so
  /// it can go to Drive, email or Files.
  Future<void> _backUp() async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/kitchen-command-${isoDate(DateTime.now())}.md',
    );
    await file.writeAsString(recipesToMarkdown(store.recipes));
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'text/markdown')]),
    );
  }

  Future<void> _restore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickFiles(withData: true);
    final bytes = picked?.files.single.bytes;
    if (bytes == null) return;
    final recipes = markdownToRecipes(utf8.decode(bytes, allowMalformed: true));
    if (recipes.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No recipes found in that file.')),
      );
      return;
    }
    final added = await store.addMissing(recipes);
    final skipped = recipes.length - added.length;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          [
            'Restored ${_count(added.length)}.',
            if (skipped > 0) '${_count(skipped)} already saved.',
          ].join(' '),
        ),
      ),
    );
    // Photos aren't in the file; fetch them again in the background.
    importer.downloadPhotos(added);
  }

  static String _count(int n) => n == 1 ? '1 recipe' : '$n recipes';

  Future<bool> _confirmDelete(BuildContext context, Recipe recipe) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${recipe.title}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recipes'),
        actions: [
          IconButton(
            tooltip: 'Shopping list',
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ShoppingListScreen(list: store.shoppingList),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => PopupMenuButton<String>(
              onSelected: (choice) =>
                  choice == 'backup' ? _backUp() : _restore(context),
              itemBuilder: (_) => [
                if (store.recipes.isNotEmpty)
                  const PopupMenuItem(value: 'backup', child: Text('Back up')),
                const PopupMenuItem(value: 'restore', child: Text('Restore')),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add recipe',
        onPressed: () => _add(context),
        child: const Icon(Icons.add),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final folders = store.folders;
          // A folder disappears when its last recipe leaves it.
          final folder = folders.contains(_folder) ? _folder : null;
          final recipes = [
            for (final r in store.recipes)
              if (folder == null || r.folders.contains(folder)) r,
          ];
          if (recipes.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Share a recipe to Kitchen Command, or tap + to add one.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            );
          }
          final chips = folders.isNotEmpty;
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: recipes.length + (chips ? 1 : 0),
            itemBuilder: (context, i) {
              if (chips && i == 0) return _folderChips(folders);
              final r = recipes[i - (chips ? 1 : 0)];
              return Dismissible(
                key: ValueKey(r.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: Theme.of(context).colorScheme.errorContainer,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: const Icon(Icons.delete_outline),
                ),
                confirmDismiss: (_) => _confirmDelete(context, r),
                onDismissed: (_) => store.delete(r),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox.square(
                      dimension: 64,
                      child: RecipeImage(r),
                    ),
                  ),
                  title: Text(r.title),
                  subtitle: _subtitle(r) == null ? null : Text(_subtitle(r)!),
                  onTap: () => Navigator.of(
                    context,
                  ).push(RecipeDetailScreen.route(r, store)),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static String? _subtitle(Recipe r) {
    final parts = [
      if (r.totalTime != null) formatDuration(r.totalTime!),
      if (r.author != null) r.author!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class _AddLinkDialog extends StatefulWidget {
  const _AddLinkDialog();

  @override
  State<_AddLinkDialog> createState() => _AddLinkDialogState();
}

class _AddLinkDialogState extends State<_AddLinkDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void submit() => Navigator.pop(context, _controller.text);
    return AlertDialog(
      title: const Text('Add recipe'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        // Several lines, so a pasted recipe keeps its line breaks.
        keyboardType: TextInputType.multiline,
        minLines: 1,
        maxLines: 8,
        decoration: const InputDecoration(
          hintText: 'https://cooking.nytimes.com/recipes/…',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: submit, child: const Text('Save')),
      ],
    );
  }
}
