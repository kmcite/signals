/// Bloc/Cubit machinery layered on this package's own [Signal] — no `bloc`,
/// no `flutter_bloc`, no Flutter dependency.
///
/// * [Cubit] — tracked [Cubit.state], [Cubit.select], [Cubit.listen],
///   [Cubit.stream], [Change] notifications.
/// * [Bloc] — two dispatch styles that coexist: override [Bloc.onEvent] to
///   handle a sealed family with one `switch`, and/or register [Bloc.on] for
///   individual event types. Both carry [EventTransformer] concurrency
///   control and produce [Transition]s.
/// * [ReplayMixin] / [ReplayCubit] / [ReplayBloc] — undo/redo.
/// * [HydratedMixin] / [HydratedCubit] / [HydratedBloc] — persistence via
///   [HydratedStorage.instance].
/// * [BlocObserver.instance] — global hooks, defaulting to
///   [LoggingBlocObserver] in debug builds.
library;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/signals.dart';
import '../core/debug_events.dart';

typedef EventHandler<E, S> = FutureOr<void> Function(E event, Emitter<S> emit);
typedef StateEquals<S> = bool Function(S previous, S next);

/// Concurrency policy for a handler.
///
/// * [sequential] — events queue; each waits for the previous to finish.
/// * [concurrent] — handlers run in parallel, completing in any order.
/// * [droppable] — events arriving while one is in flight are discarded.
/// * [restartable] — a new event cancels the in-flight handler's emitter.
enum EventTransformer { sequential, concurrent, droppable, restartable }

// /// True when asserts are enabled (debug/JIT), false in release AOT.
// final bool kDebugModeDart = () {
//   var debug = false;
//   assert(() {
//     debug = true;
//     return true;
//   }());
//   return debug;
// }();

/// ---------------------------------------------------------------------------
/// Change / Transition
/// ---------------------------------------------------------------------------

/// A state change. Produced for every accepted [Cubit.emit].
@immutable
class Change<S> {
  const Change({required this.currentState, required this.nextState});

  final S currentState;
  final S nextState;

  @override
  String toString() => 'Change($currentState → $nextState)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Change<S> &&
          other.currentState == currentState &&
          other.nextState == nextState;

  @override
  int get hashCode => Object.hash(currentState, nextState);
}

/// A [Change] attributed to the event that caused it.
///
/// Produced only for emits made through a handler's [Emitter]. A direct
/// [Cubit.emit] on a [Bloc] yields a plain [Change].
///
/// Because this extends [Change], [Cubit.onChange] receives the transition
/// itself for handler emits — `if (change is Transition)` recovers the event
/// without a separate hook.
@immutable
class Transition<E, S> extends Change<S> {
  const Transition({
    required super.currentState,
    required this.event,
    required super.nextState,
  });

  final E event;

  @override
  String toString() =>
      'Transition($currentState --${event.runtimeType}--> $nextState)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Transition<E, S> &&
          other.currentState == currentState &&
          other.event == event &&
          other.nextState == nextState;

  @override
  int get hashCode => Object.hash(currentState, event, nextState);
}

/// Every [Cubit] created and not yet [Cubit.close]d. Used by the debug UI.
final debugBlocs = <Cubit<dynamic>>{};

/// ---------------------------------------------------------------------------
/// Observer
/// ---------------------------------------------------------------------------

abstract class BlocObserver {
  const BlocObserver();

  /// Defaults to [LoggingBlocObserver] in debug builds and `null` in release,
  /// so shipping code pays nothing. Assign your own, or `null` to silence.
  static BlocObserver? instance = kDebugMode
      ? const LoggingBlocObserver()
      : null;

  void onCreate(Cubit cubit) {}
  void onEvent(Bloc bloc, Object event) {}
  void onTransition(Bloc bloc, Transition transition) {}

  /// Fires for every change, including those that are also [Transition]s.
  void onChange(Cubit cubit, Change change) {}

  void onError(Cubit cubit, Object error, StackTrace stackTrace) {}
  void onClose(Cubit cubit) {}

  /// Event was superseded before it ran ([EventTransformer.restartable]) or
  /// skipped because a prior event was still in flight
  /// ([EventTransformer.droppable]).
  void onDrop(Bloc bloc, Object event, {required bool wasRestarted}) {}
}

