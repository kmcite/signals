import 'dart:async';
import 'package:signals/signal.dart';
import 'package:signals/computed.dart';
export 'package:signals/computed.dart';
export 'signal_consumer.dart';

extension SignalExtension<T> on Signal<T?> {
  R choose<R>(R ifNull, R ifNotNull) {
    final value = this();
    if (value == null) {
      return ifNull;
    } else {
      return ifNotNull;
    }
  }
}

extension Extension<T> on T? {
  R choose<R>(R ifNull, R ifNotNull) {
    if (this == null) {
      return ifNull;
    } else {
      return ifNotNull;
    }
  }
}

extension BoolExtension on bool {
  T choose<T>(T ifTrue, T ifFalse) => this ? ifTrue : ifFalse;
}

extension BoolSignalExtension on Signal<bool> {
  T choose<T>(T ifTrue, T ifFalse) => this() ? ifTrue : ifFalse;
  void toggle() => this((val) => !val);
}

extension BoolComputedExtension on Computed<bool> {
  T choose<T>(T ifTrue, T ifFalse) => this() ? ifTrue : ifFalse;
}

extension BoolNullableExtension on bool? {
  T choose<T>(T ifTrue, T ifFalse, T ifNull) {
    if (this == null) {
      return ifNull;
    } else {
      if (this!) {
        return ifTrue;
      } else {
        return ifFalse;
      }
    }
  }
}

extension BoolNullableSignalExtension on Signal<bool?> {
  T choose<T>(T ifTrue, T ifFalse, T ifNull) {
    if (this() == null) {
      return ifNull;
    } else {
      if (this()!) {
        return ifTrue;
      } else {
        return ifFalse;
      }
    }
  }

  /// tristate behavoir
  void toggle() {
    if (this() == null) {
      this((_) => false);
    } else if (this()!) {
      this((_) => !this()!);
    } else {
      this((_) => null);
    }
  }
}

const kSpacing = 8.0;

/// Global factories for ergonomic functional syntax
Signal<T> signal<T>(T value) => Signal(value);
Signal<T?> nullSignal<T>() => signal<T?>(null);
Signal<List<T>> listSignal<T>([List<T>? initial]) =>
    signal(initial ?? const []);
Signal<Map<K, V>> mapSignal<K, V>([Map<K, V>? initial]) =>
    signal(initial ?? const {});
Signal<DateTime> dateSignal([DateTime? initial]) =>
    signal(initial ?? DateTime.now());

Computed<T> computed<T>(T Function() compute) => Computed(compute);

Signal<T> streamSignal<T>(Stream<T> stream, T initialValue) {
  final streamingSignal = signal<T>(initialValue);
  stream.listen((value) => streamingSignal.value = value);
  return streamingSignal;
}
