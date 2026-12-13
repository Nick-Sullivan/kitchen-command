import 'dart:async';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Text shared to the app from other apps' Share menus, whether it launched
/// the app or arrived while it was open.
class ShareReceiver {
  StreamSubscription<List<SharedMediaFile>>? _sub;

  void listen(void Function(String text) onShared) {
    void handle(List<SharedMediaFile> files) {
      for (final f in files) {
        if (f.type == SharedMediaType.text || f.type == SharedMediaType.url) {
          onShared(f.path);
        }
      }
    }

    final intent = ReceiveSharingIntent.instance;
    _sub = intent.getMediaStream().listen(handle);
    intent.getInitialMedia().then((files) {
      handle(files);
      intent.reset();
    });
  }

  void dispose() => _sub?.cancel();
}
