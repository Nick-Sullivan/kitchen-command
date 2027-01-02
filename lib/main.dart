import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'import/import_flow.dart';
import 'import/recipe_importer.dart';
import 'import/share_receiver.dart';
import 'loading_cover.dart';
import 'recipes/recipe_store.dart';
import 'screens/recipe_list_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Behind the system bars, as Android 15 and later always do: the launch
  // screen's picture is centred on the whole screen, and the app's has to match.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await LoadingPancakes.precache();
  runApp(LoadingCover(app: _open()));
}

Future<Widget> _open() async {
  final store = await RecipeStore.open();
  return MyApp(
    store: store,
    importer: HttpRecipeImporter(store),
    shareReceiver: ShareReceiver(),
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
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: RecipeListScreen(store: widget.store, importer: widget.importer),
    );
  }
}
