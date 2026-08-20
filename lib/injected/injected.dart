part of 'reactive_core.dart';

/// Shapes every transition. Return `next` to accept, a modified value
/// to rewrite, or `current` to veto.
typedef StateInterceptor<T> = T Function(T current, T next);

/// A primitive built from a tracked [creator] callback: it re-derives
/// whenever a dependency read inside [creator] changes, but can also be
/// mutated directly via [value]/[state]/[set]/[update] — a manual write
/// sticks until the next dependency-driven re-derive overwrites it.
///
/// Built entirely on the from-scratch core in this library (a private
/// trackable cell + [effect]) — no external reactive library involved.
class Injected<T> {
  Injected(
    T Function() creator, {
    T? initialState,
    void Function(T value)? reaction,
    StateInterceptor<T>? interceptor,
    String? name,
  }) : _creator = creator,
       _interceptor = interceptor,
       _name = name {
    T first;
    try {
      first = untracked(creator);
    } catch (e) {
      if (initialState is T) {
        first = initialState;
      } else {
        rethrow;
      }
    }
    _signal = Signal<T>(first, name: name);
    SystemObserver.instance?.onInjectedCreate(this, first);

    // Tracks creator's dependencies and re-derives on every change,
    // including this first run (redundant vs. the untracked call above,
    // but keeps a single code path for every derive, first or not).
    _stop = effect(() {
      final T v;
      try {
        v = _creator();
      } catch (e, s) {
        SystemObserver.instance?.onInjectedError(this, e, s);
        return; // hold last good value
      }
      _overridden = false;
      _apply(v, 'derive');
    });

    if (reaction != null) {
      _reactionDisposer = subscribe((v) => untracked(() => reaction(v)));
    }
  }

  final T Function() _creator;
  final StateInterceptor<T>? _interceptor;
  final String? _name;

  /// Optional debug name.
  String? get name => _name;

  late final Signal<T> _signal;
  late final Dispose _stop;
  Dispose? _reactionDisposer;
  bool _overridden = false;
  bool _disposed = false;

  /// True while the current value came from a manual write rather than
  /// the last derivation.
  bool get isOverridden => _overridden;

  /// Tracked read/write of the current value.
  T get value => _signal.value;
  set value(T next) {
    _overridden = true;
    _apply(next, 'write');
  }

  /// Alias for [value].
  T get state => value;
  set state(T next) => value = next;

  /// Method form of `value =`, handy as a tear-off (e.g. `onTap: () => c.set(c.state + 1)`).
  void set(T next) => value = next;

  /// Derives the next value from the current one and applies it — still
  /// goes through the interceptor/cutoff pipeline.
  void update(T Function(T current) updater) => value = updater(peek());

  /// Reads the current value without subscribing to it.
  T peek() => _signal.peek();

  /// Discards a manual write and resyncs with [creator] right now.
  void reset() {
    _overridden = false;
    _apply(untracked(_creator), 'reset');
  }

  /// Calls [listener] with the current value now, and again on every
  /// subsequent change (this instance acting as its own reaction source).
  /// Returns a [Dispose] to stop listening.
  Dispose subscribe(void Function(T value) listener) {
    return effect(() {
      final v = value; // tracked read — keeps the subscription alive
      untracked(() => listener(v));
    });
  }

  void _apply(T next, String verb) {
    final current = peek();
    final v = _interceptor == null
        ? next
        : untracked(() => _interceptor(current, next));
    final changed = _signal.set(v);
    if (changed) {
      SystemObserver.instance?.onInjectedUpdate(this, current, v, verb);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _reactionDisposer?.call();
    _stop();
    SystemObserver.instance?.onInjectedDispose(this);
  }
}