/// Console-logging observer, installed by default in debug builds.
///
/// Categories toggle independently, and long `toString()` output is clipped
/// to [maxValueLength] so a fat state object doesn't swamp the console:
///
/// ```dart
/// BlocObserver.instance = const LoggingBlocObserver(
///   logLifecycle: false,
///   maxValueLength: 120,
/// );
/// ```
class LoggingBlocObserver extends BlocObserver {
  const LoggingBlocObserver({
    this.logLifecycle = true,
    this.logEvents = true,
    this.logTransitions = true,
    this.logChanges = true,
    this.logDrops = true,
    this.logErrors = true,
    this.printStackTraces = true,
    this.maxValueLength = 200,
  });

  /// [onCreate] / [onClose].
  final bool logLifecycle;
  final bool logEvents;

  /// Handler-caused changes, logged with their event.
  final bool logTransitions;

  /// Direct `emit()` calls made outside any handler. Changes that are also
  /// transitions are logged once, under [logTransitions].
  final bool logChanges;

  final bool logDrops;
  final bool logErrors;
  final bool printStackTraces;

  /// `toString()` output longer than this is truncated. `0` disables it.
  final int maxValueLength;

  String _fmt(Object? value) {
    final text = value == null ? 'null' : value.toString();
    if (maxValueLength <= 0 || text.length <= maxValueLength) return text;
    return '${text.substring(0, maxValueLength)}…';
  }

  /// Override to redirect output (`dart:developer`'s `log`, a file sink, a
  /// test buffer) without reimplementing the formatting.
  @protected
  void write(String message) => print(message);

  @override
  void onCreate(Cubit cubit) {
    if (!logLifecycle) return;
    write(
      '[bloc] + ${cubit.runtimeType} '
      'created (state: ${_fmt(cubit.stateNoTrack)})',
    );
  }

  @override
  void onEvent(Bloc bloc, Object event) {
    if (!logEvents) return;
    write(
      '[bloc] → ${bloc.runtimeType} '
      'event ${event.runtimeType} ${_fmt(event)}',
    );
  }

  @override
  void onTransition(Bloc bloc, Transition transition) {
    if (!logTransitions) return;
    write(
      '[bloc]   ${bloc.runtimeType} '
      '${_fmt(transition.currentState)} '
      '--${transition.event.runtimeType}--> '
      '${_fmt(transition.nextState)}',
    );
  }

  @override
  void onChange(Cubit cubit, Change change) {
    // Transitions already logged via onTransition — don't double-report.
    if (!logChanges || change is Transition) return;
    write(
      '[bloc]   ${cubit.runtimeType} '
      '${_fmt(change.currentState)} → ${_fmt(change.nextState)}',
    );
  }

  @override
  void onDrop(Bloc bloc, Object event, {required bool wasRestarted}) {
    if (!logDrops) return;
    final reason = wasRestarted ? 'restarted' : 'dropped';
    write(
      '[bloc] ✕ ${bloc.runtimeType} '
      '$reason ${event.runtimeType} ${_fmt(event)}',
    );
  }

  @override
  void onError(Cubit cubit, Object error, StackTrace stackTrace) {
    if (!logErrors) return;
    write('[bloc] ! ${cubit.runtimeType} error: $error');
    if (printStackTraces) write(stackTrace.toString());
  }

  @override
  void onClose(Cubit cubit) {
    if (!logLifecycle) return;
    write('[bloc] - ${cubit.runtimeType} closed');
  }
}

/// Debug-event observer: records every callback into the [debugEvents] log,
/// then delegates to [previous] (if any) so installing it doesn't clobber an
/// already-installed observer.
class DebugBlocObserver extends BlocObserver {
  const DebugBlocObserver([this.previous]);

  final BlocObserver? previous;

  @override
  void onCreate(Cubit cubit) {
    emitDebugEvent(kDebugCategoryBloc, 'created', '${cubit.runtimeType}');
    previous?.onCreate(cubit);
  }

  @override
  void onEvent(Bloc bloc, Object event) {
    emitDebugEvent(
      kDebugCategoryBloc,
      'event: ${bloc.runtimeType}',
      '$event',
    );
    previous?.onEvent(bloc, event);
  }

