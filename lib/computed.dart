import 'package:signals/observable.dart';
import 'package:signals/tracking.dart';



/// ===============================================================
/// 3. Computed (Optimized Caching & Cleanup)
/// ===============================================================

class Computed<T> extends Observable<T> {
  Computed(this._computeCallback);
  final T Function() _computeCallback;

  @override
  final listeners = <Listener>{};
  @override
  final computeds = <Computed>{};
  final dependencies = <Trackable>{};

  late T _cachedValue;
  bool _isDirty = true;

  @override
  void removeListener(Listener listener) {
    listeners.remove(listener);
    _checkCleanup();
  }

  @override
  void removeComputed(Computed computed) {
    computeds.remove(computed);
    _checkCleanup();
  }

  void _checkCleanup() {
    if (listeners.isEmpty && computeds.isEmpty) {
      cleanUpUpstreamConnections();
    }
  }

  void invalidate() {
    if (_isDirty) return;
    _isDirty = true;

    // Fast path: avoid allocating lists if empty. Use fixed-length arrays if not.
    if (computeds.isNotEmpty) {
      for (final c in computeds.toList(growable: false)) c.invalidate();
    }
    if (listeners.isNotEmpty) {
      for (final l in listeners.toList(growable: false)) l.notify();
    }

    _checkCleanup();
  }

  void cleanUpUpstreamConnections() {
    for (final dep in dependencies) {
      dep.removeComputed(this);
    }
    dependencies.clear();
  }

  @override
  T get value {
    trackDependency(this);

    if (_isDirty) {
      cleanUpUpstreamConnections();

      final previousComputed = currentComputed;
      final previousListener = currentListener;

      currentComputed = this;
      currentListener = null; // Decouples UI straight-line leaks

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

