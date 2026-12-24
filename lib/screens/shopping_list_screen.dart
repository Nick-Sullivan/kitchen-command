import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../recipes/shopping_list.dart';

class ShoppingListScreen extends StatelessWidget {
  const ShoppingListScreen({super.key, required this.list});

  final ShoppingList list;

  Future<void> _clear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear shopping list?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) list.clear();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: list,
    builder: (context, _) {
      final items = list.items;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Shopping list'),
          actions: [
            if (items.isNotEmpty) ...[
              IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _clear(context),
              ),
              IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_outlined),
                // One per line, so a shopping list app such as OurGroceries
                // adds each as an item.
                onPressed: () => SharePlus.instance.share(
                  ShareParams(text: items.join('\n'), subject: 'Shopping list'),
                ),
              ),
            ],
          ],
        ),
        body: items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Add ingredients from a recipe.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              )
            : ListView(
                children: [
                  for (final item in items)
                    ListTile(
                      key: ValueKey(item),
                      title: Text(item),
                      trailing: IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.close),
                        onPressed: () => list.remove(item),
                      ),
                    ),
                ],
              ),
      );
    },
  );
}