  @override
  void onTransition(Bloc bloc, Transition transition) {
    emitDebugEvent(
      kDebugCategoryBloc,
      'transition: ${bloc.runtimeType}',
      '${transition.currentState} → ${transition.nextState}',
    );
    previous?.onTransition(bloc, transition);
  }

  @override
  void onError(Cubit cubit, Object error, StackTrace stackTrace) {
    emitDebugEvent(
      kDebugCategoryBloc,
      'error: ${cubit.runtimeType}',
      '$error',
    );
    previous?.onError(cubit, error, stackTrace);
  }

  @override
  void onClose(Cubit cubit) {
    emitDebugEvent(kDebugCategoryBloc, 'closed', '${cubit.runtimeType}');
    previous?.onClose(cubit);
  }

  @override
  void onDrop(Bloc bloc, Object event, {required bool wasRestarted}) {
    emitDebugEvent(
      kDebugCategoryBloc,
      wasRestarted ? 'restarted' : 'dropped',
      '${bloc.runtimeType}: $event',
    );
    previous?.onDrop(bloc, event, wasRestarted: wasRestarted);
  }
}

/// ---------------------------------------------------------------------------
/// Emitter
/// ---------------------------------------------------------------------------

/// Handed to event handlers. Emits state, and binds to signals/streams whose
/// subscriptions are torn down when the handler completes or is cancelled.
class Emitter<S> {
  Emitter._(this._cubit, this._event);

  final Cubit<S> _cubit;

  /// The event whose handler owns this emitter, passed down to `_emit` so the
  /// resulting change can be reported as a [Transition]. Carried on the
  /// emitter rather than shared state, so concurrent handlers can't interleave
  /// attribution and it survives `await`.
  final Object? _event;

  final List<Dispose> _cancelCallbacks = [];
  bool _canceled = false;
  bool _completed = false;

  bool get isDone => _canceled || _completed || _cubit.isClosed;

  /// Untracked read of current state — safe inside handlers.
  S get state => _cubit.stateNoTrack;

  void call(S state) {
    if (isDone) return;
    _cubit._emit(state, _event);
  }

  void update(S Function(S current) fn) {
    if (isDone) return;
    _cubit._emit(fn(_cubit.stateNoTrack), _event);
  }

  /// Runs [cb] when the handler completes or is cancelled. Runs immediately
  /// if already done.
  void onCancel(Dispose cb) {
    if (_canceled || _completed) {
      cb();
      return;
    }
    _cancelCallbacks.add(cb);
  }

  /// Mirrors a signal into state for as long as the handler lives. The
  /// returned future completes on cancellation.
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

  /// Mirrors a stream into state. Completes when the stream is done or the
  /// handler is cancelled. Errors route to [onError] if given, otherwise to
  /// the cubit's [Cubit.onError].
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

  /// Normal completion tears down bindings exactly like cancellation. Without
  /// this, `onSignal`/`forEach` subscriptions would outlive their handler:
  /// `isDone` flips true but nothing calls the underlying cleanup.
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
    debugBlocs.add(this);
    BlocObserver.instance?.onCreate(this);
  }

  final Signal<S> _state;
  final StateEquals<S>? _equals;
  final List<Dispose> _cleanups = [];

  /// Keyed cache for [select], so calling it repeatedly (e.g. inside a build
  /// method) doesn't allocate a new computed node each time.
  final Map<Object, ReadonlySignal<Object?>> _selectCache = {};

  StreamController<S>? _controller;
  bool _closed = false;

  /// Tracked read — subscribes the surrounding effect/computed.
  S get state => _state.value;

  /// Shorthand for [state].
  S call() => state;

  /// Untracked read.
  S get stateNoTrack => _state.peek();

  ReadonlySignal<S> get stateSignal => _state;

  bool get isClosed => _closed;

  /// Broadcast stream of state changes, for interop with `Stream`-based code.
  /// Lazily created; prefer [stateSignal] or [listen] inside this package.
  Stream<S> get stream {
    final existing = _controller;
    if (existing != null) return existing.stream;
    final controller = StreamController<S>.broadcast();
    _controller = controller;
    listen(controller.add);
    return controller.stream;
  }

  /// Derived, memoized slice of state. Disposed with the cubit.
  ///
  /// Pass [cacheKey] to reuse one underlying [computed] across repeated calls.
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

  /// Runs an effect scoped to this cubit's lifetime.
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

  /// [event] is non-null only for emits originating in a [Bloc] handler; it
  /// travels down from [Emitter] so [_buildChange] can attribute the change.
  void _emit(S newState, [Object? event]) {
    final current = _state.peek();
    final same = _equals != null
        ? _equals(current, newState)
        : current == newState;
    if (same) return;
    final change = _buildChange(current, newState, event);
    onChange(change);
    BlocObserver.instance?.onChange(this, change);
    _state.set(newState);
  }

  /// [Bloc] overrides this to produce a [Transition] when an event is present.
  Change<S> _buildChange(S current, S next, Object? event) =>
      Change<S>(currentState: current, nextState: next);

  /// Writes state without replay recording. Restoration only
  /// — see [HydratedMixin.hydrate].
  void _setSilently(S newState) => _state.set(newState);

  @protected
  @mustCallSuper
  void onChange(Change<S> change) {}

  @protected
  @mustCallSuper
  void onError(Object error, StackTrace stackTrace) {
    BlocObserver.instance?.onError(this, error, stackTrace);
  }

  void _reportError(Object e, StackTrace st) => onError(e, st);

  /// Subscribes to state changes. Returned [Dispose] detaches early;
  /// otherwise cleanup happens at [close].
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
    _controller?.close();
    _controller = null;
    BlocObserver.instance?.onClose(this);
    debugBlocs.remove(this);
    _state.dispose();
  }
}

