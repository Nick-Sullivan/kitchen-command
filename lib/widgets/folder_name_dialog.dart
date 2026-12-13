import 'package:flutter/material.dart';

/// Asks for a folder name. Null if cancelled or left blank. Commas are
/// dropped, because the text format lists folders separated by commas.
Future<String?> askFolderName(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _FolderNameDialog(title: title, initial: initial),
  );
  final clean = name?.replaceAll(',', ' ').replaceAll(RegExp(r'\s+'), ' ');
  return clean == null || clean.trim().isEmpty ? null : clean.trim();
}

class _FolderNameDialog extends StatefulWidget {
  const _FolderNameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_FolderNameDialog> createState() => _FolderNameDialogState();
}

class _FolderNameDialogState extends State<_FolderNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void submit() => Navigator.pop(context, _controller.text);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Name'),
        onSubmitted: (_) => submit(),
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
