import 'package:flutter_test/flutter_test.dart';
import 'package:signals/signals.dart';

void main() {
  group('Signal', () {
    test('get/set and change-only notification', () {
      final s = signal(0);
      var runs = 0;
      final stop = effect(() {
        s.value;
        runs++;
      });
      expect(runs, 1);
      s.value = 1;
      expect(runs, 2);
      s.value = 1; // unchanged — no re-run
      expect(runs, 2);
      stop();
    });

    test('set with custom equals', () {
      final s = signal(10);
      expect(s.set(10), isFalse);
      expect(s.set(12, equals: (a, b) => (a - b).abs() < 5), isFalse);
      expect(s.value, 10);
      expect(s.set(20, equals: (a, b) => (a - b).abs() < 5), isTrue);
    });

    test('call with applier writes derived value', () {
      final s = signal(2);
      expect(s((v) => v * 3), 6);
      expect(s.peek(), 6);
      expect(s(), 6); // no applier — tracked read
    });

    test('peek does not track', () {
      final s = signal(0);
      var runs = 0;
      final stop = effect(() {
        s.peek();
        runs++;
      });
      s.value = 1;
      expect(runs, 1);
      stop();
    });

    test('transient disposes after last unsubscribe', () {
      final s = Signal(0, transient: true);
      expect(s.disposed, isFalse); // never subscribed yet
      final stop = effect(() => s.value);
      stop();
      expect(s.disposed, isTrue);
    });
  });

  group('effect', () {
    test('dispose stops re-runs', () {
      final s = signal(0);
      var runs = 0;
      final stop = effect(() {
        s.value;
        runs++;
      });
      stop();
      s.value = 1;
      expect(runs, 1);
    });

    test('dynamic dependency re-tracking', () {
      final toggle = signal(true);
      final a = signal(0);
      final b = signal(0);
      final seen = <int>[];
      final stop = effect(() {
        seen.add(toggle.value ? a.value : b.value);
      });
      a.value = 1; // tracked
      toggle.value = false; // switches dep from a to b
      a.value = 2; // no longer tracked — no re-run
      b.value = 5; // tracked now
      expect(seen, [0, 1, 0, 5]);
      stop();
    });
  });

  group('batch', () {
    test('coalesces multiple writes into one re-run', () {
      final a = signal(0);
      final b = signal(0);
      var runs = 0;
      final stop = effect(() {
        a.value;
        b.value;
        runs++;
      });
      batch(() {
        a.value = 1;
        b.value = 2;
        a.value = 3;
      });
      expect(runs, 2); // initial + one batched re-run
      stop();
    });
  });

  group('untracked / isTracking', () {
    test('reads inside untracked do not subscribe', () {
      final s = signal(0);
      var runs = 0;
      final stop = effect(() {
        untracked(() => s.value);
        runs++;
      });
      s.value = 1;
      expect(runs, 1);
      stop();
    });

    test('isTracking reflects the active node', () {
      expect(isTracking, isFalse);
      late bool inside, insideUntracked;
      final s = signal(0);
      final stop = effect(() {
        s.value;
        inside = isTracking;
        insideUntracked = untracked(() => isTracking);
      });
      expect(inside, isTrue);
      expect(insideUntracked, isFalse);
      stop();
      expect(isTracking, isFalse);
    });
  });

  group('subscribe', () {
    test('fires immediately, then on change', () {
      final s = signal(1);
      final seen = <int>[];
      final dispose = s.subscribe(seen.add);
      s.value = 2;
      dispose();
      s.value = 3;
      expect(seen, [1, 2]);
    });
  });

  group('Computed', () {
    test('eagerly recomputes and caches', () {
      final s = signal(2);
      var computes = 0;
      final c = computed(() {
        computes++;
        return s.value * 10;
      });
      expect(c.value, 20);
      final afterCreate = computes; // initial value + first effect run
      expect(c.value, 20); // cached — no recompute on read
      expect(computes, afterCreate);
      s.value = 3;
      expect(c.value, 30);
      expect(computes, afterCreate + 1);
      c.dispose();
    });

    test('dispose stops recompute', () {
      final s = signal(1);
      final c = computed(() => s.value + 1);
      c.dispose();
      expect(c.disposed, isTrue);
      s.value = 5;
      expect(c.peek(), 2);
    });
  });
}