/// ---------------------------------------------------------------------------
/// Bloc
/// ---------------------------------------------------------------------------

/// Thrown by the default [Bloc.onEvent] when an event matches no [Bloc.on]
/// registration and [Bloc.onEvent] was not overridden.
class UnhandledEventError extends StateError {
  UnhandledEventError(this.event, this.blocType)
    : super(
        'No handler for ${event.runtimeType} in $blocType. '
        'Either register on<${event.runtimeType}>(), or override '
        'onEvent() to handle the event family with a switch.',
      );

  final Object event;
  final Type blocType;
}

class _HandlerEntry<S> {
  _HandlerEntry(this.handler, this.transformer);

  final FutureOr<void> Function(Object event, Emitter<S> emit) handler;
  final EventTransformer transformer;

  Future<void> queue = Future<void>.value();
  bool inFlight = false;
  Emitter<S>? current;

  /// Same handler and transformer, independent concurrency state.
  _HandlerEntry<S> fork() => _HandlerEntry<S>(handler, transformer);
}

/// Event-driven [Cubit] with two coexisting dispatch styles.
///
/// **Sealed family — override [onEvent]:**
///
/// ```dart
/// sealed class CounterEvent {}
/// final class Increment extends CounterEvent {}
/// final class Decrement extends CounterEvent {}
///
/// class CounterBloc extends Bloc<CounterEvent, int> {
///   CounterBloc() : super(0);
///
///   @override
///   void onEvent(CounterEvent event, Emitter<int> emit) =>
///       emit(switch (event) {
///         Increment() => state + 1,
///         Decrement() => state - 1,
///       });
/// }
/// ```
///
/// **Individual events — register [on]:**
///
/// ```dart
/// CounterBloc() : super(0) {
///   on<Increment>((e, emit) => emit(state + 1));
/// }
/// ```
///
/// The two mix: a registered [on] handler wins for its exact runtime type,
/// everything else falls through to [onEvent]. Use that to give one event its
/// own transformer while the family handler covers the rest.
abstract class Bloc<Event extends Object, S> extends Cubit<S> {
  Bloc(super.initialState, {super.name, super.equals});

  /// Exact runtime-type dispatch, registered via [on].
  final Map<Type, _HandlerEntry<S>> _handlers = {};

  /// Lazily built entry wrapping [onEvent].
  _HandlerEntry<S>? _fallback;

  /// Per-runtime-type forks of [_fallback] when [eventTransformerPerType].
  final Map<Type, _HandlerEntry<S>> _fallbackForks = {};

  /// Concurrency policy for [onEvent]. Override to change it.
  @protected
  EventTransformer get eventTransformer => EventTransformer.sequential;

