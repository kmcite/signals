# signals — API Reference

A dependency-free Flutter reactive/state-management package. Built from scratch (no `signals_flutter`, no `flutter_bloc`, no `riverpod` dependency) — one core reactive engine (`Signal`/`Computed`/`effect`) with several parallel-API modules layered on top: bloc-style, redux-style, riverpod-style DI, router, timers, and widget-tree scoping.

Barrel file: `lib/signals.dart` exports everything below.

---

## 1. Reactive core (`lib/core/core.dart`, `lib/core/signals.dart`)

```dart
abstract class ReadonlySignal<T> {
  T get value;
  T peek();                              // untracked read
  bool get disposed;
  Dispose subscribe(void Function(T value) listener);
}
typedef Dispose = void Function();
```

### `Signal<T>` — mutable, trackable cell
```dart
class Signal<T> implements ReadonlySignal<T> {
  Signal(T initial, {String? name, bool transient = false});
  T get value; set value(T next);        // tracked read / write
  T call();                              // shorthand for value (tracked read)
  T peek();                              // untracked read
  bool set(T next, {bool Function(T, T)? equals});  // returns whether it changed
  Dispose subscribe(void Function(T value) listener);
  void dispose();
  bool get disposed;
}
Signal<T> signal<T>(T value, {String? name});
```
- `transient: true` → auto-disposes once the last subscriber unsubscribes (but only after it has had ≥1 subscriber).
- `equals` on `set()` overrides the default `==` change check.

### `Computed<T>` — derived, memoized, eager
```dart
class Computed<T> implements ReadonlySignal<T> {
  Computed(T Function() compute, {String? name});
  T get value; T call(); T peek();
  Dispose subscribe(...);
  void dispose();
}
Computed<T> computed<T>(T Function() compute, {String? name});
```
Recomputes eagerly (via an internal `effect`) whenever a dependency changes — not lazily pulled.

### `ListSignal<E>` — trackable mutable list (copy-on-write)
```dart
class ListSignal<E> implements ReadonlySignal<List<E>> {
  ListSignal(Iterable<E> initial, {String? name});
  List<E> get value; List<E> peek();
  int get length; bool get isEmpty; bool get isNotEmpty;
  E operator [](int index);
  void operator []=(int index, E element);
  void add(E element);
  void removeAt(int index);
  void clear();
  void dispose();
}
ListSignal<E> listSignal<E>(Iterable<E> initial, {String? name});
```
Each mutation copies into a fresh list and notifies once.

### Effects, tracking, batching
```dart
Dispose effect(void Function() fn);      // runs now, reruns on dependency change
T untracked<T>(T Function() fn);         // reads inside fn track nothing
bool get isTracking;                     // true inside a running effect, outside untracked()
T batch<T>(T Function() fn);             // coalesces effect reruns until fn returns
```

### `InjectedTransition` & `StateTransformer<T>`
```dart
enum InjectedTransition { derive, write, reset }

typedef StateTransformer<T> = T Function(T current, T next, InjectedTransition kind);
```
Return `next` to accept, a modified value to rewrite, or `current` to veto. `kind` says which write path produced the transition. Used by `Injected`.

---

## 2. `Injected<T>` (`lib/injected/injected.dart`)

A cell driven by a tracked `creator` callback, but also directly mutable. Two write paths: **derive** (automatic re-run of `creator` when a dependency changes) and **override** (manual write; sticks until the next successful derive). A failed derive holds the last good value and reports via `onError`/`lastError`. Every transition passes through the optional transformer.

```dart
class Injected<T> {
  Injected(
    T Function() creator, {
    T? initialState,
    void Function(T value)? reaction,
    StateTransformer<T>? transformer,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? name,
  });

  String? get name;
  bool get disposed;
  bool get isOverridden;                 // true if current value came from a manual write
  Object? get lastError;                 // error of the most recent failed derive, or null

  T get value; set value(T next);
  T get state; set state(T next);        // alias for value
  T call([T Function(T current)? applier]);
  void set(T next);                      // method form of `value =`
  void override(T next);                 // explicit-override alias for set()
  void update(T Function(T current) updater);
  T peek();
  void reset();                          // discards manual write, resyncs with creator
  Dispose subscribe(void Function(T value) listener);
  void dispose();                        // also disposes the inner signal
}
```

