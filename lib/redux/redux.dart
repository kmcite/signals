/// Redux-style store layered on this package's own [Signal] — a single
/// [ReduxStore] seals off direct writes and exposes state only via
/// [ReduxStore.dispatch] through a folded [Reducer]/[Middleware] chain.
/// [StoreRef] gives middleware and [AsyncAction] thunks read+dispatch
/// access without the write path.
library;

import 'dart:async';

import '../injected/reactive_core.dart';
import '../observer/system_observer.dart';

// ─────────────────────────── types ───────────────────────────

typedef Reducer<S, A> = S Function(S state, A action);
typedef Dispatch<A> = FutureOr<void> Function(A action);

typedef Middleware<S, A> =
    FutureOr<void> Function(
      StoreRef<S, A> store,
      A action,
      Dispatch<A> next,
    );

/// Read + dispatch, no setter. Extends ReadonlySignal so middleware and
/// thunks get the full reactive surface (.value, .watch, use in computed)
/// without any write path.
abstract interface class StoreRef<S, A> implements ReadonlySignal<S> {
  S get state; // non-reactive peek
  FutureOr<void> dispatch(A action);
  bool get isDisposed;
}

/// Performs effects instead of reducing. Never reaches the reducer.
abstract interface class AsyncAction<S, A> {
  Future<void> run(StoreRef<S, A> store);
}

// ─────────────────────────── store ───────────────────────────

class ReduxStore<S, A> extends Signal<S> implements StoreRef<S, A> {
  ReduxStore(
    super.initialState,
    this.reducer, {
    List<Middleware<S, A>> middleware = const [],
    super.name,
    super.transient,
  }) {
    _chain = _build(middleware);
    SystemObserver.instance?.onReduxInit(this, peek());
  }

  final Reducer<S, A> reducer;
  late final Dispatch<A> _chain;
  bool _disposed = false;

  @override
  S get state => peek();

  @override
  bool get isDisposed => _disposed;

  /// Seal every inherited write path — state changes only through dispatch.
  @override
  set value(S _) => throw StateError('ReduxStore: mutate via dispatch()');

  @override
  bool set(S next, {bool Function(S current, S next)? equals}) =>
      throw StateError('ReduxStore: mutate via dispatch()');

  @override
  FutureOr<void> dispatch(A action) {
    if (_disposed) return null;
    try {
      return _chain(action);
    } catch (error, stackTrace) {
      SystemObserver.instance?.onReduxError(this, action, error, stackTrace);
      rethrow;
    }
  }

  /// Fold the chain once at construction, not per dispatch.
  Dispatch<A> _build(List<Middleware<S, A>> middleware) {
    Dispatch<A> next = _apply; // innermost link = the reducer
    for (final m in middleware.reversed) {
      final downstream = next;
      next = (a) => m(this, a, downstream);
    }
    return next;
  }

  // peek(), not value — a dispatch fired from inside an effect must not
  // register this store as that effect's dependency.
  // super.value bypasses the sealed setter above.
  void _apply(A action) {
    final prev = peek();
    final next = reducer(prev, action);
    super.value = next;
    SystemObserver.instance?.onReduxAction(this, action, prev, next);
  }

  ReadonlySignal<T> select<T>(T Function(S) fn) => computed(() => fn(value));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
    SystemObserver.instance?.onReduxDispose(this);
  }
}

// ───────────────────────── middleware ─────────────────────────

/// Intercepts AsyncAction and runs it. Place LAST so upstream middleware
/// still observes thunks. Deliberately not `async`: an async body forces
/// every sync dispatch through a microtask and delays rebuilds by a frame.
Middleware<S, A> asyncMiddleware<S, A>() => (store, action, next) {
  if (action is AsyncAction<S, A>) return action.run(store);
  return next(action);
};

Middleware<S, A> logger<S, A>({String tag = 'store'}) => (store, action, next) {
  final before = store.state;
  void done() =>
      print('[$tag] $before --${action.runtimeType}--> ${store.state}');
  final r = next(action);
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
