import 'dart:io';

import 'package:flutter/material.dart';

import '../recipes/recipe.dart';

/// The recipe's saved photo, or a placeholder if it has none.
class RecipeImage extends StatelessWidget {
  const RecipeImage(this.recipe, {super.key, this.fit = BoxFit.cover});

  final Recipe recipe;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final path = recipe.imagePath;
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.restaurant,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
    if (path == null) return placeholder;
    return Image.file(
      File(path),
      fit: fit,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
