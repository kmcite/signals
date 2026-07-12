import 'package:signals/observable.dart';
import 'package:signals/tracking.dart';

import 'signal_observer.dart';
/// ===============================================================
/// 5. Signal
/// ===============================================================

class Signal<T> extends Observable<T> {
  Signal(this._value, {super.debugLabel});
  T _value;

  /// Global observer hook (Set to null for production)
  static SignalObserver? observer;

  @override
  T get value {
    trackDependency(this);
    return _value;
  }

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;

    observer?.onSignalUpdated(this, _value);
    notifySubscribers();
  }

  /// Callable class syntax: `mySignal(newValue)` or `mySignal()`
  T call([T Function(T)? updater]) =>
      updater != null ? value = updater(_value) : value;

  void set(T value) => this.value = value;
}
