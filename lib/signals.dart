/// Barrel export for the whole package: the reactive core ([Signal],
/// [Computed], [ListSignal], [SetSignal], [MapSignal], [effect], [batch], [Injected]),
/// the Flutter bindings (watch, Watch, [SignalConsumer]), and the parallel-API
/// modules built on top of it (bloc_signal, redux, riverpod-style DI,
/// router, timers, tree scoping) � plus a handful of global signal
/// factories and mutation extensions.
library;

import 'core/core.dart';
import 'core/signals.dart';
import 'injected/async_injected.dart';
import 'injected/injected.dart';
import 'timers/timer_signals.dart';

export 'bloc/bloc.dart';
export 'collections/collections.dart';
export 'core/core.dart';
export 'core/signals.dart';
export 'debug/debug.dart' show DebugOverlay;
export 'injected/async_injected.dart';
export 'injected/async_state.dart';
export 'injected/injected.dart';
export 'redux/redux.dart';
export 'riverpod/riverpod.dart';
export 'router/router.dart';
export 'signal_consumer/signal_consumer.dart';
export 'timers/timer_signals.dart';
export 'tree_scoping/tree_scoping.dart';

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

Signal<T?> nullSignal<T>({String? name}) => Signal<T?>(null, name: name);

/// ===============================================================
/// RM interface
/// ===============================================================

abstract class RM {
  static Injected<T> inject<T>(
    T Function() creator, {
    T? initialState,
    void Function(T value)? effect,
    StateTransformer<T>? transformer,
    String? name,
  }) {
    return Injected<T>(
      creator,
      initialState: initialState,
      reaction: effect,
      transformer: transformer,
      name: name,
    );
  }

  static InjectedAsync<T> injectFuture<T>(
    Future<T> Function() creator, {
    T? initialState,
    bool autoStart = true,
    void Function(T data)? onData,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? name,
  }) {
    return InjectedAsync<T>.future(
      creator,
      initialState: initialState,
      autoStart: autoStart,
      onData: onData,
      onError: onError,
      name: name,
    );
  }

  static InjectedAsync<T> injectStream<T>(
    Stream<T> Function() creator, {
    T? initialState,
    bool autoStart = true,
    void Function(T data)? onData,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? name,
  }) {
    return InjectedAsync<T>.stream(
      creator,
      initialState: initialState,
      autoStart: autoStart,
      onData: onData,
      onError: onError,
      name: name,
    );
  }
}

Signal<DateTime> dateSignal([DateTime? initial, String? name]) =>
    Signal(initial ?? DateTime.now(), name: name);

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
  DateTime Function()? now,
}) {
  return ClockSignal(
    period: period,
    name: name,
    autoStart: autoStart,
    now: now,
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
