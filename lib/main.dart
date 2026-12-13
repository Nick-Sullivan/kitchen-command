import 'package:flutter/material.dart';

import 'import/import_flow.dart';
import 'import/recipe_importer.dart';
import 'import/share_receiver.dart';
import 'recipes/recipe_store.dart';
import 'screens/recipe_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await RecipeStore.open();
  runApp(
    MyApp(
      store: store,
      importer: HttpRecipeImporter(store),
      shareReceiver: ShareReceiver(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    required this.store,
    required this.importer,
    this.shareReceiver,
  });

  final RecipeStore store;
  final RecipeImporter importer;

  /// Null in tests, where there's no platform Share menu.
  final ShareReceiver? shareReceiver;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.shareReceiver?.listen(_onShared);
  }

  @override
  void dispose() {
    widget.shareReceiver?.dispose();
    super.dispose();
  }

  void _onShared(String text) {
    // Wait for the first frame so there's a navigator to show progress in.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigatorKey.currentContext;
      if (context == null) return;
      importAndOpen(
        context,
        text: text,
        store: widget.store,
        importer: widget.importer,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kitchen Command',
      navigatorKey: _navigatorKey,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFB5452B)),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB5452B),
          brightness: Brightness.dark,
        ),
      ),
      home: RecipeListScreen(store: widget.store, importer: widget.importer),
    );
  }
}
