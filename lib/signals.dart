import 'dart:async';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:signals/signal.dart';
import 'package:signals/computed.dart';

import 'observable.dart';
export 'package:signals/computed.dart';
export 'signal_consumer.dart';

/// ===============================================================
/// 1. Nullable & Boolean Extensions (Standard Dart Types)
/// ===============================================================

extension NullableExtension<T> on T? {
  R choose<R>(R ifNull, R ifNotNull) => this == null ? ifNull : ifNotNull;
}

extension BoolExtension on bool {
  T choose<T>(T ifTrue, T ifFalse) => this ? ifTrue : ifFalse;
}

extension BoolNullableExtension on bool? {
  T choose<T>(T ifTrue, T ifFalse, T ifNull) {
    if (this == null) return ifNull;
    return this! ? ifTrue : ifFalse;
  }
}

/// ===============================================================
/// 2. Observable Extensions (Works for BOTH Signal and Computed)
/// ===============================================================

extension NullableObservableExtension<T> on Observable<T?> {
  R choose<R>(R ifNull, R ifNotNull) => value == null ? ifNull : ifNotNull;
}

extension BoolObservableExtension on Observable<bool> {
  T choose<T>(T ifTrue, T ifFalse) => value ? ifTrue : ifFalse;
}

extension BoolNullableObservableExtension on Observable<bool?> {
  T choose<T>(T ifTrue, T ifFalse, T ifNull) {
    final val = value; // Read once to minimize graph tracking overhead
    if (val == null) return ifNull;
    return val ? ifTrue : ifFalse;
  }
}

/// ===============================================================
/// 3. Signal Mutation Extensions (State modifications)
/// ===============================================================

extension BoolSignalExtension on Signal<bool> {
  void toggle() => value = !value;
}

extension BoolNullableSignalExtension on Signal<bool?> {
  /// Standard tristate behavior loop: null -> true -> false -> null
  void toggle() {
    final val = value;
    if (val == null) {
      value = true;
    } else if (val) {
      value = false;
    } else {
      value = null;
    }
  }
}

/// ===============================================================
/// 4. Global Factories & Constants
/// ===============================================================

const kSpacing = 8.0;

/// Global factories for ergonomic functional syntax (Now with telemetry support!)
Signal<T> signal<T>(T value, {String? debugLabel}) =>
    Signal(value, debugLabel: debugLabel);

Signal<T?> nullSignal<T>({String? debugLabel}) =>
    Signal<T?>(null, debugLabel: debugLabel);

Signal<List<T>> listSignal<T>([List<T>? initial, String? debugLabel]) =>
    Signal(initial ?? const [], debugLabel: debugLabel);

Signal<Map<K, V>> mapSignal<K, V>([Map<K, V>? initial, String? debugLabel]) =>
    Signal(initial ?? const {}, debugLabel: debugLabel);

Signal<DateTime> dateSignal([DateTime? initial, String? debugLabel]) =>
    Signal(initial ?? DateTime.now(), debugLabel: debugLabel);

Computed<T> computed<T>(T Function() compute, {String? debugLabel}) =>
    Computed(compute, debugLabel: debugLabel);

/// Converts a Stream into a Signal safely.
/// Use [StreamSignal.dispose()] when done to prevent memory leaks!
StreamSignal<T> streamSignal<T>(
  Stream<T> stream,
  T initialValue, {
  String? debugLabel,
}) {
  return StreamSignal<T>(
    stream,
    initialValue: initialValue,
    debugLabel: debugLabel,
  );
}

/// ===============================================================
/// 5. STREAM INTEROPERABILITY
/// ===============================================================

/// Converts any Dart Stream into a synchronous, reactive Signal.
class StreamSignal<T> extends Signal<T> {
  StreamSignal(Stream<T> stream, {required T initialValue, super.debugLabel})
    : super(initialValue) {
    _subscription = stream.listen((data) {
      value = data;
    });
  }

  late final StreamSubscription<T> _subscription;

  /// Frees up memory and stops listening to the stream.
  void dispose() {
    _subscription.cancel();
  }
}

/// Extension to convert any Observable (Signal or Computed) into a Dart Stream.
extension ObservableStreamExtension<T> on Observable<T> {
  Stream<T> asStream() {
    late VoidCallback unsubscribe;
    late StreamController<T> controller;

    controller = StreamController<T>(
      onListen: () {
        unsubscribe = subscribe(
          (val) => controller.add(val),
          fireImmediately: true,
        );
      },
      onCancel: () => unsubscribe(),
    );

    return controller.stream;
  }
}
