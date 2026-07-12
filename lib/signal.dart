import 'package:signals/observable.dart';
import 'package:signals/subscriber.dart';

import 'signal_observer.dart';

/// ===============================================================
/// Signal
/// ===============================================================

class Signal<T> extends Observable<T> {
  Signal(this._value, {super.debugLabel}) {
    observer?.call(SignalCreated(this));
  }
  T _value;

  /// Global observer hook (Set to null for production)
  static SignalObserver? observer = null;

  @override
  T get value {
    trackDependency(this);
    return _value;
  }

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;

    observer?.call(SignalUpdated(this, newValue));
    notifySubscribers();
  }

  /// Callable class syntax: `mySignal(newValue)` or `mySignal()`
  T call([T updater(T current)?]) =>
      updater != null ? value = updater(_value) : value;

  void set(T value) => this.value = value;
}
