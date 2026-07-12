import 'package:flutter/foundation.dart' show VoidCallback;

import 'effect.dart';
import 'subscriber.dart';

/// ===============================================================
/// 3. BASE OBSERVABLE (The Source)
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

  /// Hook for subclasses (like Computed) to handle teardown
  void onCleanupCheck() {}

  void notifySubscribers() {
    if (subscribers.isNotEmpty) {
      for (final sub in subscribers.toList(growable: false)) {
        sub.markDirty();
      }
    }
  }

  /// Subscribes to changes manually.
  /// Returns a [VoidCallback] that acts as the `unsubscribe` function.
  VoidCallback subscribe(
    void Function(T value) callback, {
    bool fireImmediately = false,
  }) {
    final effect = Effect(() => callback(value), debugLabel: '$debugLabel-sub');

    subscribers.add(effect);
    effect.dependencies.add(this);
    value; // Prime the computed chain/graph
    if (fireImmediately) callback(value);

    return effect.unsubscribe; // Calling this terminates the subscription
  }
}
