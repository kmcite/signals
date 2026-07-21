import 'package:flutter/foundation.dart';
import 'package:signals/signals.dart';

class Signal<T> extends ValueNotifier<T> {
  final String name;

  /// Optional per-signal observers (called on change)
  final List<void Function(Signal<T> signal, T newValue)> debugObservers = [];

  /// Static observer accessor (client sets this via `signalObserver = ...`)
  static SignalObserver? observer = LoggingSignalObserver();

  Signal(super._value, {String? name}) : name = name ?? 'unnamed' {
    // notify observer that a signal was created
    try {
      Signal.observer?.onSignalCreated(this.name);
    } catch (_) {}
  }

  T get value {
    // If an observer is active, subscribe it to this notifier once.
    final observerCb = globalObserver;
    if (observerCb != null && !trackedNotifiers.contains(this)) {
      addListener(observerCb);
      trackedNotifiers.add(this);
    }
    return super.value;
  }

  set value(T v) {
    super.value = v;
    // notify static observer
    try {
      Signal.observer?.onSignalUpdated(name, v);
    } catch (_) {}
    // notify per-signal debug observers
    for (final obs in List.of(debugObservers)) {
      try {
        obs(this, v);
      } catch (_) {}
    }
  }

  T call([T Function(T)? updater]) {
    if (updater != null) {
      return value = updater(super.value);
    }
    return super.value;
  }

  void addListener(VoidCallback listener) => super.addListener(listener);

  void removeListener(VoidCallback listener) => super.removeListener(listener);

  void dispose() => super.dispose();
}
