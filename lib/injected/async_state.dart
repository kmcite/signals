import 'package:meta/meta.dart';

/// Represents the state of an asynchronous operation ([Future] or [Stream]).
///
/// Sealed class with four concrete states:
/// - [AsyncInitial]: The operation has not started or is in its initial state.
/// - [AsyncLoading]: The operation is currently running / waiting for data.
/// - [AsyncData]: The operation completed successfully with a [value].
/// - [AsyncError]: The operation failed with an [error] and [stackTrace].
@sealed
abstract class AsyncState<T> {
  const AsyncState();

  /// Creates an [AsyncInitial] state with optional initial [data].
  const factory AsyncState.initial([T? data]) = AsyncInitial<T>;

  /// Creates an [AsyncLoading] state with optional [previousData].
  const factory AsyncState.loading([T? previousData]) = AsyncLoading<T>;

  /// Creates an [AsyncData] state with the successful [value].
  const factory AsyncState.data(T value) = AsyncData<T>;

  /// Creates an [AsyncError] state with the [error], [stackTrace], and optional [previousData].
  const factory AsyncState.error(
    Object error,
    StackTrace stackTrace, [
    T? previousData,
  ]) = AsyncError<T>;

  /// Whether this is the initial state.
  bool get isInitial => this is AsyncInitial<T>;

  /// Whether data is currently loading/refreshing.
  bool get isLoading => this is AsyncLoading<T>;

  /// Whether valid data is available (either as current data or preserved previous data).
  bool get hasData => data != null;

  /// Whether an error occurred.
  bool get hasError => this is AsyncError<T>;

  /// The data value if available (or null).
  T? get data;

  /// The error object if in error state (or null).
  Object? get error => null;

  /// The stack trace if in error state (or null).
  StackTrace? get stackTrace => null;

  /// Returns the current data value or throws a [StateError] if no data is available.
  T get requireData {
    if (data is T) return data as T;
    throw StateError('No data available in current $runtimeType');
  }

  /// Pattern-matches over all possible async states.
  R when<R>({
    required R Function(T data) data,
    required R Function() loading,
    required R Function(Object error, StackTrace stackTrace) error,
    R Function()? initial,
  }) {
    final self = this;
    if (self is AsyncData<T>) {
      return data(self.value);
    } else if (self is AsyncLoading<T>) {
      return loading();
    } else if (self is AsyncError<T>) {
      return error(self.error, self.stackTrace);
    } else if (self is AsyncInitial<T>) {
      return (initial ?? loading)();
    }
    throw StateError('Unhandled AsyncState: $self');
  }

  /// Pattern-matches over async states with an [orElse] fallback.
  R maybeWhen<R>({
    R Function(T data)? data,
    R Function()? loading,
    R Function(Object error, StackTrace stackTrace)? error,
    R Function()? initial,
    required R Function() orElse,
  }) {
    final self = this;
    if (self is AsyncData<T> && data != null) {
      return data(self.value);
    } else if (self is AsyncLoading<T> && loading != null) {
      return loading();
    } else if (self is AsyncError<T> && error != null) {
      return error(self.error, self.stackTrace);
    } else if (self is AsyncInitial<T> && initial != null) {
      return initial();
    }
    return orElse();
  }

  /// Type-matches over the sealed [AsyncState] classes.
  R map<R>({
    required R Function(AsyncData<T> data) data,
    required R Function(AsyncLoading<T> loading) loading,
    required R Function(AsyncError<T> error) error,
    required R Function(AsyncInitial<T> initial) initial,
  }) {
    final self = this;
    if (self is AsyncData<T>) {
      return data(self);
    } else if (self is AsyncLoading<T>) {
      return loading(self);
    } else if (self is AsyncError<T>) {
      return error(self);
    } else if (self is AsyncInitial<T>) {
      return initial(self);
    }
    throw StateError('Unhandled AsyncState: $self');
  }

  /// Type-matches over the sealed [AsyncState] classes with an [orElse] fallback.
  R maybeMap<R>({
    R Function(AsyncData<T> data)? data,
    R Function(AsyncLoading<T> loading)? loading,
    R Function(AsyncError<T> error)? error,
    R Function(AsyncInitial<T> initial)? initial,
    required R Function() orElse,
  }) {
    final self = this;
    if (self is AsyncData<T> && data != null) {
      return data(self);
    } else if (self is AsyncLoading<T> && loading != null) {
      return loading(self);
    } else if (self is AsyncError<T> && error != null) {
      return error(self);
    } else if (self is AsyncInitial<T> && initial != null) {
      return initial(self);
    }
    return orElse();
  }
}

/// Initial state before any asynchronous operation has begun.
final class AsyncInitial<T> extends AsyncState<T> {
  const AsyncInitial([this._initialData]);

  final T? _initialData;

  @override
  T? get data => _initialData;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncInitial<T> && other._initialData == _initialData;

  @override
  int get hashCode => Object.hash(AsyncInitial, _initialData);

  @override
  String toString() => 'AsyncInitial<$T>(data: $_initialData)';
}

/// Loading state while waiting for a [Future] or [Stream] to yield data.
final class AsyncLoading<T> extends AsyncState<T> {
  const AsyncLoading([this.previousData]);

  final T? previousData;

  @override
  T? get data => previousData;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncLoading<T> && other.previousData == previousData;

  @override
  int get hashCode => Object.hash(AsyncLoading, previousData);

  @override
  String toString() => 'AsyncLoading<$T>(previousData: $previousData)';
}

/// Data state containing the resolved value of type [T].
final class AsyncData<T> extends AsyncState<T> {
  const AsyncData(this.value);

  final T value;

  @override
  T get data => value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is AsyncData<T> && other.value == value;

  @override
  int get hashCode => Object.hash(AsyncData, value);

  @override
  String toString() => 'AsyncData<$T>(value: $value)';
}

/// Error state containing the error and stack trace.
final class AsyncError<T> extends AsyncState<T> {
  const AsyncError(this.error, this.stackTrace, [this.previousData]);

  @override
  final Object error;

  @override
  final StackTrace stackTrace;

  final T? previousData;

  @override
  T? get data => previousData;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AsyncError<T> &&
          other.error == error &&
          other.previousData == previousData;

  @override
  int get hashCode => Object.hash(AsyncError, error, previousData);

  @override
  String toString() =>
      'AsyncError<$T>(error: $error, previousData: $previousData)';
}
