import 'package:flutter/foundation.dart';

import 'signal.dart';
import 'subscriber.dart';

class Computed<T> {
  final T Function() _computeFn;
  final String name;
  late final Signal<T> _signal;
  final List<ValueNotifier<dynamic>> _dependencies = [];
  late VoidCallback _onDependencyChanged = () {};

  /// Optional per-computed observers (called when computed value updates)
  final List<void Function(Computed<T> computed, T newValue)> debugObservers = [];

  Computed(this._computeFn, {String? name})
    : name = name ?? 'Computed#${_computeFn.runtimeType.hashCode}' {
    // notify observer that a computed was created
    try {
      Signal.observer?.onComputedCreated(this.name);
    } catch (_) {}

    // create backing signal with initial computed value
    _signal = Signal<T>(_evaluate(), name: '$_nameSuffix.signal');

    // callback to update the computed signal when any dependency notifies
    _onDependencyChanged = () {
      final newVal = _evaluate();
      _signal.value = newVal;
      // notify static observer about computed update
      try {
        Signal.observer?.onComputedUpdated(this.name, newVal);
      } catch (_) {}
      for (final obs in List.of(debugObservers)) {
        try {
          obs(this, newVal);
        } catch (_) {}
      }
    };

    // subscribe to current dependencies
    for (final d in _dependencies) {
      d.addListener(_onDependencyChanged);
    }
  }

  String get _nameSuffix => name;

  T get value => _signal.value;
  T call() => value;

  T _evaluate() {
    // remove previous listeners
    for (final d in _dependencies) {
      d.removeListener(_onDependencyChanged);
    }
    _dependencies.clear();

    // set global observer so accessed signals register themselves into trackedNotifiers
    final prevObserver = globalObserver;
    // temporary observer that does nothing but allow signals to register into trackedNotifiers
    globalObserver = () {};

    // run the compute function while collecting dependencies into the global list
    trackedNotifiers.clear();
    final result = _computeFn();

    // capture dependencies observed during compute
    _dependencies.addAll(trackedNotifiers);

    // restore previous global observer
    globalObserver = prevObserver;

    // attach listeners to new dependencies
    for (final d in _dependencies) {
      d.addListener(_onDependencyChanged);
    }

    return result;
  }

  void dispose() {
    for (final d in _dependencies) {
      d.removeListener(_onDependencyChanged);
    }
    _signal.dispose();
  }
}
