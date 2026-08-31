/// A minimal, dependency-free reactive core built from scratch.
///
/// Exposes [Signal], [Computed], [ReadonlySignal], [effect], [untracked],
/// [batch], and [isTracking].
library;

import 'package:meta/meta.dart';

/// Currently-running effect, if any. Reading a [Signal]'s value while an
/// effect is on top of this stack subscribes that effect to it.
/// `null` entries mark an [untracked] region (reads inside it track nothing).
final List<_Effect?> _runStack = [];

/// True while a tracked read is meaningful right now — i.e. inside a
/// running [effect] and not inside a nested [untracked] region. Widget
/// code uses this to fail loudly instead of silently never rebuilding.
bool get isTracking => _runStack.isNotEmpty && _runStack.last != null;

/// Runs [fn] without recording any dependency reads it performs.
T untracked<T>(T Function() fn) {
  _runStack.add(null);
  try {
    return fn();
  } finally {
    _runStack.removeLast();
  }
}

int _batchDepth = 0;
final Set<_Effect> _pendingEffects = {};

/// Runs [fn], deferring every effect re-run triggered inside it until [fn]
/// returns — so N writes across M signals cause each affected effect to
/// re-run at most once, instead of once per write.
T batch<T>(T Function() fn) {
  _batchDepth++;
  try {
    return fn();
  } finally {
    _batchDepth--;
    if (_batchDepth == 0) {
      if (_pendingEffects.isNotEmpty) {
        final due = _pendingEffects.toList();
        _pendingEffects.clear();
        for (final e in due) {
          e._rerun();
        }
      }
    }
  }
}

typedef Dispose = void Function();

/// The read-only contract shared by [Signal], [Computed], and reactive
/// collections — enough surface for middleware, widgets, and generic
/// consumers that only ever read.
abstract class ReadonlySignal<T> {
  T get value;
  T peek();
  bool get disposed;
  Dispose subscribe(void Function(T value) listener);
}

/// A trackable, mutable value — the base primitive. Reading [value] (or
/// calling the instance, `signal()`) inside a running effect subscribes
/// it; [set] notifies subscribers when the value actually changes
/// (subject to [batch]).
class Signal<T> implements ReadonlySignal<T> {
  Signal(this._value, {this.name, this.transient = false});

  T _value;
  final String? name;

  /// When true, [dispose] fires automatically once the last subscriber
  /// unsubscribes — but only after this signal has had at least one
  /// subscriber (so it isn't disposed before anyone ever listens).
  final bool transient;
  bool _everSubscribed = false;
  final Set<_Effect> _subscribers = {};
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  @override
  T get value {
    if (_runStack.isNotEmpty) _runStack.last?._track(this);
    return _value;
  }

  // Goes through _write directly, not the (possibly overridden) set() —
  // so a subclass sealing set() can't accidentally reopen this path too.
  set value(T next) => _write(next);

  /// Shorthand for [value] (tracked read): `count()` instead of `count.value`.
  /// When [applier] is passed, applies the function to the current state and writes the result.
  T call([T Function(T current)? applier]) =>
      applier != null ? value = applier(peek()) : value;

  @override
  T peek() => _value;

  /// Writes [next] and notifies subscribers if it differs under [equals]
  /// (defaults to `==`). Returns whether a change actually happened.
  bool set(T next, {bool Function(T current, T next)? equals}) =>
      _write(next, equals: equals);

  bool _write(T next, {bool Function(T current, T next)? equals}) {
    final same = equals != null ? equals(_value, next) : _value == next;
    if (same) return false;
    _value = next;
    _notify();
    return true;
  }

  void _notify() {
    if (_subscribers.isEmpty) return;
    for (final e in _subscribers.toList()) {
      if (_batchDepth > 0) {
        _pendingEffects.add(e);
      } else {
        e._rerun();
      }
    }
  }

  void _unsubscribe(_Effect e) {
    _subscribers.remove(e);
    if (transient && _everSubscribed && _subscribers.isEmpty && !_disposed) {
      dispose();
    }
  }

  /// Calls [listener] with the current value now, and again on every
  /// subsequent change. Returns a [Dispose] to stop listening.
  @override
  Dispose subscribe(void Function(T value) listener) {
    return effect(() {
      final v = value; // tracked read — keeps the subscription alive
      untracked(() => listener(v));
    });
  }

  @mustCallSuper
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _subscribers.clear();
  }
}

Signal<T> signal<T>(T value, {String? name}) => Signal<T>(value, name: name);

/// A read-only value derived from other signals: recomputes whenever a
/// dependency read inside [compute] changes. Eagerly recomputed and
/// cached (not lazily pulled) — simplest correct semantics for this core.
class Computed<T> implements ReadonlySignal<T> {
  Computed(T Function() compute, {this.name}) : _compute = compute {
    final initial = untracked(compute);
    _storage = Signal<T>(initial, name: name);
    _stop = effect(() {
      final next = _compute();
      _storage.set(next);
    });
  }

  final T Function() _compute;
  final String? name;
  late final Signal<T> _storage;
  late final Dispose _stop;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;
  @override
  T get value => _storage.value;
  T call() => value;
  @override
  T peek() => _storage.peek();
  @override
  Dispose subscribe(void Function(T value) listener) =>
      _storage.subscribe(listener);

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stop();
    _storage.dispose();
  }
}

Computed<T> computed<T>(T Function() compute, {String? name}) =>
    Computed<T>(compute, name: name);

class _Effect {
  _Effect(this._fn);

  final void Function() _fn;
  Set<Signal> _deps = {};
  bool _disposed = false;

  void _clearDeps() {
    for (final d in _deps) {
      d._unsubscribe(this);
    }
  }

  void _track(Signal signal) {
    _deps.add(signal);
    signal._subscribers.add(this);
    signal._everSubscribed = true;
  }

  /// Re-evaluates [_fn], re-tracking dependencies from scratch each run.
  /// Diffs against the previous dependency set so unchanged deps (the
  /// common case) are neither unsubscribed nor resubscribed.
  void run() {
    if (_disposed) return;
    final previous = _deps;
    _deps = {};
    _runStack.add(this);
    try {
      _fn();
    } finally {
      _runStack.removeLast();
    }
    for (final d in previous) {
      if (!_deps.contains(d)) d._unsubscribe(this);
    }
  }

  void _rerun() => run();

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _clearDeps();
    _deps = {};
  }
}

/// Runs [fn] immediately and re-runs it whenever any signal it read
/// changes. Returns a [Dispose] callback that stops future re-runs.
Dispose effect(void Function() fn) {
  final e = _Effect(fn);
  e.run();
  return e.dispose;
}
