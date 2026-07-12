import 'package:flutter/foundation.dart' show debugPrint;
import 'package:signals/computed.dart';
import 'package:signals/observable.dart';
import 'package:signals/tracking.dart';

/// ===============================================================
/// 4. Signal
/// ===============================================================

class Signal<T> extends Observable<T> {
  Signal(this._value, {super.debugLabel});
  T _value;

  @override
  T get value {
    trackDependency(this);
    return _value;
  }

  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;

    if (enableReactivityLogging) {
      debugPrint('⚡ Signal(${debugLabel ?? 'unnamed'}) updated -> $_value');
    }
    notifySubscribers();
  }

  T call([T Function(T)? updater]) =>
      updater != null ? value = updater(_value) : value;

  void set(T value) => this.value = value;
}
