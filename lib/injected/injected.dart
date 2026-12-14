/// [Injected] reactive primitive with automatic dependency tracking,
/// manual overrides, and state interception.
///
/// An [Injected] has exactly two write paths:
///
/// - **derive** — the tracked [creator] runs once at construction and again
///   whenever a signal read inside it changes. A failed derive holds the last
///   good value and reports the error via [onError] / [lastError].
/// - **override** — manual writes via [value], [set], [update], [call], or
///   [override]. An override sets [isOverridden] and sticks until the next
///   successful derive overwrites it; [reset] discards it immediately and
///   re-derives.
///
/// Every transition — derive, write, or reset — passes through the optional
/// [StateTransformer], which can accept, rewrite, or veto the next value.
library;

import 'package:signals/core/signals.dart';
import 'package:signals/core/debug_events.dart';

/// Every [Injected] created and not yet [Injected.dispose]d.
final debugInjected = <Injected<dynamic>>{};

/// The origin of an [Injected] state transition.
enum InjectedTransition {
  /// Produced by re-running the tracked creator after a dependency change.
  derive,

  /// A manual write ([Injected.set], [Injected.update], ...).
  write,

  /// [Injected.reset] re-syncing with the creator.
  reset,
}

/// Shapes every transition. Return `next` to accept, a modified value
/// to rewrite, or `current` to veto. [kind] says which write path produced
/// the transition.
typedef StateTransformer<T> =
    T Function(T current, T next, InjectedTransition kind);

/// A primitive built from a tracked [creator] callback: it re-derives
/// whenever a dependency read inside [creator] changes, but also accepts
/// manual writes that stick until the next dependency-driven re-derive.
class Injected<T> {
  Injected(
    T Function() creator, {
    T? initialState,
    void Function(T value)? reaction,
    StateTransformer<T>? transformer,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? name,
  }) : _creator = creator,
       _transformer = transformer,
       _onError = onError,
       _name = name {
    debugInjected.add(this);
    T first;
    try {
      first = untracked(creator);
    } catch (e, s) {
      if (initialState is T) {
        first = initialState;
        _lastError = e;
        _onError?.call(e, s);
      } else {
        rethrow;
      }
    }
    _signal = Signal<T>(first, name: name);

    // Tracks creator's dependencies and re-derives on every change. The
    // effect's first run re-computes the same value; Signal.set's equality
    // cutoff makes that a no-op.
    _stop = effect(() {
      final T v;
      try {
        v = _creator();
      } catch (e, s) {
        _lastError = e;
        _onError?.call(e, s); // hold last good value
        return;
      }
      _overridden = false;
      _lastError = null;
      _apply(v, InjectedTransition.derive);
      emitDebugEvent(kDebugCategoryInjected, '${_name ?? 'injected'} derive');
    });

    if (reaction != null) {
      _reactionDisposer = subscribe((v) => untracked(() => reaction(v)));
    }
  }

  final T Function() _creator;
  final StateTransformer<T>? _transformer;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final String? _name;

  /// Optional debug name.
  String? get name => _name;

  late final Signal<T> _signal;
  late final Dispose _stop;
  Dispose? _reactionDisposer;
  bool _overridden = false;
  Object? _lastError;
  bool _disposed = false;

  /// Whether this instance has been disposed. Mutators become no-ops.
  bool get disposed => _disposed;

  /// True while the current value came from a manual write rather than
  /// the last derivation.
  bool get isOverridden => _overridden;

  /// The error thrown by the most recent failed derive, or null if the last
  /// derive succeeded.
  Object? get lastError => _lastError;

  /// Tracked read/write of the current value.
  T get value => _signal.value;
  set value(T next) => _write(next);

  /// Alias for [value].
  T get state => value;
  set state(T next) => _write(next);

  /// Shorthand for [value] (tracked read): `injected()` or with [applier]
  /// `injected((s) => s + 1)`.
  T call([T Function(T current)? applier]) =>
      applier != null ? (value = applier(peek())) : value;

  /// Method form of `value =`, handy as a tear-off (e.g. `onTap: () => c.set(c.state + 1)`).
  void set(T next) => _write(next);

  /// Explicitly overrides the derived value. Identical to [set]; exists so
  /// call sites can make the override intent obvious.
  void override(T next) => _write(next);

  /// Derives the next value from the current one and applies it — still
  /// goes through the transformer.
  void update(T Function(T current) updater) => _write(updater(peek()));

  /// Reads the current value without subscribing to it.
  T peek() => _signal.peek();

  /// Discards a manual write and resyncs with [creator] right now.
  void reset() {
    if (_disposed) return;
    _overridden = false;
    _apply(untracked(_creator), InjectedTransition.reset);
    emitDebugEvent(kDebugCategoryInjected, '${_name ?? 'injected'} reset');
  }

  /// Calls [listener] with the current value now, and again on every
  /// subsequent change. Returns a [Dispose] to stop listening.
  Dispose subscribe(void Function(T value) listener) {
    return effect(() {
      final v = value; // tracked read — keeps the subscription alive
      untracked(() => listener(v));
    });
  }

  void _write(T next) {
    if (_disposed) return;
    _overridden = true;
    _apply(next, InjectedTransition.write);
    emitDebugEvent(kDebugCategoryInjected, '${_name ?? 'injected'} write', '$next');
  }

  void _apply(T next, InjectedTransition kind) {
    final current = peek();
    final v = _transformer == null
        ? next
        : untracked(() => _transformer(current, next, kind));
    _signal.set(v);
  }

  /// Stops the derive effect and reaction and disposes the inner signal,
  /// severing all remaining subscriber edges.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    debugInjected.remove(this);
    _reactionDisposer?.call();
    _stop();
    _signal.dispose();
  }
}