Also exposed via `RM` static factory (`lib/signals.dart`):
```dart
abstract class RM {
  static Injected<T> inject<T>(T Function() creator, {T? initialState, void Function(T)? effect, StateTransformer<T>? transformer, String? name});
  static InjectedAsync<T> injectFuture<T>(Future<T> Function() creator, {T? initialState, bool autoStart = true, void Function(T)? onData, void Function(Object, StackTrace)? onError, String? name});
  static InjectedAsync<T> injectStream<T>(Stream<T> Function() creator, {...same...});
}
```

---

## 3. Async state (`lib/injected/async_state.dart`, `async_injected.dart`)

### `AsyncState<T>` — sealed
```dart
sealed class AsyncState<T> {
  const factory AsyncState.initial([T? data]) = AsyncInitial<T>;
  const factory AsyncState.loading([T? previousData]) = AsyncLoading<T>;
  const factory AsyncState.data(T value) = AsyncData<T>;
  const factory AsyncState.error(Object error, StackTrace stackTrace, [T? previousData]) = AsyncError<T>;

  bool get isInitial; bool get isLoading; bool get hasData; bool get hasError;
  T? get data; Object? get error; StackTrace? get stackTrace;
  T get requireData;                      // throws StateError if none

  R when<R>({required R Function(T) data, required R Function() loading, required R Function(Object, StackTrace) error, R Function()? initial});
  R maybeWhen<R>({R Function(T)? data, R Function()? loading, R Function(Object, StackTrace)? error, R Function()? initial, required R Function() orElse});
  R map<R>({required R Function(AsyncData<T>) data, required R Function(AsyncLoading<T>) loading, required R Function(AsyncError<T>) error, required R Function(AsyncInitial<T>) initial});
  R maybeMap<R>({...same shape as map, with orElse});
}
```
Concrete: `AsyncInitial<T>`, `AsyncLoading<T>` (has `previousData`), `AsyncData<T>` (has `value`), `AsyncError<T>` (has `error`, `stackTrace`, `previousData`).

### `InjectedAsync<T>` — reactive Future/Stream wrapper
```dart
class InjectedAsync<T> implements ReadonlySignal<AsyncState<T>> {
  InjectedAsync.future(Future<T> Function() creator, {T? initialState, bool autoStart = true, void Function(T)? onData, void Function(Object, StackTrace)? onError, String? name});
  InjectedAsync.stream(Stream<T> Function() creator, {...same...});

  AsyncState<T> get value; AsyncState<T> get state; AsyncState<T> call(); AsyncState<T> peek();
  T? get data; bool get isInitial; bool get isLoading; bool get hasData; bool get hasError;
  Object? get error; StackTrace? get stackTrace; T get requireData;

  Future<T?> refresh();                  // re-run future / re-subscribe stream
  Future<T?> retry();                    // alias for refresh
  void mutate(T nextData);               // optimistic override -> AsyncData
  void setError(Object error, [StackTrace? st]);
  void reset();                          // back to AsyncInitial

  R when<R>({...});  R maybeWhen<R>({...});
  Dispose subscribe(void Function(AsyncState<T>) listener);
  void dispose();
}

InjectedAsync<T> injectedFuture<T>(Future<T> Function() creator, {...});
InjectedAsync<T> injectedStream<T>(Stream<T> Function() creator, {...});
```
Re-executes automatically when a signal read inside `creator` changes (tracked, via internal `effect`). Race-condition-safe via epoch tokens: out-of-order completions are dropped.

---

## 4. Flutter widget binding (`lib/signal_consumer/signal_consumer.dart`)

```dart
abstract class SignalConsumer extends StatelessWidget {
  const SignalConsumer({Key? key});
  String get debugName;
  void init(BuildContext context) {}      // once per element, before first build
  void dispose(BuildContext context) {}   // once per element, at unmount
  Widget build(BuildContext context);     // signals read here are auto-tracked

  T local<T>(BuildContext context, Object key, T Function() create);
  // per-element storage that survives the widget instance being rebuilt
}

class Watch extends SignalConsumer {
  const Watch(WidgetBuilder builder, {Key? key});
}

extension WatchExtension<T> on ReadonlySignal<T> {
  T watch(BuildContext context);          // tracked read; asserts if used outside a tracked build
}
```
Custom `Element` does `markNeedsBuild()` directly on dependency change — no `StatefulWidget`/`setState` in between.

---

