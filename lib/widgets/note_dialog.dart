import 'package:flutter/material.dart';

import '../recipes/recipe.dart';

/// What the note dialog ended with: new text, or [delete].
typedef NoteChange = ({String text, bool delete});

/// Asks for a new note, or edits [note] (which can also be deleted). Null
/// if cancelled.
Future<NoteChange?> askNote(BuildContext context, {RecipeNote? note}) =>
    showDialog<NoteChange>(
      context: context,
      builder: (_) => _NoteDialog(note: note),
    );

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({this.note});

  final RecipeNote? note;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _text = TextEditingController(text: widget.note?.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final note = widget.note;
    final navigator = Navigator.of(context);
    return AlertDialog(
      title: Text(note == null ? 'Add note' : formatDate(note.date)),
      content: TextField(
        controller: _text,
        autofocus: true,
        minLines: 3,
        maxLines: 10,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        if (note != null)
          TextButton(
            onPressed: () => navigator.pop((text: '', delete: true)),
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => navigator.pop(),
          child: const Text('Cancel'),
        ),
        ListenableBuilder(
          listenable: _text,
          builder: (context, _) => TextButton(
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => navigator.pop((text: _text.text.trim(), delete: false)),
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }
}