  /// When true (default), each concrete event class dispatched through
  /// [onEvent] gets its own queue / in-flight flag / restartable emitter —
  /// matching what separate [on] registrations would give.
  ///
  /// Override to `false` to share one set of concurrency state across the
  /// whole family, e.g. `restartable` where any new event should cancel an
  /// in-flight sibling.
  @protected
  bool get eventTransformerPerType => true;

  /// Registers a handler for the exact type [E]. Subclasses of [E] do NOT
  /// match — they fall through to [onEvent].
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

  /// Handles every event without a dedicated [on] registration.
  ///
  /// Override with a `switch` over a sealed event hierarchy. The default
  /// implementation throws [UnhandledEventError].
  @protected
  FutureOr<void> onEvent(Event event, Emitter<S> emit) {
    throw UnhandledEventError(event, runtimeType);
  }

  _HandlerEntry<S> _resolve(Event event) {
    final exact = _handlers[event.runtimeType];
    if (exact != null) return exact;
    final fallback = _fallback ??= _HandlerEntry<S>(
      (e, emit) => onEvent(e as Event, emit),
      eventTransformer,
    );
    if (!eventTransformerPerType) return fallback;
    return _fallbackForks.putIfAbsent(event.runtimeType, fallback.fork);
  }

  /// Dispatches [event]. The returned future completes when its handler
  /// finishes (immediately, if the event was dropped).
  ///
  /// Handler errors — including [UnhandledEventError] — route to [onError]
  /// rather than being thrown from here.
  Future<void> add(Event event) {
    if (_closed) {
      throw StateError('add() called after close() on $runtimeType');
    }

    final entry = _resolve(event);

    onAdd(event);
    BlocObserver.instance?.onEvent(this, event);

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
        final emitter = Emitter<S>._(this, event);
        entry.current = emitter;
        return _run(entry, event, emitter).whenComplete(() {
          if (identical(entry.current, emitter)) entry.current = null;
        });
    }
  }

  Future<void> _invoke(_HandlerEntry<S> entry, Event event) =>
      _run(entry, event, Emitter<S>._(this, event));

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

  @override
  Change<S> _buildChange(S current, S next, Object? event) {
    if (event == null) {
      return Change<S>(currentState: current, nextState: next);
    }
    final transition = Transition<Event, S>(
      currentState: current,
      event: event as Event,
      nextState: next,
    );
    onTransition(transition);
    BlocObserver.instance?.onTransition(this, transition);
    return transition;
  }

  /// Called for every event before its handler runs. Named `onAdd` because
  /// `onEvent` is the handler.
  @protected
  @mustCallSuper
  void onAdd(Event event) {}

  @protected
  @mustCallSuper
  void onTransition(Transition<Event, S> transition) {}

  @override
  void close() {
    for (final entry in _handlers.values) {
      entry.current?._cancel();
    }
    for (final entry in _fallbackForks.values) {
      entry.current?._cancel();
    }
    _fallback?.current?._cancel();
    _handlers.clear();
    _fallbackForks.clear();
    _fallback = null;
    super.close();
  }
}

/// ---------------------------------------------------------------------------
/// Replay
/// ---------------------------------------------------------------------------

/// Undo/redo over state changes.
///
/// ```dart
/// class EditorBloc extends Bloc<EditorEvent, Doc> with ReplayMixin<Doc> {
///   EditorBloc() : super(Doc.empty()) { limit = 50; }
/// }
/// ```
///
/// Replayed emits go through the normal [Cubit.emit] path — observers and
/// persistence see them — but are not themselves recorded, so undo/redo
/// cannot recurse.
mixin ReplayMixin<S> on Cubit<S> {
  final ListQueue<Change<S>> _undoStack = ListQueue<Change<S>>();
  final ListQueue<Change<S>> _redoStack = ListQueue<Change<S>>();

  bool _replaying = false;

  /// Maximum recorded changes. `null` is unbounded; `0` disables recording.
  int? limit;

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  int get undoCount => _undoStack.length;
  int get redoCount => _redoStack.length;

  /// Return `false` to exclude a change from history — e.g. skip transient
  /// loading states so undo jumps between meaningful ones. The change may be
  /// a [Transition], so this can filter by causing event.
  bool shouldReplay(Change<S> change) => true;

  @override
  void onChange(Change<S> change) {
    if (!_replaying && shouldReplay(change)) {
      _redoStack.clear();
      _undoStack.addFirst(change);
      final max = limit;
      if (max != null) {
        while (_undoStack.length > max) {
          _undoStack.removeLast();
        }
      }
    }
    super.onChange(change);
  }

  void undo() {
    if (isClosed || !canUndo) return;
    final change = _undoStack.removeFirst();
    _redoStack.addFirst(change);
    _replay(change.currentState);
  }

  void redo() {
    if (isClosed || !canRedo) return;
    final change = _redoStack.removeFirst();
    _undoStack.addFirst(change);
    _replay(change.nextState);
  }

  void _replay(S target) {
    _replaying = true;
    try {
      emit(target);
    } finally {
      _replaying = false;
    }
  }

  void clearHistory() {
    _undoStack.clear();
    _redoStack.clear();
  }

  @override
  void close() {
    clearHistory();
    super.close();
  }
}

