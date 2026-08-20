/// Bloc/Cubit machinery layered on this package's own [Signal] — no
/// `flutter_bloc`, no external reactive library. [Cubit] exposes a
/// tracked [Cubit.state] plus [Cubit.select]/[Cubit.listen] for slicing
/// and side effects; [Bloc] adds event-to-handler dispatch via [Bloc.on]
/// with per-event-type [EventTransformer] concurrency control
/// (sequential/concurrent/droppable/restartable). [BlocObserver.instance]
/// hooks lifecycle/event/error notifications globally, independent of the
/// plain [Signal] observer.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../injected/reactive_core.dart';
import '../observer/system_observer.dart';

typedef EventHandler<E, S> = FutureOr<void> Function(E event, Emitter<S> emit);
typedef StateEquals<S> = bool Function(S previous, S next);

enum EventTransformer { sequential, concurrent, droppable, restartable }

/// ---------------------------------------------------------------------------
/// Observer
/// ---------------------------------------------------------------------------

abstract class BlocObserver {
  const BlocObserver();

  static BlocObserver? instance;

  void onCreate(Cubit cubit) {}
  void onEvent(Bloc bloc, Object? event) {}
  void onChange(Cubit cubit, Object? current, Object? next) {}
  void onError(Cubit cubit, Object error, StackTrace stackTrace) {}
  void onClose(Cubit cubit) {}

  /// Event was superseded before it ran ([EventTransformer.restartable])
  /// or skipped entirely because a prior event was still in flight
  /// ([EventTransformer.droppable]).
  void onDrop(Bloc bloc, Object? event, {required bool wasRestarted}) {}
}

/// ---------------------------------------------------------------------------
/// Emitter
/// ---------------------------------------------------------------------------

class Emitter<S> {
  Emitter._(this._cubit);

  final Cubit<S> _cubit;
  final List<Dispose> _cancelCallbacks = [];
  bool _canceled = false;
  bool _completed = false;

  bool get isDone => _canceled || _completed || _cubit.isClosed;

  S get state => _cubit.stateNoTrack;

  void call(S state) {
    if (isDone) return;
    _cubit._emit(state);
  }

  void update(S Function(S current) fn) {
    if (isDone) return;
    _cubit._emit(fn(_cubit.stateNoTrack));
  }

  void onCancel(Dispose cb) {
    if (_canceled || _completed) {
      cb();
      return;
    }
    _cancelCallbacks.add(cb);
  }

