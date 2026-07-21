import 'dart:async';

import 'package:signals/signals.dart';
import 'package:signals/stream_signal.dart';

import 'list_signal.dart';
import 'map_signal.dart';
import 'set_signal.dart';
import 'timer_signals.dart';

export 'computed.dart';
export 'controller.dart';
export 'effect.dart';
export 'logging_observer.dart';
export 'provider.dart';
export 'signal.dart';
export 'signal_consumer.dart';
export 'signal_observer.dart';
export 'subscriber.dart';

Provider<Signal<T>> signalProvider<T>(T Function(Ref ref) factory, {String? name}) =>
    Provider<Signal<T>>((ref) => signal(factory(ref), name: name), name: name);
Provider<Computed<T>> computedProvider<T>(
  T Function(Ref ref) factory, {
  String? name,
}) => Provider<Computed<T>>(
  (ref) => computed(() => factory(ref), name: name),
  name: name,
);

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
Signal<T> signal<T>(T value, {String? name}) => Signal(value, name: name);
Signal<T?> nullSignal<T>({String? name}) => Signal<T?>(null, name: name);

/// ===============================================================
/// Factory functions
/// ===============================================================

MapSignal<K, V> mapSignal<K, V>([
  Map<K, V>? initial,
  String? name,
]) => MapSignal(
  initial,
  name,
);

ListSignal<E> listSignal<E>([
  Iterable<E> initial = const [],
  String? name,
]) => ListSignal(
  initial,
  name,
);

SetSignal<E> setSignal<E>([
  Iterable<E> initial = const {},
  String? name,
]) {
  return SetSignal(initial, name);
}

Signal<DateTime> dateSignal([DateTime? initial, String? name]) =>
    Signal(initial ?? DateTime.now(), name: name);
Computed<T> computed<T>(T Function() compute, {String? name}) => Computed(compute, name: name);

/// ============================================================================
/// Stream Signal Factory
/// ============================================================================

/// Converts a Stream into a Signal safely.
/// Use [StreamSignal.dispose()] when done to prevent memory leaks!
StreamSignal<T> streamSignal<T>(
  Stream<T> stream,
  T initialValue, {
  String? name,
}) {
  return StreamSignal<T>(
    stream,
    initialValue: initialValue,
    name: name,
  );
}

/// ============================================================================
/// Timer Signals Factory
/// ============================================================================
PeriodicSignal<T> periodicSignal<T>({
  required Duration period,
  required T Function(int tick) builder,
  String? name,
  bool autoStart = true,
}) {
  return PeriodicSignal(
    period: period,
    builder: builder,
    name: name,
    autoStart: autoStart,
  );
}

ClockSignal clockSignal({
  Duration period = const Duration(seconds: 1),
  String? name,
  bool autoStart = true,
}) {
  return ClockSignal(
    period: period,
    name: name,
    autoStart: autoStart,
  );
}

CountdownSignal countdownSignal(
  Duration duration, {
  Duration period = const Duration(seconds: 1),
  String? name,
  bool autoStart = true,
}) {
  return CountdownSignal(
    duration,
    period: period,
    name: name,
    autoStart: autoStart,
  );
}

StopwatchSignal stopwatchSignal({
  Duration period = const Duration(milliseconds: 100),
  String? name,
  bool autoStart = false,
}) {
  return StopwatchSignal(
    period: period,
    name: name,
    autoStart: autoStart,
  );
}

HeartbeatSignal heartbeatSignal({
  Duration period = const Duration(seconds: 1),
  String? name,
  bool autoStart = true,
}) {
  return HeartbeatSignal(
    period: period,
    name: name,
    autoStart: autoStart,
  );
}
