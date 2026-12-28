import 'package:flutter/material.dart';

import '../recipes/recipe.dart';

/// Says that a timer was [started], or that no app can set one.
void showTimerMessage(BuildContext context, Duration length, bool started) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            started
                ? '${formatDuration(length)} timer started'
                : 'No clock app found',
          ),
        ),
      );
