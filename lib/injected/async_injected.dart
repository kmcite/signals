import 'dart:async';

import '../core/signals.dart';
import '../core/debug_events.dart';
import 'async_state.dart';

/// Every [InjectedAsync] created and not yet [InjectedAsync.dispose]d.
final debugInjectedAsync = <InjectedAsync<dynamic>>{};

enum AsyncSourceType { future, stream }

/// An asynchronous reactive primitive that manages and auto-tracks [Future] or
/// [Stream] factories.
///
/// Features:
/// - Reactive dependency auto-tracking: re-executes whenever signals read inside [creator] change.
/// - Out-of-order race condition protection via epoch tokens.
/// - Full lifecycle management: [AsyncInitial], [AsyncLoading], [AsyncData], [AsyncError].
/// - Refresh, retry, optimistic mutation, and manual overrides.
/// - Native integration with [SignalConsumer] and [effect].
class InjectedAsync<T> implements ReadonlySignal<AsyncState<T>> {
  /// Creates an [InjectedAsync] backed by a [Future] factory.
  InjectedAsync.future(
    Future<T> Function() creator, {
    T? initialState,
    bool autoStart = true,
    void Function(T data)? onData,
    void Function(Object error, StackTrace stackTrace)? onError,
    this.name,
  }) : _futureCreator = creator,
       _streamCreator = null,
       _sourceType = AsyncSourceType.future,
       _initialData = initialState,
       _onData = onData,
       _onError = onError {
    _init(autoStart);
  }

  /// Creates an [InjectedAsync] backed by a [Stream] factory.
  InjectedAsync.stream(
    Stream<T> Function() creator, {
    T? initialState,
    bool autoStart = true,
    void Function(T data)? onData,
    void Function(Object error, StackTrace stackTrace)? onError,
    this.name,
  }) : _futureCreator = null,
       _streamCreator = creator,
       _sourceType = AsyncSourceType.stream,
       _initialData = initialState,
       _onData = onData,
       _onError = onError {
    _init(autoStart);
  }

  final Future<T> Function()? _futureCreator;
  final Stream<T> Function()? _streamCreator;
  final AsyncSourceType _sourceType;
  final T? _initialData;
  final void Function(T data)? _onData;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final String? name;

  late final Signal<AsyncState<T>> _storage;
  Dispose? _dependencyEffect;
  StreamSubscription<T>? _streamSubscription;
  int _epoch = 0;
  bool _disposed = false;

  void _init(bool autoStart) {
    debugInjectedAsync.add(this);
    _storage = Signal<AsyncState<T>>(
      AsyncState<T>.initial(_initialData),
      name: name != null ? '$name.state' : 'InjectedAsync<$T>',
    );

    if (autoStart) {
      _startTracking();
    }
  }

  void _startTracking() {
    _dependencyEffect?.call();
    _dependencyEffect = effect(() {
      _execute();
    });
  }

  /// Current async state (tracked read). Subscribes enclosing reactive contexts.
  @override
  AsyncState<T> get value => _storage.value;

  /// Shorthand for [value].
  AsyncState<T> get state => value;

  /// Shorthand for [value] (callable instance).
  AsyncState<T> call() => value;

  /// Reads current state without tracking.
  @override
  AsyncState<T> peek() => _storage.peek();

  /// Whether this instance is disposed.
  @override
  bool get disposed => _disposed;

  /// Current data value if available (or null).
  T? get data => state.data;

  /// Whether state is [AsyncInitial].
  bool get isInitial => state.isInitial;

  /// Whether state is [AsyncLoading].
  bool get isLoading => state.isLoading;

  /// Whether data is available.
  bool get hasData => state.hasData;

  /// Whether an error occurred.
  bool get hasError => state.hasError;

  /// The error object if in error state (or null).
  Object? get error => state.error;

  /// The stack trace if in error state (or null).
  StackTrace? get stackTrace => state.stackTrace;

  /// Returns data or throws [StateError].
  T get requireData => state.requireData;

  /// Re-executes the future or re-subscribes to the stream.
  Future<T?> refresh() async {
    if (_disposed) return null;
    emitDebugEvent(kDebugCategoryInjected, '${name ?? 'injectedAsync'} refresh');
    return _execute();
  }

  /// Alias for [refresh].
  Future<T?> retry() => refresh();

  /// Optimistically updates or overrides the current state with [nextData].
  void mutate(T nextData) {
    if (_disposed) return;
    _setState(AsyncState<T>.data(nextData));
  }

  /// Manually sets the error state.
  void setError(Object error, [StackTrace? stackTrace]) {
    if (_disposed) return;
    final st = stackTrace ?? StackTrace.current;
    _setState(AsyncState<T>.error(error, st, peek().data));
  }

