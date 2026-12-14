import 'package:flutter/foundation.dart' show VoidCallback;

import 'core.dart';
import 'debug_events.dart';

/// Cleanup handle returned by subscriptions and effects.
typedef Dispose = VoidCallback;

/// Runs [fn] with dependency tracking suspended: signals read inside do not
/// subscribe the surrounding consumer, if any.
T untracked<T>(T Function() fn) {
  final suspended = List<NodeMixin>.of(activeSinks);
  activeSinks.clear();
  try {
    return fn();
  } finally {
    activeSinks.addAll(suspended);
  }
}

/// The read-only view of a signal: tracked [value] reads, untracked [peek],
/// and [subscribe] for imperative listeners.
abstract interface class ReadonlySignal<T> {
  T get value;
  T peek();
  Dispose subscribe(void Function(T value) listener);
  bool get disposed;
}

/// A mutable, trackable cell. Reading [value] inside a tracking context
/// (an [Effect] body, a [Computed] compute, or a [SignalConsumer] build)
/// subscribes the consumer to this signal; writing via [set] notifies all
/// subscribers when the value actually changes.
class Signal<T> with NodeMixin implements ReadonlySignal<T> {
  Signal(this._value, {String? name, this.transient = false}) {
    this.name = name;
  }

  T _value;
  final bool transient;
  bool _everSubscribed = false;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  /// Tracked read � subscribes the active consumer, if any.
  @override
  T get value => link(_value);

  set value(T next) => set(next);

  /// Shorthand for [value] (tracked read): s() instead of s.value.
  /// When [applier] is passed, applies the function to the current state and writes the result.
  T call([T Function(T current)? applier]) {
    if (applier != null) {
      final next = applier(peek());
      set(next);
      return next;
    }
    return value;
  }

  /// Untracked read of the current value.
  @override
  T peek() => _value;

  /// Notify subscribers when [newValue] differs from the current value.
  bool set(T newValue, {bool Function(T current, T next)? equals}) {
    final same = equals != null ? equals(_value, newValue) : _value == newValue;
    if (same) return false;
    _value = newValue;
    notify();
    return true;
  }

  @override
  void onSinkAdded(NodeMixin sink) {
    _everSubscribed = true;
  }

  @override
  void onSinkRemoved(NodeMixin sink) {
    if (transient && _everSubscribed && sinks.isEmpty && !_disposed) {
      dispose();
    }
  }

  /// Run [listener] now and again on every change. Returns an unsubscribe
  /// callback (see [effect]).
  @override
  Dispose subscribe(void Function(T value) listener) {
    return effect(() {
      final v = value;
      untracked(() => listener(v));
    });
  }

  /// Sever all dependency edges and mark this signal disposed.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}

/// Creates a [Signal].
Signal<T> signal<T>(T initial, {String? name, bool transient = false}) =>
    Signal<T>(initial, name: name, transient: transient);

/// A read-only value derived from other signals: recomputes whenever a
/// dependency read inside [compute] changes. Eagerly recomputed and
/// cached.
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

/// Creates a [Computed].
Computed<T> computed<T>(T Function() compute, {String? name}) =>
    Computed<T>(compute, name: name);

/// Runs [fn] once immediately, then again whenever a tracked dependency
/// changes. Returns a [VoidCallback] that disposes the effect: severs its
/// dependency edges, removes it from [globalSources], and prevents further
/// reruns.
VoidCallback effect(VoidCallback fn) => Effect(fn).dispose;

class Effect extends Node {
  Effect(this._callback, {String? name}) : super(name: name) {
    try {
      _run();
    } catch (e) {
      dispose();
      rethrow;
    }
  }

  final VoidCallback _callback;
  bool _disposed = false;
  bool _running = false;

  @override
  void notify() {
    if (_disposed) return;
    _run();
    super.notify();
  }

  void _run() {
    // Guard against re-entrant reruns: an effect body that writes to a
    // dependency it also reads would otherwise notify itself mid-run and
    // loop without bound.
    if (_running) return;
    _running = true;
    final n = name;
    try {
      track(_callback);
      emitDebugEvent(kDebugCategoryCore, '⚡ $n');
    } catch (e) {
      emitDebugEvent(kDebugCategoryCore, 'effect error in $n', '$e');
      rethrow;
    } finally {
      _running = false;
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}
