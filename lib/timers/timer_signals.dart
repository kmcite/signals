/// [Signal]s that update themselves on a [Timer.periodic]: [PeriodicSignal]
/// for a custom per-tick builder, [ClockSignal] for wall-clock time,
/// [CountdownSignal]/[StopwatchSignal] for elapsed/remaining [Duration], and
/// [HeartbeatSignal] for a toggling bool. All share [start]/[stop]/[reset]
/// via [TimerSignal] and auto-start by default.
library;

import 'dart:async';

import 'package:meta/meta.dart';

import '../core/signals.dart';
import '../core/debug_events.dart';

/// ============================================================================
/// Base Interface
/// ============================================================================

abstract interface class TimerSignal {
  bool get isRunning;

  void start();

  void stop();

  void reset();
}

/// ============================================================================
/// Base Periodic Timer Signal
/// ============================================================================

abstract class PeriodicTimerSignal<T> extends Signal<T> implements TimerSignal {
  PeriodicTimerSignal(
    T initialValue, {
    required this.period,
    String? name,
    bool autoStart = true,
  }) : super(initialValue, name: name) {
    if (autoStart) start();
  }

  final Duration period;

  Timer? _timer;

  @override
  bool get isRunning => _timer != null;

  @protected
  void onTick();

  @override
  void start() {
    if (_timer != null) return;

    _timer = Timer.periodic(period, (_) => onTick());
    emitDebugEvent(kDebugCategoryTimer, '$name start');
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
    emitDebugEvent(kDebugCategoryTimer, '$name stop');
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

/// ============================================================================
/// Periodic Signal
/// ============================================================================

final class PeriodicSignal<T> extends PeriodicTimerSignal<T> {
  PeriodicSignal({
    required this.builder,
    required super.period,
    super.name,
    super.autoStart,
  }) : super(builder(0));

  final T Function(int tick) builder;

  int tick = 0;

  @override
  void onTick() {
    value = builder(++tick);
  }

  @override
  void reset() {
    tick = 0;
    value = builder(0);
    emitDebugEvent(kDebugCategoryTimer, '$name reset');
  }
}

/// ============================================================================
/// Clock Signal
/// ============================================================================

final class ClockSignal extends PeriodicTimerSignal<DateTime> {
  ClockSignal({
    super.period = const Duration(seconds: 1),
    super.name,
    super.autoStart,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super((now ?? DateTime.now)());

  final DateTime Function() _now;

  @override
  void onTick() {
    value = _now();
  }

  @override
  void reset() {
    value = _now();
    emitDebugEvent(kDebugCategoryTimer, '$name reset');
  }
}

/// ============================================================================
/// Countdown Signal
/// ============================================================================

final class CountdownSignal extends PeriodicTimerSignal<Duration> {
  CountdownSignal(
    Duration duration, {
    super.period = const Duration(seconds: 1),
    super.name,
    super.autoStart,
  }) : initial = duration,
       super(duration);

  final Duration initial;

  bool get isFinished => value <= Duration.zero;

  @override
  void onTick() {
    final remaining = value - period;

    if (remaining <= Duration.zero) {
      value = Duration.zero;
      stop();
      emitDebugEvent(kDebugCategoryTimer, '$name finished');
      return;
    }

    value = remaining;
  }

  @override
  void reset() {
    value = initial;
    emitDebugEvent(kDebugCategoryTimer, '$name reset');
  }
}

/// ============================================================================
/// Stopwatch Signal
/// ============================================================================

final class StopwatchSignal extends PeriodicTimerSignal<Duration> {
  StopwatchSignal({
    super.period = const Duration(milliseconds: 100),
    super.name,
    bool autoStart = false,
  }) : super(
         Duration.zero,
         autoStart: false,
       ) {
    if (autoStart) start();
  }

  final Stopwatch _stopwatch = Stopwatch();

  @override
  void start() {
    if (isRunning) return;

    _stopwatch.start();
    super.start();
  }

  @override
  void stop() {
    _stopwatch.stop();
    super.stop();
  }

  @override
  void onTick() {
    value = _stopwatch.elapsed;
  }

  @override
  void reset() {
    _stopwatch
      ..stop()
      ..reset();

    value = Duration.zero;
    emitDebugEvent(kDebugCategoryTimer, '$name reset');
  }
}

/// ============================================================================
/// Heartbeat Signal
/// ============================================================================

final class HeartbeatSignal extends PeriodicTimerSignal<bool> {
  HeartbeatSignal({
    super.period = const Duration(seconds: 1),
    super.name,
    super.autoStart,
  }) : super(false);

  @override
  void onTick() {
    value = !value;
  }

  @override
  void reset() {
    value = false;
    emitDebugEvent(kDebugCategoryTimer, '$name reset');
  }
}