abstract class ReplayCubit<S> extends Cubit<S> with ReplayMixin<S> {
  ReplayCubit(super.initialState, {super.name, super.equals, int? limit}) {
    this.limit = limit;
  }
}

abstract class ReplayBloc<Event extends Object, S> extends Bloc<Event, S>
    with ReplayMixin<S> {
  ReplayBloc(super.initialState, {super.name, super.equals, int? limit}) {
    this.limit = limit;
  }
}

/// ---------------------------------------------------------------------------
/// Storage
/// ---------------------------------------------------------------------------

/// Thrown when a [HydratedMixin] hydrates with no [HydratedStorage.instance].
class HydratedStorageNotFound implements Exception {
  const HydratedStorageNotFound();

  @override
  String toString() =>
      'HydratedStorage.instance was not set. Assign one before constructing '
      'any HydratedCubit/HydratedBloc, e.g.\n'
      '  HydratedStorage.instance = '
      'await HydratedJsonFileStorage.build(path: ...);';
}

/// Key/value store backing [HydratedMixin].
///
/// [read] is synchronous because hydration runs in a constructor, so
/// implementations keep the store in memory and persist asynchronously.
abstract interface class HydratedStorage {
  /// Global store used by [HydratedCubit] and [HydratedBloc].
  static HydratedStorage? instance;

  /// Decoded value for [key], or `null` if absent.
  Object? read(String key);

  Future<void> write(String key, Object? value);

  Future<void> delete(String key);

  /// Removes every key.
  Future<void> clear();

  /// Flushes pending writes and releases resources.
  Future<void> close();
}

/// Non-persistent store. For tests, previews, and headless runs.
class InMemoryHydratedStorage implements HydratedStorage {
  InMemoryHydratedStorage([Map<String, Object?>? seed]) : _cache = {...?seed};

  final Map<String, Object?> _cache;

  /// Snapshot of the store, for assertions in tests.
  @visibleForTesting
  Map<String, Object?> get entries => Map.unmodifiable(_cache);

  @override
  Object? read(String key) => _cache[key];

  @override
  Future<void> write(String key, Object? value) async => _cache[key] = value;

  @override
  Future<void> delete(String key) async => _cache.remove(key);

  @override
  Future<void> clear() async => _cache.clear();

  @override
  Future<void> close() async {}
}

/// File-backed store: one JSON document holding every key.
///
/// [build] loads the document into memory; mutations write it back atomically
/// (temp file + rename). Writes coalesce, so a burst of emits produces one
/// flush rather than one per emit.
///
/// Uses `dart:io` — unavailable on web; use [InMemoryHydratedStorage] or your
/// own implementation there.
class HydratedJsonFileStorage implements HydratedStorage {
  HydratedJsonFileStorage._(this._file, this._cache);

  final File _file;
  final Map<String, Object?> _cache;

  Future<void>? _inFlight;
  bool _dirty = false;
  bool _closed = false;