  /// Resets state back to [AsyncInitial] or re-evaluates.
  void reset() {
    if (_disposed) return;
    _epoch++;
    _streamSubscription?.cancel();
    _streamSubscription = null;
    _setState(AsyncState<T>.initial(_initialData));
    emitDebugEvent(kDebugCategoryInjected, '${name ?? 'injectedAsync'} reset');
  }

  Future<T?> _execute() async {
    final currentEpoch = ++_epoch;
    final previousData = peek().data;

    _setState(AsyncState<T>.loading(previousData));

    if (_sourceType == AsyncSourceType.future) {
      try {
        final future = _futureCreator!();
        final result = await future;
        if (_disposed || currentEpoch != _epoch) return null;

        _setState(AsyncState<T>.data(result));
        emitDebugEvent(
          kDebugCategoryInjected,
          '${name ?? 'injectedAsync'} data',
          '$result',
        );
        _onData?.call(result);
        return result;
      } catch (e, s) {
        if (_disposed || currentEpoch != _epoch) return null;

        _setState(AsyncState<T>.error(e, s, previousData));
        emitDebugEvent(
          kDebugCategoryInjected,
          '${name ?? 'injectedAsync'} error',
          '$e\n$s',
        );
        _onError?.call(e, s);
        return null;
      }
    } else {
      try {
        await _streamSubscription?.cancel();
        if (_disposed || currentEpoch != _epoch) return null;

        final stream = _streamCreator!();
        _streamSubscription = stream.listen(
          (data) {
            if (_disposed || currentEpoch != _epoch) return;
            _setState(AsyncState<T>.data(data));
            emitDebugEvent(
              kDebugCategoryInjected,
              '${name ?? 'injectedAsync'} data',
              '$data',
            );
            _onData?.call(data);
          },
          onError: (Object e, StackTrace s) {
            if (_disposed || currentEpoch != _epoch) return;
            _setState(AsyncState<T>.error(e, s, peek().data));
            emitDebugEvent(
              kDebugCategoryInjected,
              '${name ?? 'injectedAsync'} error',
              '$e\n$s',
            );
            _onError?.call(e, s);
          },
        );
        return null;
      } catch (e, s) {
        if (_disposed || currentEpoch != _epoch) return null;
        _setState(AsyncState<T>.error(e, s, previousData));
        emitDebugEvent(
          kDebugCategoryInjected,
          '${name ?? 'injectedAsync'} error',
          '$e\n$s',
        );
        _onError?.call(e, s);
        return null;
      }
    }
  }

  void _setState(AsyncState<T> next) {
    _storage.set(next);
  }

  /// Pattern-matches over the current state.
  R when<R>({
    required R Function(T data) data,
    required R Function() loading,
    required R Function(Object error, StackTrace stackTrace) error,
    R Function()? initial,
  }) => state.when(
    data: data,
    loading: loading,
    error: error,
    initial: initial,
  );

  /// Pattern-matches over the current state with an [orElse] fallback.
  R maybeWhen<R>({
    R Function(T data)? data,
    R Function()? loading,
    R Function(Object error, StackTrace stackTrace)? error,
    R Function()? initial,
    required R Function() orElse,
  }) => state.maybeWhen(
    data: data,
    loading: loading,
    error: error,
    initial: initial,
    orElse: orElse,
  );

  @override
  Dispose subscribe(void Function(AsyncState<T> value) listener) {
    return _storage.subscribe(listener);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    debugInjectedAsync.remove(this);
    _epoch++;
    _dependencyEffect?.call();
    _dependencyEffect = null;
    _streamSubscription?.cancel();
    _streamSubscription = null;
    _storage.dispose();
  }

  @override
  String toString() => 'InjectedAsync<$T>(${name ?? '-'}: ${peek()})';
}

/// Creates an [InjectedAsync] backed by a [Future] factory.
InjectedAsync<T> injectedFuture<T>(
  Future<T> Function() creator, {
  T? initialState,
  bool autoStart = true,
  void Function(T data)? onData,
  void Function(Object error, StackTrace stackTrace)? onError,
  String? name,
}) {
  return InjectedAsync<T>.future(
    creator,
    initialState: initialState,
    autoStart: autoStart,
    onData: onData,
    onError: onError,
    name: name,
  );
}

/// Creates an [InjectedAsync] backed by a [Stream] factory.
InjectedAsync<T> injectedStream<T>(
  Stream<T> Function() creator, {
  T? initialState,
  bool autoStart = true,
  void Function(T data)? onData,
  void Function(Object error, StackTrace stackTrace)? onError,
  String? name,
}) {
  return InjectedAsync<T>.stream(
    creator,
    initialState: initialState,
    autoStart: autoStart,
    onData: onData,
    onError: onError,
    name: name,
  );
}
