import 'package:flutter/material.dart' show VoidCallback;
import 'package:signals/tracking.dart';

/// ===============================================================
/// 2. Base Observable (Provides the Subscribe/Unsubscribe logic)
/// ===============================================================

abstract class Observable<T> implements Trackable {
  T get value;

  /// Subscribes to changes outside of the UI lifecycle.
  /// Returns a [VoidCallback] to easily unsubscribe.
  VoidCallback subscribe(
    void Function(T value) callback, {
    bool fireImmediately = false,
  }) {
    final listener = Listener(() => callback(value));

    // Manually register the dependency without leaking into the reactive graph
    listeners.add(listener);
    listener.dependencies.add(this);

    // If it's a Computed, reading `value` primes the upstream connections
    final _ = value;

    if (fireImmediately) {
      callback(value);
    }

    return listener.unsubscribe;
  }
}