## 5. Bloc / Cubit (`lib/bloc_signal/bloc_signal.dart`)

```dart
abstract class BlocObserver {
  static BlocObserver? instance;
  void onCreate(Cubit cubit) {}
  void onEvent(Bloc bloc, Object? event) {}
  void onChange(Cubit cubit, Object? current, Object? next) {}
  void onError(Cubit cubit, Object error, StackTrace stackTrace) {}
  void onClose(Cubit cubit) {}
}

class Emitter<S> {
  bool get isDone;
  S get state;                            // untracked
  void call(S state);
  void update(S Function(S current) fn);
  void onCancel(Dispose cb);
  Future<void> onSignal<T>(ReadonlySignal<T> source, {required S Function(T) onData, bool fireImmediately = false});
  Future<void> forEach<T>(Stream<T> stream, {required S Function(T) onData, S Function(Object, StackTrace)? onError});
}

abstract class Cubit<S> {
  Cubit(S initialState, {String? name});
  S get state;                            // tracked
  S get stateNoTrack;                     // untracked
  ReadonlySignal<S> get stateSignal;
  bool get isClosed;

  ReadonlySignal<R> select<R>(R Function(S state) selector, {String? name});
  Dispose watchEffect(void Function() fn);

  @protected void emit(S newState);
  @protected void onChange(S current, S next) {}
  @protected void onError(Object error, StackTrace stackTrace) {}

  Dispose listen(void Function(S state) onData, {bool fireImmediately = false});
  void close();
}

typedef EventHandler<E, S> = FutureOr<void> Function(E event, Emitter<S> emit);
enum EventTransformer { sequential, concurrent, droppable, restartable }

abstract class Bloc<Event extends Object, S> extends Cubit<S> {
  Bloc(S initialState, {String? name});
  @protected void on<E extends Event>(EventHandler<E, S> handler, {EventTransformer transformer = EventTransformer.sequential});
  Future<void> add(Event event);
  @protected void onEvent(Event event) {}
  void close();
}
```

---

## 6. Redux (`lib/redux/redux.dart`)

```dart
typedef Reducer<S, A> = S Function(S state, A action);
typedef Dispatch<A> = FutureOr<void> Function(A action);
typedef Middleware<S, A> = FutureOr<void> Function(StoreRef<S, A> store, A action, Dispatch<A> next);

abstract interface class StoreRef<S, A> implements ReadonlySignal<S> {
  S get state;                            // untracked peek
  FutureOr<void> dispatch(A action);
  bool get isDisposed;
}

abstract interface class AsyncAction<S, A> {
  Future<void> run(StoreRef<S, A> store);
}

class ReduxStore<S, A> extends Signal<S> implements StoreRef<S, A> {
  ReduxStore(S initialState, Reducer<S, A> reducer, {List<Middleware<S, A>> middleware = const [], String? name, bool transient = false});
  S get state;
  FutureOr<void> dispatch(A action);
  ReadonlySignal<T> select<T>(T Function(S) fn);
  void dispose();
  // value setter / set() are sealed — throw StateError; mutate only via dispatch()
}

Middleware<S, A> asyncMiddleware<S, A>();  // routes AsyncAction through .run(), else calls next
Middleware<S, A> logger<S, A>({String tag = 'store'});
Middleware<S, A> guard<S, A>(A Function(Object error, StackTrace st) onError);
```

---

## 7. Riverpod-style DI (`lib/riverpod/riverpod.dart`)

```dart
typedef ProviderFactory<T> = T Function(BuildContext context);

final class Provider<T> {
  Provider(ProviderFactory<T> factory, {String? name});
  T call(BuildContext context);           // resolves via nearest ProviderContainer
  Override overrideWith(T value);
}
Provider<T> provider<T>(ProviderFactory<T> f, {String? name});

final class Override {}                   // Provider + value, produced by overrideWith

final class ProviderContainer {
  ProviderContainer? get parent;
  static ProviderContainer of(BuildContext context);
  void disposeAll();                      // disposes cached ChangeNotifiers, clears cache
}

class ProviderScope extends StatefulWidget {
  const ProviderScope({Key? key, required Widget child, List<Override> overrides = const []});
}
```
Container caching: nested scopes reuse an ancestor's cached instance for a given `Provider` before creating their own; `overrides` let a scope substitute a value.

---

## 8. Router (`lib/router/router.dart`)

