import 'dart:io';

import 'package:cooking_app/recipes/recipe.dart';
import 'package:cooking_app/recipes/recipe_store.dart';
import 'package:cooking_app/screens/combined_cook_screen.dart';
import 'package:cooking_app/screens/cooking_mode_screen.dart';
import 'package:cooking_app/screens/recipe_detail_screen.dart';
import 'package:cooking_app/widgets/cooking_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Recipe dish(String title, List<String> steps, {String? folder}) => Recipe(
  id: title,
  title: title,
  ingredients: ['$title salt'],
  stepGroups: [StepGroup(steps: steps)],
  savedAt: DateTime(2026, 1, 1),
  folders: [if (folder != null) folder],
);

final kiev = dish('Kiev', ['Bake for 25 minutes.']);
final veg = dish('Veg', ['Roast for 15 minutes.'], folder: 'Sides');
final mash = dish('Mash', ['Peel.', 'Mash.']);

void main() {
  late Directory dir;
  late RecipeStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('recipes');
    store = RecipeStore(dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> save(WidgetTester tester, List<Recipe> recipes) =>
      tester.runAsync(() async {
        for (final r in recipes) {
          await store.add(r);
        }
      });

  /// For screens opened by the app itself, with its real wakelock plugin.
  void fakeWakelock(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler(
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
      (_) async => const StandardMessageCodec().encodeMessage([null]),
    );
  }

  /// Taps something that saves a recipe, which needs real file I/O.
  Future<void> tapAndSave(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      // Each stage of the save finishes in real time, then needs a pump.
      for (var i = 0; i < 10; i++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('sides are picked, filtered by folder, and removed', (
    tester,
  ) async {
    await save(tester, [kiev, veg, mash]);
    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: kiev, store: store),
      ),
    );
    await tester.tap(find.byTooltip('Add sides'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Kiev'), findsNothing);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Mash'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Sides'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'Mash'), findsNothing);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Veg'));
    await tester.pump();
    await tapAndSave(tester, find.widgetWithText(FilledButton, 'Add'));
    expect(store.byId('Kiev')!.sides.map((s) => s.id), ['Mash', 'Veg']);
    expect(find.byType(InputChip), findsNWidgets(2));

    await tapAndSave(
      tester,
      find.descendant(
        of: find.widgetWithText(InputChip, 'Mash'),
        matching: find.byIcon(Icons.clear),
      ),
    );
    expect(find.byType(InputChip), findsOneWidget);
    // Saved for next time.
    expect(RecipeStore(dir).byId('Kiev')!.sides.single.id, 'Veg');
  });

  testWidgets('sides are chosen for each cook and remembered', (tester) async {
    fakeWakelock(tester);
    final main = kiev.copyWith(
      sides: const [RecipeSide('Veg'), RecipeSide('Mash'), RecipeSide('Gone')],
    );
    await save(tester, [main, veg, mash]);
    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: main, store: store),
      ),
    );
    await tester.tap(find.text('Cook'));
    await tester.pumpAndSettle();
    expect(find.text('Kiev + 2 sides'), findsOneWidget);
    await tester.ensureVisible(find.text('Mash salt', skipOffstage: false));
    await tester.tap(find.text('Mash salt'));
    await tester.pumpAndSettle();

    final vegChip = find.widgetWithText(FilterChip, 'Veg');
    await tester.ensureVisible(
      find.widgetWithText(FilterChip, 'Veg', skipOffstage: false),
    );
    await tester.pumpAndSettle();
    final chipBefore = tester.getRect(vegChip);
    await tapAndSave(tester, vegChip);
    expect(tester.getRect(vegChip), chipBefore);
    expect(find.text('Kiev + 1 side'), findsOneWidget);
    expect(find.text('Veg salt'), findsNothing);
    // Its tick stays, though it's now the first side.
    final box = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Mash salt'),
    );
    expect(box.value, isTrue);

    await tapAndSave(tester, find.widgetWithText(FilterChip, 'Mash'));
    expect(find.text('25 min', skipOffstage: false), findsOneWidget);
    await tapAndSave(tester, find.widgetWithText(FilterChip, 'Mash'));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsNWidgets(2));
    await tester.tap(find.text('Cook'));
    await tester.pumpAndSettle();
    expect(find.text('Kiev + 1 side'), findsOneWidget);
    expect(tester.widget<FilterChip>(vegChip).selected, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Cook without sides opens cooking mode', (tester) async {
    await save(tester, [kiev, veg]);
    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: kiev, store: store),
      ),
    );
    await tester.tap(find.text('Cook'));
    await tester.pumpAndSettle();
    expect(find.byType(CookingModeScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no Sides with nothing else to cook', (tester) async {
    await save(tester, [kiev]);
    await tester.pumpWidget(
      MaterialApp(
        home: RecipeDetailScreen(recipe: kiev, store: store),
      ),
    );
    expect(find.text('Sides'), findsNothing);
  });

  group('timers', () {
    final bake = dish('Kiev', [
      'Bake for 25 minutes.',
    ]).copyWith(sides: const [RecipeSide('Veg')]);
    final roast = dish('Veg', ['Roast for 15 minutes.', 'Serve.']);
    late List<(int, String)> started;
    late DateTime now;
    var works = true;

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2220);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      started = [];
      now = DateTime(2026);
      works = true;
      await save(tester, [bake, roast]);
      await tester.pumpWidget(
        MaterialApp(
          home: CombinedCookScreen(
            recipe: bake,
            store: store,
            keepAwake: (_) {},
            now: () => now,
            startTimer: (length, label) async {
              if (works) started.add((length.inMinutes, label));
              return works;
            },
          ),
        ),
      );
      await tester.ensureVisible(find.text('Preparation', skipOffstage: false));
      await tester.pumpAndSettle();
    }

    Future<void> pass(WidgetTester tester, Duration time) async {
      now = now.add(time);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    double middle(WidgetTester tester, String step) =>
        tester.getCenter(find.widgetWithText(CookingItem, step)).dy;

    testWidgets('a bar grows to the steps where they\'re up', (tester) async {
      await open(tester);
      final before = [
        for (final e in find.byType(CookingItem).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
      await tester.tap(find.text('25 min'));
      await tester.pumpAndSettle();
      expect([
        for (final e in find.byType(CookingItem).evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ], before);
      double end(String name) => tester
          .getRect(
            find
                .ancestor(of: find.text(name), matching: find.byType(InkWell))
                .first,
          )
          .bottom;
      // Its last pixel is level with the bottom of a button on that step.
      final veg = tester.getCenter(find.text('15 min')).dy;
      expect(end('Next step'), moreOrLessEquals(veg + 22, epsilon: 9));
      expect(
        end('Bake'),
        moreOrLessEquals(middle(tester, 'Serve.') + 22, epsilon: 1),
      );
      await tester.tap(find.text('Next step'));
      await tester.pumpAndSettle();
      expect(find.text('Next step'), findsNothing);
      expect(find.text('10:00'), findsOneWidget);
      expect(started, [(10, 'Veg: Put in the oven')]);
    });

    testWidgets('one tap starts the only one there is', (tester) async {
      await open(tester);
      await tester.tap(find.text('15 min'));
      await tester.pumpAndSettle();
      expect(started, [(15, 'Veg: Roast')]);
      await pass(tester, const Duration(minutes: 5, seconds: 30));
      expect(find.text('9:30'), findsOneWidget);
      Color? serve() => tester
          .widget<Material>(
            find
                .ancestor(
                  of: find.widgetWithText(CookingItem, 'Serve.'),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color;
      expect(serve(), Colors.transparent);
      await pass(tester, const Duration(minutes: 10));
      expect(find.text('15 min'), findsOneWidget);
      expect(serve(), isNot(Colors.transparent));
      await tester.tap(find.text('Serve.'));
      await tester.pumpAndSettle();
      expect(serve(), Colors.transparent);
    });

    testWidgets('a tap elsewhere or Back closes the bar', (tester) async {
      await open(tester);
      await tester.tap(find.text('25 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preparation'));
      await tester.pumpAndSettle();
      expect(find.text('Next step'), findsNothing);
      await tester.tap(find.text('25 min'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Next step'), findsNothing);
      expect(started, isEmpty);
    });

    testWidgets('a running one can be hidden and put back', (tester) async {
      await open(tester);
      await tester.tap(find.text('15 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15:00'));
      await tester.pumpAndSettle();
      expect(find.text('15 min'), findsOneWidget);
      expect(find.text('Still set in the clock app'), findsOneWidget);
      await pass(tester, const Duration(minutes: 1));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('14:00'), findsOneWidget);
      expect(started, hasLength(1));
    });

    testWidgets('without a clock app nothing runs', (tester) async {
      await open(tester);
      works = false;
      await tester.tap(find.text('15 min'));
      await tester.pumpAndSettle();
      expect(find.text('No clock app found'), findsOneWidget);
      expect(find.text('15 min'), findsOneWidget);
    });

    testWidgets('near the bottom, the choices still fit', (tester) async {
      await open(tester);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(
        position.pixels - (780 - tester.getCenter(find.text('25 min')).dy),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('25 min'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Bake')).bottom, lessThan(807));
      await tester.tap(find.text('Bake'));
      await tester.pumpAndSettle();
      expect(started, [(25, 'Kiev: Bake')]);
    });
  });

  testWidgets('Reorder steps swaps the timers for handles', (tester) async {
    final main = kiev.copyWith(sides: const [RecipeSide('Veg')]);
    await save(tester, [main, veg]);
    await tester.pumpWidget(
      MaterialApp(
        home: CombinedCookScreen(recipe: main, store: store, keepAwake: (_) {}),
      ),
    );
    final button = find.widgetWithText(
      TextButton,
      'Reorder steps',
      skipOffstage: false,
    );
    final handles = find.byIcon(Icons.drag_handle, skipOffstage: false);
    final timers = find.byIcon(Icons.timer_outlined, skipOffstage: false);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(handles, findsNothing);
    expect(timers, findsNWidgets(2));

    final before = tester.getRect(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(handles, findsNWidgets(2));
    expect(timers, findsNothing);
    expect(tester.getRect(button), before);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(handles, findsNothing);
    expect(timers, findsNWidgets(2));
  });

  testWidgets('a step is dragged to a new place and stays there', (
    tester,
  ) async {
    final main = kiev.copyWith(sides: const [RecipeSide('Mash')]);
    await save(tester, [main, mash]);
    Widget screen() => MaterialApp(
      home: CombinedCookScreen(
        key: UniqueKey(),
        recipe: main,
        store: store,
        keepAwake: (_) {},
      ),
    );
    double y(String text) =>
        tester.getTopLeft(find.text(text, skipOffstage: false)).dy;
    await tester.pumpWidget(screen());
    expect(y('Peel.'), lessThan(y('Mash.')));

    final reorder = find.text('Reorder steps', skipOffstage: false);
    await tester.ensureVisible(reorder);
    await tester.tap(reorder);
    await tester.pumpAndSettle();
    final peel = find.text('Peel.', skipOffstage: false);
    await tester.ensureVisible(peel);
    await tester.pumpAndSettle();
    final handle = find.descendant(
      of: find.widgetWithText(CookingItem, 'Peel.'),
      matching: find.byIcon(Icons.drag_handle),
    );
    await tester.runAsync(() async {
      final drag = await tester.startGesture(tester.getCenter(handle));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(0, 11));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    });
    expect(y('Mash.'), lessThan(y('Peel.')));

    await tester.pumpWidget(screen());
    expect(y('Mash.'), lessThan(y('Peel.')));
    expect(RecipeStore(dir).byId('Kiev')!.stepOrder, isNotEmpty);
  });
}
