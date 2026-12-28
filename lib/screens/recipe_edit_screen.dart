import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../recipes/recipe.dart';
import '../recipes/recipe_text.dart';

/// Writes a new recipe, or edits [recipe]. Pops with the result; the caller
/// saves it.
class RecipeEditScreen extends StatefulWidget {
  const RecipeEditScreen({super.key, this.recipe, required this.imagesDir});

  final Recipe? recipe;

  /// Where picked photos are copied, next to the other recipe photos.
  final Directory imagesDir;

  @override
  State<RecipeEditScreen> createState() => _RecipeEditScreenState();
}

class _RecipeEditScreenState extends State<RecipeEditScreen> {
  late final String _id =
      widget.recipe?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
  late final _title = TextEditingController(text: widget.recipe?.title);
  late final _yield = TextEditingController(text: widget.recipe?.yield);
  late final _minutes = TextEditingController(
    text: widget.recipe?.totalTime?.inMinutes.toString(),
  );
  late final _description = TextEditingController(
    text: widget.recipe?.description,
  );
  late final _ingredients = TextEditingController(
    text: widget.recipe?.ingredients.join('\n'),
  );
  late final _steps = TextEditingController(
    text: stepsToText(widget.recipe?.stepGroups ?? const []),
  );
  late String? _imagePath = widget.recipe?.imagePath;

  /// Photos copied in this session, deleted if they don't end up used.
  final _copiedPhotos = <String>[];
  late final String _initial = _snapshot();

  List<TextEditingController> get _fields => [
    _title,
    _yield,
    _minutes,
    _description,
    _ingredients,
    _steps,
  ];

  String _snapshot() =>
      [for (final c in _fields) c.text.trim(), _imagePath ?? ''].join('\u0000');

  bool get _changed => _snapshot() != _initial;

  @override
  void initState() {
    super.initState();
    _initial; // capture the starting values
    for (final c in _fields) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<Object>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            if (_imagePath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove photo'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (source == null) return;
    if (source == 'remove') {
      setState(() => _imagePath = null);
      return;
    }
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source as ImageSource,
        maxWidth: 1600,
        imageQuality: 85,
      );
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Couldn\'t open that.')));
      }
      return;
    }
    if (picked == null) return;
    await widget.imagesDir.create(recursive: true);
    final dest =
        '${widget.imagesDir.path}/${_id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(picked.path).copy(dest);
    _copiedPhotos.add(dest);
    if (mounted) setState(() => _imagePath = dest);
  }

  /// Deletes copied photos other than [keep].
  void _cleanUpPhotos({String? keep}) {
    for (final p in _copiedPhotos) {
      if (p != keep) {
        try {
          File(p).deleteSync();
        } on FileSystemException {
          // Already gone.
        }
      }
    }
  }

  void _save() {
    final old = widget.recipe;
    final minutes = int.tryParse(_minutes.text.trim());
    String? optional(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();

    final recipe = Recipe(
      id: _id,
      sourceUrl: old?.sourceUrl,
      title: _title.text.trim(),
      author: old?.author,
      description: optional(_description),
      yield: optional(_yield),
      totalTime: minutes == null || minutes <= 0
          ? null
          : Duration(minutes: minutes),
      prepTime: old?.prepTime,
      cookTime: old?.cookTime,
      ingredients: textToLines(_ingredients.text),
      stepGroups: textToSteps(_steps.text),
      imageUrl: old?.imageUrl,
      imagePath: _imagePath,
      savedAt: old?.savedAt ?? DateTime.now(),
      folders: old?.folders ?? const [],
      notes: old?.notes ?? const [],
      sides: old?.sides ?? const [],
      stepOrder: old?.stepOrder ?? const [],
    );
    _cleanUpPhotos(keep: _imagePath);
    Navigator.of(context).pop(recipe);
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      _cleanUpPhotos();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = SizedBox(height: 16);

    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.recipe == null ? 'New recipe' : 'Edit recipe'),
          actions: [
            TextButton(
              onPressed: _title.text.trim().isEmpty ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            InkWell(
              onTap: _pickPhoto,
              borderRadius: BorderRadius.circular(12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: _imagePath == null
                      ? ColoredBox(
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_a_photo_outlined,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Add photo',
                                style: theme.textTheme.labelLarge,
                              ),
                            ],
                          ),
                        )
                      : Image.file(File(_imagePath!), fit: BoxFit.cover),
                ),
              ),
            ),
            gap,
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _yield,
                    decoration: const InputDecoration(labelText: 'Yield'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Time',
                      suffixText: 'min',
                    ),
                  ),
                ),
              ],
            ),
            gap,
            TextField(
              controller: _description,
              minLines: 1,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            gap,
            TextField(
              controller: _ingredients,
              minLines: 4,
              maxLines: null,
              decoration: const InputDecoration(
                labelText: 'Ingredients',
                hintText: 'One per line',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            gap,
            TextField(
              controller: _steps,
              minLines: 6,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Preparation',
                hintText: 'One step per line · # for a heading',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
