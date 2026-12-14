import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signals/signals.dart';

void main() {
  group('TimerSignals', () {
    test('PeriodicSignal ticks, stops, resets, and notifies effect', () {
      fakeAsync((async) {
        final signal = periodicSignal<int>(
          period: const Duration(seconds: 1),
          builder: (tick) => tick * 10,
          autoStart: true,
        );

        final seen = <int>[];
        final stop = effect(() {
          seen.add(signal.value);
        });

        expect(signal.value, 0);
        expect(signal.isRunning, isTrue);

        async.elapse(const Duration(seconds: 1));
        expect(signal.value, 10);

        async.elapse(const Duration(seconds: 2));
        expect(signal.value, 30);

        signal.stop();
        expect(signal.isRunning, isFalse);
        async.elapse(const Duration(seconds: 2));
        expect(signal.value, 30);

        signal.reset();
        expect(signal.value, 0);

        signal.start();
        expect(signal.isRunning, isTrue);
        async.elapse(const Duration(seconds: 1));
        expect(signal.value, 10);

        stop();
        signal.dispose();
        expect(signal.isRunning, isFalse);
        expect(signal.disposed, isTrue);
      });
    });

    test('CountdownSignal counts down to zero and finishes', () {
      fakeAsync((async) {
        final countdown = countdownSignal(
          const Duration(seconds: 3),
          period: const Duration(seconds: 1),
          autoStart: true,
        );

        expect(countdown.isFinished, isFalse);
        expect(countdown.value, const Duration(seconds: 3));

        async.elapse(const Duration(seconds: 1));
        expect(countdown.value, const Duration(seconds: 2));

        async.elapse(const Duration(seconds: 2));
        expect(countdown.value, Duration.zero);
        expect(countdown.isFinished, isTrue);
        expect(countdown.isRunning, isFalse);

        // Resets back to initial
        countdown.reset();
        expect(countdown.value, const Duration(seconds: 3));
        expect(countdown.isFinished, isFalse);

        countdown.dispose();
      });
    });

    test('HeartbeatSignal alternates bool', () {
      fakeAsync((async) {
        final heartbeat = heartbeatSignal(
          period: const Duration(milliseconds: 500),
          autoStart: true,
        );

        expect(heartbeat.value, isFalse);

        async.elapse(const Duration(milliseconds: 500));
        expect(heartbeat.value, isTrue);

        async.elapse(const Duration(milliseconds: 500));
        expect(heartbeat.value, isFalse);

        heartbeat.reset();
        expect(heartbeat.value, isFalse);

        heartbeat.dispose();
      });
    });

    test('StopwatchSignal starts on demand and tracks elapsed time', () async {
      final stopwatch = stopwatchSignal(
        period: const Duration(milliseconds: 50),
        autoStart: false,
      );

      expect(stopwatch.isRunning, isFalse);
      expect(stopwatch.value, Duration.zero);

      stopwatch.start();
      expect(stopwatch.isRunning, isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(stopwatch.value, greaterThan(Duration.zero));

      stopwatch.stop();
      expect(stopwatch.isRunning, isFalse);
      final snapshot = stopwatch.value;

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(stopwatch.value, snapshot);

      stopwatch.reset();
      expect(stopwatch.value, Duration.zero);

      stopwatch.dispose();
    });

    test('ClockSignal updates DateTime and stops', () {
      fakeAsync((async) {
        // fakeAsync simulates timers but not the wall clock, so inject a
        // deterministic time source that advances one second per read.
        var fakeTime = DateTime(2024, 1, 1, 12);
        final clock = clockSignal(
          period: const Duration(seconds: 1),
          autoStart: true,
          now: () {
            fakeTime = fakeTime.add(const Duration(seconds: 1));
            return fakeTime;
          },
        );

        final initialTime = clock.value;
        async.elapse(const Duration(seconds: 2));
        expect(clock.value.isAfter(initialTime), isTrue);

        clock.stop();
        expect(clock.isRunning, isFalse);
        clock.dispose();
      });
    });
  });
}