```dart
abstract class AppRoute { const AppRoute(); }
typedef RouteGuard<R> = FutureOr<R?> Function(R current, R proposed);

class SignalRouter<R> implements RouterConfig<List<R>> {
  SignalRouter({
    required R initialRoute,
    required Widget Function(R route) builder,
    String Function(R route)? urlFor,       // maps route -> URL for browser address bar (web); no deep-link parsing
    bool useCupertinoPage = false,
    List<RouteGuard<R>> guards = const [],
    BackButtonDispatcher? backButtonDispatcher,
  });

  List<R> get stack; R get current; bool get canPop;

  Future<T?> push<T extends Object?>(R route);
  Future<void> pop<T extends Object?>([T? result]);
  Future<void> replaceTop(R route);
  Future<void> replaceAll(R route);
  void dispose();
}

typedef ShellBuilder = Widget Function(BuildContext context, int activeBranch, Widget branchContent, void Function(int branch) switchBranch);

class BranchedShell extends SignalConsumer {
  BranchedShell({Key? key, required List<SignalRouter> routers, required ShellBuilder builder});
}
```
`guards` run (in order) before every push/replace transition; any guard returning `null` cancels it. `BranchedShell` composes multiple `SignalRouter`s into bottom-nav-style branches, each owning its own back-button priority via `ChildBackButtonDispatcher`.

---

## 9. Timers (`lib/timers/timer_signals.dart`)

```dart
abstract interface class TimerSignal {
  bool get isRunning;
  void start(); void stop(); void reset();
}

abstract class PeriodicTimerSignal<T> extends Signal<T> implements TimerSignal {
  PeriodicTimerSignal(T initialValue, {required Duration period, String? name, bool autoStart = true});
}

final class PeriodicSignal<T> extends PeriodicTimerSignal<T> {
  PeriodicSignal({required T Function(int tick) builder, required Duration period, String? name, bool autoStart = true});
  int tick;
}

final class ClockSignal extends PeriodicTimerSignal<DateTime> {
  ClockSignal({Duration period = const Duration(seconds: 1), String? name, bool autoStart = true});
}

final class CountdownSignal extends PeriodicTimerSignal<Duration> {
  CountdownSignal(Duration duration, {Duration period = const Duration(seconds: 1), String? name, bool autoStart = true});
  bool get isFinished;
}

final class StopwatchSignal extends PeriodicTimerSignal<Duration> {
  StopwatchSignal({Duration period = const Duration(milliseconds: 100), String? name, bool autoStart = false});
}

final class HeartbeatSignal extends PeriodicTimerSignal<bool> {
  HeartbeatSignal({Duration period = const Duration(seconds: 1), String? name, bool autoStart = true});
}
```
Top-level factories (`lib/signals.dart`): `periodicSignal`, `clockSignal`, `countdownSignal`, `stopwatchSignal`, `heartbeatSignal` — same params, non-constructor form.

---

## 10. Tree scoping (`lib/tree_scoping/tree_scoping.dart`)

Widget-subtree-scoped `Injected` instances via `InheritedWidget`.

```dart
class TreeScoping<T> {
  TreeScoping(T Function() create, {String? name});           // has global fallback
  TreeScoping.global(T Function() create, {String? name});    // same, explicit
  TreeScoping.scoped({String? name});                         // no global; must be provided via .inherited()
  TreeScoping.overrideOnly({String? name});                   // alias for .scoped
  TreeScoping.fromInjected(Injected<T> injected, {String? name});

  bool get hasGlobal;
  Injected<T> get global;                 // throws StateError if !hasGlobal

  Widget inherited({
    Key? key,
    FutureOr<T> Function()? stateOverride,
    Injected<T> Function()? injectedOverride,
    Widget Function(BuildContext)? builder,
    Widget? child,
    WidgetBuilder? loading,
    Widget Function(BuildContext, Object error, StackTrace)? error,
  });

  Injected<T> of(BuildContext context, {bool global = false});
  Injected<T>? maybeOf(BuildContext context, {bool global = false});
  T call(BuildContext context, {bool global = false});   // tracked read
  T read(BuildContext context, {bool global = false});   // untracked read
  T peek(BuildContext context, {bool global = false});   // alias for read
  void set(BuildContext context, T next, {bool global = false});
  void update(BuildContext context, T Function(T current) updater, {bool global = false});
}

TreeScoping<T> treeScoping<T>(T Function() create, {String? name});
TreeScoping<T> scopedTreeScoping<T>({String? name});

extension TreeScopingContextExtension on BuildContext {
  T watch<T>(TreeScoping<T> token);       // tracked
  T read<T>(TreeScoping<T> token);        // untracked
  Injected<T> injected<T>(TreeScoping<T> token);
}

extension InjectedTreeScopingExtension<T> on Injected<T> {
  Widget inherited({Key? key, FutureOr<T> Function()? stateOverride, Widget Function(BuildContext)? builder, Widget? child, WidgetBuilder? loading, Widget Function(BuildContext, Object, StackTrace)? error});
}
```

