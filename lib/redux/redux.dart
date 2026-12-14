/// Redux-style state management built on top of [Signal] via composition.
///
/// Dispatches actions through a folded [Reducer]/[Middleware] chain to mutate
/// state, while exposing [ReadonlySignal] reactivity for Flutter widgets and
/// computed dependencies.
library;

import 'dart:async';

import '../core/signals.dart';
import '../core/debug_events.dart';

// ─────────────────────────── types ───────────────────────────

typedef Reducer<S, A> = S Function(S state, A action);
typedef Dispatch<A> = FutureOr<void> Function(A action);

typedef Middleware<S, A> = FutureOr<void> Function(
  ReduxStore<S, A> store,
  A action,
  Dispatch<A> next,
);

// ─────────────────────────── store ───────────────────────────

/// Every [ReduxStore] created and not yet [ReduxStore.dispose]d.
final debugStores = <ReduxStore<dynamic, dynamic>>{};

/// A Redux store composed around a private [Signal].
///
/// Implements [ReadonlySignal<S>] to guarantee that outside consumers can only
/// mutate state by dispatching actions through [dispatch] or `store(action)`.
class ReduxStore<S, A> implements ReadonlySignal<S> {
  ReduxStore(
    S initialState,
    this.reducer, {
    List<Middleware<S, A>> middleware = const [],
    String? name,
  }) : _storage = Signal<S>(initialState, name: name) {
    debugStores.add(this);
    _chain = _build(middleware);
  }

  final Reducer<S, A> reducer;
  final Signal<S> _storage;
  late final Dispatch<A> _chain;

  final Map<Object, ReadonlySignal<Object?>> _selectCache = {};
  final List<Dispose> _cleanups = [];
  bool _disposed = false;

  String? get name => _storage.name;

  @override
  bool get disposed => _disposed || _storage.disposed;

  bool get isDisposed => disposed;

  @override
  S get value => _storage.value;

  /// Untracked read of the current state.
  S get state => peek();

  @override
  S peek() => _storage.peek();

  @override
  Dispose subscribe(void Function(S value) listener) =>
      _storage.subscribe(listener);

  /// When called with no arguments, performs a tracked read of [value].
  /// When called with [action], dispatches the action and returns [peek].
  S call([A? action]) {
    if (action != null) {
      dispatch(action);
      return peek();
    }
    return value;
  }

  /// Dispatches [action] through the middleware chain down to the [reducer].
  FutureOr<void> dispatch(A action) {
    if (_disposed) return null;
    return _chain(action);
  }

  /// Fold the chain once at construction, not per dispatch.
  Dispatch<A> _build(List<Middleware<S, A>> middleware) {
    Dispatch<A> next = _apply;
    for (final m in middleware.reversed) {
      final downstream = next;
      next = (a) => m(this, a, downstream);
    }
    return next;
  }

  void _apply(A action) {
    final prev = _storage.peek();
    final next = reducer(prev, action);
    _storage.set(next);
  }

  /// Derived, memoized slice of state.
  ///
  /// Pass [cacheKey] to reuse an existing [computed] across rebuilds.
  ReadonlySignal<R> select<R>(
    R Function(S state) selector, {
    Object? cacheKey,
    String? name,
  }) {
    if (cacheKey != null) {
      final cached = _selectCache[cacheKey];
      if (cached != null) return cached as ReadonlySignal<R>;
    }
    final c = computed<R>(() => selector(_storage.value), name: name);
    _cleanups.add(c.dispose);
    if (cacheKey != null) {
      _selectCache[cacheKey] = c as ReadonlySignal<Object?>;
    }
    return c;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final cleanup in _cleanups) {
      cleanup();
    }
    _cleanups.clear();
    _selectCache.clear();
    debugStores.remove(this);
    _storage.dispose();
  }
}

/// Creates a [ReduxStore] instance.
ReduxStore<S, A> reduxStore<S, A>(
  S initialState,
  Reducer<S, A> reducer, {
  List<Middleware<S, A>> middleware = const [],
  String? name,
}) {
  return ReduxStore<S, A>(
    initialState,
    reducer,
    middleware: middleware,
    name: name,
  );
}

// ───────────────────────── middleware ─────────────────────────

Middleware<S, A> logger<S, A>({String tag = 'store'}) => (store, action, next) {
  final before = store.state;
  void done() =>
      print('[$tag] $before --${action.runtimeType}--> ${store.state}');
  final r = next(action);
  if (r is Future) return r.whenComplete(done);
  done();
  return null;
};

/// Records every dispatch into the [debugEvents] log instead of printing.
Middleware<S, A> debugMiddleware<S, A>() => (store, action, next) {
  final r = next(action);
  void done() => emitDebugEvent(
    kDebugCategoryRedux,
    'dispatch: ${store.name ?? 'store'}',
    '$action → ${store.state}',
  );
  if (r is Future) return r.whenComplete(done);
  done();
  return null;
};

Middleware<S, A> guard<S, A>(A Function(Object, StackTrace) onError) =>
    (store, action, next) {
      try {
        final r = next(action);
        if (r is Future) {
          return r.catchError(
            (Object e, StackTrace st) => store.dispatch(onError(e, st)),
          );
        }
        return null;
      } catch (e, st) {
        return store.dispatch(onError(e, st));
      }
    };