  Future<void> onSignal<T>(
    ReadonlySignal<T> source, {
    required S Function(T value) onData,
    bool fireImmediately = false,
  }) {
    final completer = Completer<void>();
    var first = true;
    final cleanup = source.subscribe((value) {
      if (first) {
        first = false;
        if (!fireImmediately) return;
      }
      if (isDone) return;
      untracked(() => call(onData(value)));
    });
    onCancel(() {
      cleanup();
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  Future<void> forEach<T>(
    Stream<T> stream, {
    required S Function(T data) onData,
    S Function(Object error, StackTrace st)? onError,
  }) {
    final completer = Completer<void>();
    final sub = stream.listen(
      (data) {
        if (isDone) return;
        call(onData(data));
      },
      onError: (Object e, StackTrace st) {
        if (isDone) return;
        if (onError != null) {
          call(onError(e, st));
        } else {
          _cubit._reportError(e, st);
        }
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: false,
    );
    onCancel(() {
      sub.cancel();
      if (!completer.isCompleted) completer.complete();
    });
    return completer.future;
  }

  void _cancel() {
    if (_canceled || _completed) return;
    _canceled = true;
    _runCancelCallbacks();
  }

  /// FIX: normal completion previously left every `onSignal`/`forEach`
  /// subscription alive forever — `isDone` became true but nothing ever
  /// called the underlying `subscribe`/`listen` cleanup. Completion now
  /// tears down bindings exactly like cancellation does.
  void _complete() {
    if (_canceled || _completed) return;
    _completed = true;
    _runCancelCallbacks();
  }

  void _runCancelCallbacks() {
    for (final cb in _cancelCallbacks) {
      cb();
    }
    _cancelCallbacks.clear();
  }
}

/// ---------------------------------------------------------------------------
/// Cubit
/// ---------------------------------------------------------------------------

abstract class Cubit<S> {
  Cubit(S initialState, {String? name, StateEquals<S>? equals})
    : _equals = equals,
      _state = signal<S>(initialState, name: name ?? '$S.state') {
    BlocObserver.instance?.onCreate(this);
    SystemObserver.instance?.onBlocCreate(this);
  }

  final Signal<S> _state;
  final StateEquals<S>? _equals;
  final List<Dispose> _cleanups = [];

  // Cache for select() so repeated calls with the same key don't allocate
  // a new computed node each time (e.g. calling select() inside build()).
  final Map<Object, ReadonlySignal<Object?>> _selectCache = {};

  bool _closed = false;

  S get state => _state.value;

  S call() => state;

  S get stateNoTrack => _state.peek();

  ReadonlySignal<S> get stateSignal => _state;

  bool get isClosed => _closed;

  /// Derived, memoized slice of state. Disposed with the cubit.
  ///
  /// Pass [cacheKey] (e.g. a symbol or const string identifying the
  /// selector) to reuse the same underlying [computed] across repeated
  /// calls — otherwise each call allocates a new node.
  ReadonlySignal<R> select<R>(
    R Function(S state) selector, {
    Object? cacheKey,
    String? name,
  }) {
    if (cacheKey != null) {
      final cached = _selectCache[cacheKey];
      if (cached != null) return cached as ReadonlySignal<R>;
    }
    final c = computed<R>(() => selector(_state.value), name: name);
    _cleanups.add(c.dispose);
    if (cacheKey != null) {
      _selectCache[cacheKey] = c as ReadonlySignal<Object?>;
    }
    return c;
  }

  Dispose watchEffect(void Function() fn) {
    final cleanup = effect(fn);
    _cleanups.add(cleanup);
    return cleanup;
  }

  @protected
  void emit(S newState) {
    if (_closed) {
      throw StateError('emit() called after close() on $runtimeType');
    }
    _emit(newState);
  }

  void _emit(S newState) {
    final current = _state.peek();
    final same = _equals != null
        ? _equals(current, newState)
        : current == newState;
    if (same) return;
    onChange(current, newState);
    BlocObserver.instance?.onChange(this, current, newState);
    SystemObserver.instance?.onBlocChange(this, current, newState);
    _state.value = newState;
  }

  @protected
  @mustCallSuper
  void onChange(S current, S next) {}

  @protected
  @mustCallSuper
  void onError(Object error, StackTrace stackTrace) {
    BlocObserver.instance?.onError(this, error, stackTrace);
    SystemObserver.instance?.onBlocError(this, error, stackTrace);
  }

  void _reportError(Object e, StackTrace st) => onError(e, st);

  Dispose listen(
    void Function(S state) onData, {
    bool fireImmediately = false,
  }) {
    var first = true;
    final cleanup = _state.subscribe((value) {
      if (first) {
        first = false;
        if (!fireImmediately) return;
      }
      untracked(() => onData(value));
    });
    _cleanups.add(cleanup);
    return () {
      cleanup();
      _cleanups.remove(cleanup);
    };
  }

  @mustCallSuper
  void close() {
    if (_closed) return;
    _closed = true;
    for (final c in List<Dispose>.from(_cleanups)) {
      c();
    }
    _cleanups.clear();
    _selectCache.clear();
    BlocObserver.instance?.onClose(this);
    SystemObserver.instance?.onBlocClose(this);
    _state.dispose();
  }
}

/// ---------------------------------------------------------------------------
/// Bloc
/// ---------------------------------------------------------------------------

class _HandlerEntry<S> {
  _HandlerEntry(this.handler, this.transformer);

  final FutureOr<void> Function(Object event, Emitter<S> emit) handler;
  final EventTransformer transformer;

  Future<void> queue = Future<void>.value();
  bool inFlight = false;
  Emitter<S>? current;
}

abstract class Bloc<Event extends Object, S> extends Cubit<S> {
  Bloc(super.initialState, {super.name, super.equals});

  final Map<Type, _HandlerEntry<S>> _handlers = {};

  @protected
  void on<E extends Event>(
    EventHandler<E, S> handler, {
    EventTransformer transformer = EventTransformer.sequential,
  }) {
    assert(!_handlers.containsKey(E), 'Handler for $E already registered');
    _handlers[E] = _HandlerEntry<S>(
      (event, emit) => handler(event as E, emit),
      transformer,
    );
  }

  Future<void> add(Event event) {
    if (_closed) {
      throw StateError('add() called after close() on $runtimeType');
    }
    final entry = _handlers[event.runtimeType];
    if (entry == null) {
      throw StateError(
        'No handler for ${event.runtimeType} in $runtimeType. '
        'Missing on<${event.runtimeType}>()? Note: dispatch matches the '
        'exact runtime type registered in on<E>() — subclasses of a '
        'registered event type will NOT match.',
      );
    }

    onEvent(event);
    BlocObserver.instance?.onEvent(this, event);
    SystemObserver.instance?.onBlocEvent(this, event);

    switch (entry.transformer) {
      case EventTransformer.sequential:
        final next = entry.queue.then((_) => _invoke(entry, event));
        entry.queue = next.catchError((_) {});
        return next;

      case EventTransformer.concurrent:
        return _invoke(entry, event);

      case EventTransformer.droppable:
        if (entry.inFlight) {
          BlocObserver.instance?.onDrop(this, event, wasRestarted: false);
          return Future<void>.value();
        }
        entry.inFlight = true;
        return _invoke(entry, event).whenComplete(() => entry.inFlight = false);

      case EventTransformer.restartable:
        if (entry.current != null) {
          BlocObserver.instance?.onDrop(this, event, wasRestarted: true);
          entry.current!._cancel();
        }
        final emitter = Emitter<S>._(this);
        entry.current = emitter;
        return _run(entry, event, emitter).whenComplete(() {
          if (identical(entry.current, emitter)) entry.current = null;
        });
    }
  }

  Future<void> _invoke(_HandlerEntry<S> entry, Event event) =>
      _run(entry, event, Emitter<S>._(this));

  Future<void> _run(
    _HandlerEntry<S> entry,
    Event event,
    Emitter<S> emitter,
  ) async {
    try {
      await entry.handler(event, emitter);
    } catch (e, st) {
      onError(e, st);
    } finally {
      emitter._complete();
    }
  }

  @protected
  @mustCallSuper
  void onEvent(Event event) {}

  @override
  void close() {
    for (final entry in _handlers.values) {
      entry.current?._cancel();
    }
    _handlers.clear();
    super.close();
  }
}