---

## 11. Observability (`lib/observer/system_observer.dart`)

Single global observer hooking every module.

```dart
abstract class SystemObserver {
  static SystemObserver? instance;        // defaults to LoggingSystemObserver; set null to disable

  // Reactive core
  void onSignalCreate(Signal signal, Object? initialValue) {}
  void onSignalUpdate(Signal signal, Object? previousValue, Object? newValue) {}
  void onSignalDispose(Signal signal) {}
  void onComputedCreate/onComputedUpdate/onComputedDispose(...);
  void onListSignalUpdate(ListSignal listSignal, String operation, Object? details) {}
  void onBatchStart() {}  void onBatchEnd() {}

  // Injected & Async
  void onInjectedCreate/onInjectedUpdate/onInjectedError/onInjectedDispose(...);
  void onAsyncCreate/onAsyncUpdate/onAsyncError/onAsyncDispose(...);

  // Tree scoping
  void onTreeScopeCreate/onTreeScopeOverride/onTreeScopeDispose(...);

  // Bloc/Cubit
  void onBlocCreate/onBlocEvent/onBlocChange/onBlocError/onBlocClose(...);

  // Redux
  void onReduxInit/onReduxAction/onReduxError/onReduxDispose(...);

  // Router
  void onRoutePush/onRoutePop/onRouteReplace(...);

  // Timers
  void onTimerStart/onTimerTick/onTimerStop/onTimerReset(...);

  // SignalConsumer widgets
  void onWidgetInit/onWidgetRebuild/onWidgetDispose(...);

  // Riverpod DI
  void onProviderCreate(Provider provider, Object? value) {}
  void onProviderDispose(ProviderContainer container) {}

  // General
  void onError(Object error, StackTrace stackTrace, {Object? source}) {}
  void onLog(String message, {String? tag, Object? error, StackTrace? stackTrace}) {}
}

class LoggingSystemObserver extends SystemObserver {
  const LoggingSystemObserver({
    bool logSignals = true, bool logInjected = true, bool logTreeScope = true,
    bool logBloc = true, bool logRedux = true, bool logRouter = true,
    bool logTimers = false, bool logWidgets = false, bool logProviders = true,
    void Function(String message)? logger,
  });
}
```
Note: `BlocObserver` (§5) is a **separate** observer specific to Bloc/Cubit, independent of `SystemObserver`.

---

## 12. Top-level extras (`lib/signals.dart`)

```dart
extension BoolSignalExtension on Signal<bool> { void toggle(); }
extension BoolNullableSignalExtension on Signal<bool?> { void toggle(); }  // null -> true -> false -> null

const kSpacing = 8.0;

Signal<T?> nullSignal<T>({String? name});
Signal<DateTime> dateSignal([DateTime? initial, String? name]);
```

---

## Module dependency shape

```
core/core.dart / core/signals.dart (Signal, Computed, effect, batch, NodeMixin)
        ├── injected/injected.dart                     (Injected, StateTransformer)
        ├── injected/async_injected.dart / async_state.dart   (InjectedAsync, AsyncState)
        ├── signal_consumer/signal_consumer.dart     (SignalConsumer, Watch, .watch())
        │       ├── tree_scoping/tree_scoping.dart
        │       └── router/router.dart
        ├── bloc/bloc.dart
        ├── redux/redux.dart
        └── timers/timer_signals.dart
riverpod/riverpod.dart                                 (standalone; own DI, not Injected-based)
collections/collections.dart                           (ListSignal, SetSignal, MapSignal)
```

All modules are built on the single `core/` `Signal`/`effect` primitive — there is no external reactive dependency (no `signals_flutter`, no `flutter_bloc`, no `flutter_riverpod`).
