import 'package:signals/computed.dart';
import 'package:signals/observable.dart';
import 'package:signals/tracking.dart';

/// ===============================================================
/// 4. Signal (Optimized State Holder)
/// ===============================================================

class Signal<T> extends Observable<T> {
  Signal(this._value);
  T _value;

  @override
  final listeners = <Listener>{};
  @override
  final computeds = <Computed>{};

  @override
  void removeListener(Listener listener) => listeners.remove(listener);

  @override
  void removeComputed(Computed computed) => computeds.remove(computed);

  @override
  T get value {
    trackDependency(this);
    return _value;
  }

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;

    // Fast path & memory efficiency: Fixed length lists prevent ConcurrentModificationError
    // while keeping memory allocations to the absolute minimum.
    if (computeds.isNotEmpty) {
      for (final c in computeds.toList(growable: false)) c.invalidate();
    }
    if (listeners.isNotEmpty) {
      for (final l in listeners.toList(growable: false)) l.notify();
    }
  }

  T call([T Function(T)? updater]) =>
      updater != null ? value = updater(_value) : value;

  void set(T value) => this.value = value;
}
