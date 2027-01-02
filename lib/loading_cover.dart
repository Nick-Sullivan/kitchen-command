import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// The icon with its syrup dripping (drawn by tool/app_icon/icon.py).
class LoadingPancakes extends StatelessWidget {
  const LoadingPancakes({super.key, required this.size});

  static const _moving = AssetImage('assets/loading.gif');

  /// The animation's first frame, shown until the animation has loaded.
  static const _still = AssetImage('assets/loading.png');

  final double size;

  /// Loads the still picture, so it's there in the app's first frame. Not the
  /// animation: Flutter only delivers one of those once the app is drawing, so
  /// waiting for it before `runApp` waits for ever.
  static Future<void> precache() {
    final done = Completer<void>();
    final stream = _still.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    void finish() {
      if (done.isCompleted) return;
      done.complete();
      stream.removeListener(listener);
    }

    listener = ImageStreamListener(
      (info, _) {
        info.dispose();
        finish();
      },
      onError: (_, _) => finish(), // start without it
    );
    stream.addListener(listener);
    return done.future.timeout(const Duration(seconds: 1), onTimeout: () {});
  }

  @override
  Widget build(BuildContext context) => Image(
    image: _moving,
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    semanticLabel: 'Loading',
    frameBuilder: (context, pancakes, frame, _) => frame != null
        ? pancakes
        : Image(
            image: _still,
            width: size,
            height: size,
            filterQuality: FilterQuality.medium,
          ),
  );
}

/// Covers the app from launch until [app] is ready, then fades away.
///
/// It looks exactly like Android's launch screen (`splash_icon.xml` and
/// `launch_background.xml`: the animation's first frame, the same size, on the
/// same colour), so the picture just starts moving.
class LoadingCover extends StatefulWidget {
  const LoadingCover({super.key, required this.app});

  static const fade = Duration(milliseconds: 300);

  final Future<Widget> app;

  @override
  State<LoadingCover> createState() => _LoadingCoverState();
}

class _LoadingCoverState extends State<LoadingCover>
    with SingleTickerProviderStateMixin {
  late final _shown = AnimationController(
    vsync: this,
    duration: LoadingCover.fade,
    value: 1,
  );
  Widget? _app;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = await widget.app;
    if (!mounted) return;
    setState(() => _app = app);
    // Once the app has been drawn underneath.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _shown.reverse();
    });
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_app case final app?) app,
          AnimatedBuilder(
            animation: _shown,
            builder: (context, cover) => _shown.isDismissed
                ? const SizedBox.shrink()
                : IgnorePointer(
                    ignoring: _app != null,
                    child: FadeTransition(opacity: _shown, child: cover),
                  ),
            child: AnnotatedRegion(
              value: _systemBars(brightness),
              child: ColoredBox(
                color: pageColor(brightness),
                child: const Center(child: LoadingPancakes(size: 192)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// See-through, as they are over the launch screen.
  static SystemUiOverlayStyle _systemBars(Brightness page) {
    final icons = page == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: page,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
    );
  }
}
