
import 'observable.dart';
import 'signal.dart';
import 'tracking.dart';

/// ===============================================================
/// 4. Computed (Observable AND Subscriber)
/// ===============================================================

class Computed<T> extends Observable<T> implements Subscriber {
  Computed(this._computeCallback, {super.debugLabel});
  final T Function() _computeCallback;

  @override
  final dependencies = <Observable>{};

  late T _cachedValue;
  bool _isDirty = true;

  @override
  void markDirty() {
    if (_isDirty) return;
    _isDirty = true;
    Signal.observer?.onComputedDirty(this);
    notifySubscribers(); // Cascade dirtiness down the graph
  }

  @override
  void onCleanupCheck() {
    if (subscribers.isEmpty) clearDependencies();
  }

  void clearDependencies() {
    for (final dep in dependencies) {
      dep.removeSubscriber(this);
    }
    dependencies.clear();
  }

  @override
  T get value {
    trackDependency(this);

    if (_isDirty) {
      clearDependencies();

      final previousSubscriber = currentSubscriber;
      currentSubscriber = this;

      try {
        _cachedValue = _computeCallback();
        Signal.observer?.onComputedEvaluated(this, _cachedValue);
        _isDirty = false;
      } finally {
        currentSubscriber = previousSubscriber;
      }
    }
    return _cachedValue;
  }

  T call() => value;
}
