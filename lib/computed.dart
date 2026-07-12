import 'package:flutter/foundation.dart' show debugPrint;

import 'observable.dart';
import 'tracking.dart';

/// Global flag to toggle minimal logging
bool enableReactivityLogging = false;

/// ===============================================================
/// 3. Computed (Observable AND Subscriber)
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
    if (enableReactivityLogging)
      debugPrint('🔄 Computed(${debugLabel ?? 'unnamed'}) marked dirty');
    notifySubscribers();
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
        if (enableReactivityLogging)
          debugPrint(
            '⚙️ Computed(${debugLabel ?? 'unnamed'}) re-evaluated: $_cachedValue',
          );
        _isDirty = false;
      } finally {
        currentSubscriber = previousSubscriber;
      }
    }
    return _cachedValue;
  }

  T call() => value;
}
