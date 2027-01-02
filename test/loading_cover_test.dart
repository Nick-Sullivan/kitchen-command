import 'dart:async';

import 'package:cooking_app/loading_cover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('covers the app until it has loaded, then goes', (tester) async {
    final app = Completer<Widget>();
    await tester.pumpWidget(LoadingCover(app: app.future));
    expect(find.byType(LoadingPancakes), findsOneWidget);

    app.complete(const Text('Recipes'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Recipes'), findsOneWidget);
    expect(find.byType(LoadingPancakes), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.byType(LoadingPancakes), findsNothing);
    expect(find.text('Recipes'), findsOneWidget);
  });
}
