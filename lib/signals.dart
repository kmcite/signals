import 'dart:async';
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:signals/signals.dart';

export 'computed.dart';
export 'effect.dart';
export 'logging_observer.dart';
export 'observable.dart';
export 'signal_consumer.dart';
export 'signal_observer.dart';
export 'signal.dart';
export 'subscriber.dart';

/// ===============================================================
/// Observable Extensions (Works for BOTH Signal and Computed)
/// ===============================================================

// 🛠️ FIX: Renamed to `whenNull` to avoid collision with `Observable<bool?>`
extension NullableObservableExtension<T> on Observable<T?> {
  R whenNull<R>(R ifNull, R ifNotNull(R value)) =>
      value == null ? ifNull : ifNotNull(value! as R);
}

extension BoolObservableExtension on Observable<bool> {
  T choose<T>(T ifTrue, T ifFalse) => value ? ifTrue : ifFalse;
}

extension BoolNullableObservableExtension on Observable<bool?> {
  T choose<T>(T ifTrue, T ifFalse, T ifNull) {
    final val = value;
    if (val == null) return ifNull;
    return val ? ifTrue : ifFalse;
  }
}

/// ===============================================================
/// Signal Mutation Extensions (State modifications)
/// ===============================================================

extension BoolSignalExtension on Signal<bool> {
  void toggle() => value = !value;
}

extension BoolNullableSignalExtension on Signal<bool?> {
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
/// Global Factories & Constants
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
