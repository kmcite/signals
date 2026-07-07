import 'package:signals/tracking.dart';

/// ===============================================================
/// Computed
/// ===============================================================
class Computed<T> {
  Computed(this._computeCallback);
  final T Function() _computeCallback;

  final listeners = <Listener>{};
  final computeds = <Computed>{};
  final dependencies = <dynamic>{};

  late T _cachedValue;
  bool _isDirty = true;

  void invalidate() {
    if (_isDirty) return;
    _isDirty = true;

    for (final downstreamComputed in computeds.toList()) {
      downstreamComputed.invalidate();
    }
    for (final listener in listeners.toList()) {
      listener.notify();
    }

    if (listeners.isEmpty && computeds.isEmpty) {
      cleanUpUpstreamConnections();
    }
  }

  void cleanUpUpstreamConnections() {
    for (final dep in dependencies) {
      dep.computeds.remove(this);
    }
    dependencies.clear();
  }

  T get value {
    trackDependency(listeners, computeds, this);

    if (_isDirty) {
      cleanUpUpstreamConnections();

      final previousComputed = currentComputed;
      final previousListener = currentListener;

      currentComputed = this;
      currentListener =
          null; // Decouples UI straight-line leaks past computation barrier

      try {
        _cachedValue = _computeCallback();
        _isDirty = false;
      } finally {
        currentComputed = previousComputed;
        currentListener = previousListener;
      }
    }
    return _cachedValue;
  }

  T call() => value;
}
