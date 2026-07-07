import 'package:signals/computed.dart';
import 'package:signals/tracking.dart';

/// ===============================================================
/// Signal
/// ===============================================================
class Signal<T> {
  Signal(this._value);
  T _value;

  final listeners = <Listener>{};
  final computeds = <Computed>{};

  T get value {
    trackDependency(listeners, computeds, this);
    return _value;
  }

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;

    // Snapshot to avoid concurrent modification leaks during cascading updates
    for (final computed in computeds.toList()) {
      computed.invalidate();
    }
    for (final listener in listeners.toList()) {
      listener.notify();
    }
  }

  T call([T Function(T)? updater]) =>
      updater != null ? value = updater(_value) : value;
  void set(T value) => this.value = value;
}
