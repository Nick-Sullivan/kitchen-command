import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../recipes/recipe.dart';
import 'recipe_importer.dart';

/// Opens the recipe page in an in-app browser, where you can log in to your
/// own account, then saves the recipe from the loaded page. Pops with the
/// saved [Recipe], or null if cancelled.
class WebViewImportScreen extends StatefulWidget {
  const WebViewImportScreen({
    super.key,
    required this.url,
    required this.importer,
  });

  final String url;
  final RecipeImporter importer;

  @override
  State<WebViewImportScreen> createState() => _WebViewImportScreenState();
}

class _WebViewImportScreenState extends State<WebViewImportScreen> {
  late final WebViewController _controller;
  var _loading = true;
  var _saving = false;

  // Returns the text of every JSON-LD block as a JSON array of strings.
  static const _readJsonLd =
      'JSON.stringify(Array.from(document.querySelectorAll('
      '\'script[type="application/ld+json"]\')).map(s => s.textContent))';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() => _loading = true),
          onPageFinished: (_) => setState(() => _loading = false),
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final result = await _controller.runJavaScriptReturningResult(
        _readJsonLd,
      );
      final pageUrl = await _controller.currentUrl() ?? widget.url;
      final Recipe recipe = await widget.importer.fromJsonLd(
        _decodeBlocks(result),
        pageUrl,
      );
      if (mounted) Navigator.of(context).pop(recipe);
    } on Exception catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ImportException ? e.message : 'Couldn\'t read this page.',
          ),
        ),
      );
    }
  }

  /// Android returns the JS string JSON-encoded, so it may need decoding
  /// twice before it's a list.
  static List<String> _decodeBlocks(Object result) {
    Object? v = result;
    for (var i = 0; i < 2 && v is String; i++) {
      v = jsonDecode(v);
    }
    return v is List ? v.map((e) => '$e').toList() : const [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Open in browser'),
        bottom: _loading
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving || _loading ? null : _save,
        icon: _saving
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.bookmark_add_outlined),
        label: const Text('Save recipe'),
      ),
    );
  }
}
