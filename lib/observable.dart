import 'package:flutter/foundation.dart' show VoidCallback;

import 'tracking.dart';

/// ===============================================================
/// 2. Base Observable
/// ===============================================================

abstract class Observable<T> {
  Observable({this.debugLabel});
  final String? debugLabel;
  final subscribers = <Subscriber>{};

  T get value;

  void removeSubscriber(Subscriber sub) {
    subscribers.remove(sub);
    onCleanupCheck();
  }

  void onCleanupCheck() {}

  void notifySubscribers() {
    if (subscribers.isNotEmpty) {
      for (final sub in subscribers.toList(growable: false)) {
        sub.markDirty();
      }
    }
  }

  VoidCallback subscribe(
    void Function(T value) callback, {
    bool fireImmediately = false,
  }) {
    final listener = Listener(
      () => callback(value),
      debugLabel: '$debugLabel-sub',
    );

    subscribers.add(listener);
    listener.dependencies.add(this);

    value;
    if (fireImmediately) callback(value);

    return listener.unsubscribe;
  }
}
