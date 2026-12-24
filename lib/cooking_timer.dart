import 'package:flutter/services.dart';

const _channel = MethodChannel('kitchen_command/timer');

/// Starts a timer called [label] in the phone's clock app, without leaving
/// this one. False if no app can set timers.
Future<bool> startTimer(Duration length, String label) async =>
    await _channel.invokeMethod<bool>('start', {
      'seconds': length.inSeconds,
      'label': label,
    }) ??
    false;