  /// Loads (or creates) the JSON document at [path].
  ///
  /// A corrupt file is moved aside with a `.corrupt` suffix and the store
  /// starts empty rather than throwing — a bad write from a previous run
  /// shouldn't brick startup.
  static Future<HydratedJsonFileStorage> build({required String path}) async {
    final file = File(path);
    var cache = <String, Object?>{};

    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            cache = decoded.map((k, v) => MapEntry(k.toString(), v));
          }
        }
      } catch (_) {
        try {
          await file.rename(
            '$path.corrupt.${DateTime.now().millisecondsSinceEpoch}',
          );
        } catch (_) {
          // Nothing further to do — proceed with an empty store.
        }
      }
    } else {
      await file.parent.create(recursive: true);
    }

    return HydratedJsonFileStorage._(file, cache);
  }

  @override
  Object? read(String key) => _cache[key];

  @override
  Future<void> write(String key, Object? value) {
    _cache[key] = value;
    return _flush();
  }

  @override
  Future<void> delete(String key) {
    if (!_cache.containsKey(key)) return Future<void>.value();
    _cache.remove(key);
    return _flush();
  }

  @override
  Future<void> clear() {
    if (_cache.isEmpty) return Future<void>.value();
    _cache.clear();
    return _flush();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _inFlight;
  }

  /// Coalescing flush: concurrent callers join the in-flight write, which
  /// loops until no further mutation arrived mid-write.
  Future<void> _flush() {
    if (_closed) return Future<void>.value();
    _dirty = true;
    return _inFlight ??= Future<void>(() async {
      try {
        while (_dirty) {
          _dirty = false;
          final snapshot = jsonEncode(_cache);
          final tmp = File('${_file.path}.tmp');
          await tmp.writeAsString(snapshot, flush: true);
          await tmp.rename(_file.path);
        }
      } finally {
        _inFlight = null;
      }
    });
  }
}

/// ---------------------------------------------------------------------------
/// Hydrated
/// ---------------------------------------------------------------------------

/// Persists state to [HydratedStorage.instance] on every change and restores
/// it on construction.
///
/// Implement [toJson]/[fromJson] and call [hydrate] from the constructor body,
/// or extend [HydratedCubit]/[HydratedBloc], which do it for you. Returning
/// `null` from either skips persistence/restoration for that state.
mixin HydratedMixin<S> on Cubit<S> {
  /// Restores persisted state, then writes the current state back so the
  /// store always holds a value.
  ///
  /// Must run after the subclass's own fields are initialized — hence the
  /// constructor *body*. Restoration failures route to [onError] and leave
  /// the initial state in place: a schema change shouldn't block startup.
  @protected
  void hydrate() {
    final storage = HydratedStorage.instance;
    if (storage == null) throw const HydratedStorageNotFound();
    try {
      final stored = storage.read(storageToken);
      if (stored is Map) {
        final restored = fromJson(
          stored.map((k, v) => MapEntry(k.toString(), v)),
        );
        if (restored != null) _setSilently(restored);
      }
    } catch (e, st) {
      onError(e, st);
    }
    _persist(stateNoTrack);
  }

  /// Distinguishes instances of the same type (e.g. one cubit per patient).
  /// Empty by default — one slot per type.
  String get id => '';

  String get storagePrefix => runtimeType.toString();

  String get storageToken => '$storagePrefix$id';

  /// Return `null` to skip restoring; the initial state is kept.
  S? fromJson(Map<String, dynamic> json);

  /// Return `null` to skip persisting this state.
  Map<String, dynamic>? toJson(S state);

  /// Removes this instance's persisted state. Does not change current state.
  Future<void> clearStorage() async {
    final storage = HydratedStorage.instance;
    if (storage == null) return;
    try {
      await storage.delete(storageToken);
    } catch (e, st) {
      onError(e, st);
    }
  }

  @override
  void onChange(Change<S> change) {
    super.onChange(change);
    _persist(change.nextState);
  }

  void _persist(S state) {
    final storage = HydratedStorage.instance;
    if (storage == null) return;
    try {
      final json = toJson(state);
      if (json == null) return;
      storage.write(storageToken, json).catchError((Object e, StackTrace st) {
        if (!isClosed) onError(e, st);
      });
    } catch (e, st) {
      onError(e, st);
    }
  }
}

abstract class HydratedCubit<S> extends Cubit<S> with HydratedMixin<S> {
  HydratedCubit(super.initialState, {super.name, super.equals}) {
    hydrate();
  }
}

abstract class HydratedBloc<Event extends Object, S> extends Bloc<Event, S>
    with HydratedMixin<S> {
  HydratedBloc(super.initialState, {super.name, super.equals}) {
    hydrate();
  }
}
