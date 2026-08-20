/// [Signal]s that update themselves on a [Timer.periodic]: [PeriodicSignal]
/// for a custom per-tick builder, [ClockSignal] for wall-clock time,
/// [CountdownSignal]/[StopwatchSignal] for elapsed/remaining [Duration], and
/// [HeartbeatSignal] for a toggling bool. All share [start]/[stop]/[reset]
/// via [TimerSignal] and auto-start by default.
library;

import 'dart:async';

import 'package:meta/meta.dart';

import '../injected/reactive_core.dart';
import '../observer/system_observer.dart';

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
    super.initialValue, {
    required this.period,
    super.name,
    bool autoStart = true,
  }) {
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
    SystemObserver.instance?.onTimerStart(this, period);
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
    SystemObserver.instance?.onTimerStop(this);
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
    SystemObserver.instance?.onTimerTick(this, value);
  }

  @override
  void reset() {
    tick = 0;
    value = builder(0);
    SystemObserver.instance?.onTimerReset(this);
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
  }) : super(DateTime.now());

  @override
  void onTick() {
    value = DateTime.now();
  }

  @override
  void reset() {
    value = DateTime.now();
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
      return;
    }

    value = remaining;
  }

  @override
  void reset() {
    value = initial;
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
  }
}
