import 'package:flutter_test/flutter_test.dart';
import 'package:signals/signals.dart';

void main() {
  group('Injected', () {
    test('derives from tracked dependencies and re-derives on change', () {
      final a = signal(1);
      final b = signal(2);
      final sum = Injected(() => a() + b());

      expect(sum(), 3);

      a.value = 10;
      expect(sum(), 12);

      b.value = 20;
      expect(sum(), 30);

      sum.dispose();
    });

    test('manual write sticks until next derive; isOverridden flips', () {
      final a = signal(1);
      final inj = Injected(() => a() * 10);

      expect(inj.isOverridden, isFalse);

      inj.set(999);
      expect(inj(), 999);
      expect(inj.isOverridden, isTrue);

      a.value = 2; // triggers derive, stomping the override
      expect(inj(), 20);
      expect(inj.isOverridden, isFalse);

      inj.dispose();
    });

    test('override() alias behaves like set()', () {
      final inj = Injected(() => 0);
      inj.override(5);
      expect(inj(), 5);
      expect(inj.isOverridden, isTrue);
      inj.dispose();
    });

    test('update() derives from current value', () {
      final inj = Injected(() => 1);
      inj.update((v) => v + 1);
      expect(inj(), 2);
      inj.dispose();
    });

    test('reset() re-syncs with creator and clears override', () {
      final a = signal(1);
      final inj = Injected(() => a() + 100);

      inj.set(-1);
      expect(inj(), -1);

      a.value = 5; // change dependency without notifying... a() is tracked
      inj.set(-1); // override again after derive
      inj.reset();
      expect(inj(), 105);
      expect(inj.isOverridden, isFalse);

      inj.dispose();
    });

    test('transformer can rewrite, veto, and sees the transition kind', () {
      final kinds = <InjectedTransition>[];
      final a = signal(1);
      final inj = Injected(
        () => a(),
        transformer: (current, next, kind) {
          kinds.add(kind);
          if (next < 0) return current; // veto negatives
          return next * 2; // rewrite
        },
      );

      // First derive happens at construction: 1 -> 2
      expect(inj(), 2);
      expect(kinds, [InjectedTransition.derive]);

      a.value = 3; // derive: 3 -> 6
      expect(inj(), 6);
      expect(kinds.last, InjectedTransition.derive);

      inj.set(10); // write: 10 -> 20
      expect(inj(), 20);
      expect(kinds.last, InjectedTransition.write);

      inj.set(-5); // vetoed
      expect(inj(), 20);

      inj.reset(); // reset: a() == 3 -> 6
      expect(inj(), 6);
      expect(kinds.last, InjectedTransition.reset);

      inj.dispose();
    });

    test('failed derive holds last good value and reports via onError', () {
      final a = signal(1);
      Object? reported;
      final inj = Injected(
        () {
          final v = a();
          if (v < 0) throw StateError('negative');
          return v;
        },
        onError: (e, s) => reported = e,
      );

      expect(inj(), 1);
      expect(inj.lastError, isNull);

      a.value = -1;
      expect(inj(), 1); // last good value held
      expect(reported, isA<StateError>());
      expect(inj.lastError, isA<StateError>());

      a.value = 7; // recovers
      expect(inj(), 7);
      expect(inj.lastError, isNull);

      inj.dispose();
    });

    test('initialState is used when the first creator() throws', () {
      Object? reported;
      final inj = Injected<int>(
        () => throw StateError('boom'),
        initialState: 42,
        onError: (e, s) => reported = e,
      );

      expect(inj(), 42);
      expect(inj.lastError, isA<StateError>());
      expect(reported, isA<StateError>());

      inj.dispose();
    });

    test('throws at construction when creator throws and no initialState', () {
      expect(
        () => Injected<int>(() => throw StateError('boom')),
        throwsStateError,
      );
    });

    test('reaction fires on changes, untracked', () {
      final a = signal(0);
      final seen = <int>[];
      final inj = Injected(() => a(), reaction: seen.add);

      expect(seen, [0]); // fires immediately
      a.value = 1;
      expect(seen, [0, 1]);

      inj.dispose();
    });

    test('subscribe receives current value and subsequent changes', () {
      final a = signal(1);
      final inj = Injected(() => a());
      final seen = <int>[];
      final stop = inj.subscribe(seen.add);

      expect(seen, [1]);
      inj.set(5);
      expect(seen, [1, 5]);
      stop();
      inj.set(6);
      expect(seen, [1, 5]);

      inj.dispose();
    });

    test('dispose() severs all subscribers and blocks mutations', () {
      final a = signal(1);
      final inj = Injected(() => a());
      final seen = <int>[];
      inj.subscribe(seen.add);

      inj.dispose();
      expect(inj.disposed, isTrue);

      a.value = 10; // derive effect stopped
      inj.set(99); // no-op after dispose
      expect(seen, [1]);
      expect(inj.peek(), 1);
    });
  });
}
