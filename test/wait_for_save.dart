import 'package:cooking_app/recipes/recipe_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs [action], then waits for [store] to finish saving and the screen to
/// show it. The save is real file I/O, so how long it takes varies.
Future<void> waitForSave(
  WidgetTester tester,
  RecipeStore store,
  Future<void> Function() action,
) async {
  var saved = false;
  void onSaved() => saved = true;
  // The store changes in memory first, and only notifies once it's on disk.
  store.addListener(onSaved);
  await action();
  await waitUntil(tester, () => saved);
  store.removeListener(onSaved);
  await tester.pumpAndSettle();
}

/// Lets real time pass until [done], failing after 10 seconds.
Future<void> waitUntil(WidgetTester tester, bool Function() done) async {
  final waited = Stopwatch()..start();
  while (!done()) {
    if (waited.elapsed > const Duration(seconds: 10)) {
      fail('Nothing was saved within 10 seconds.');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump();
  }
}
