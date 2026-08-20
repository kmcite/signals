/// Widget-subtree-scoped [Injected] instances: a [TreeScoping] token defines
/// an injected state that can be scoped/overridden for any subtree using
/// [TreeScoping.inherited].
///
/// Two types of injected scoping are supported:
/// 1. **With global state available**: Created via [TreeScoping.new] or
///    [TreeScoping.global]. When read outside of any [inherited] subtree, it
///    lazily creates and falls back to a global [Injected] instance.
/// 2. **Overridden state/injected only**: Created via [TreeScoping.scoped] or
///    [TreeScoping.overrideOnly]. Has no global state; it MUST be provided in
///    the subtree using [inherited], and reading it unscoped throws a [StateError].
library;

import 'dart:async';
import 'package:flutter/widgets.dart';

import '../injected/reactive_core.dart';
import '../observer/system_observer.dart';
import '../signal_consumer/signal_consumer.dart';

/// Scoping token and manager for subtree-overridable [Injected] state.
class TreeScoping<T> {
  /// Creates a [TreeScoping] with a global fallback state (Type 1: Global Available).
  ///
  /// When accessed in a context that is not wrapped in [inherited], it will
  /// lazily create and use the global [Injected] instance produced by [_create].
  TreeScoping(T Function() create, {this.name})
    : _create = create,
      _hasGlobal = true;

  /// Explicit constructor for a global-fallback [TreeScoping] (Type 1: Global Available).
  TreeScoping.global(T Function() create, {this.name})
    : _create = create,
      _hasGlobal = true;

  /// Creates a [TreeScoping] that only exists when overridden in a subtree (Type 2: Scoped Only).
  ///
  /// Reading this token outside of an enclosing [inherited] subtree throws a [StateError].
  TreeScoping.scoped({this.name})
    : _create = null,
      _hasGlobal = false;

  /// Alias for [TreeScoping.scoped] (Type 2: Scoped Only).
  TreeScoping.overrideOnly({this.name})
    : _create = null,
      _hasGlobal = false;

  /// Creates a [TreeScoping] that wraps an existing global [Injected] instance.
  TreeScoping.fromInjected(Injected<T> injected, {this.name})
    : _create = null,
      _hasGlobal = true,
      _global = injected;

  final T Function()? _create;
  final bool _hasGlobal;
  final String? name;

  Injected<T>? _global;

  /// Whether this token has a global instance available when read unscoped.
  bool get hasGlobal => _hasGlobal;

  /// The global [Injected] instance. Created on first access if available.
  /// Throws [StateError] if this is a scoped-only token.
  Injected<T> get global {
    if (!_hasGlobal) {
      throw StateError(
        'TreeScoping<$T> (name: "${name ?? 'unnamed'}") has no global instance '
        'configured. It must be provided in the subtree using .inherited().',
      );
    }
    return _global ??= Injected<T>(
      _create!,
      name: name != null ? '$name.global' : '$T.global',
    );
  }

  /// Builds a widget subtree with an overridden [Injected] state for this token.
  ///
  /// - [stateOverride]: Overrides the value or state factory for this subtree.
  ///   Can be synchronous (`() => value`) or asynchronous (`() => Future<value>`).
  /// - [injectedOverride]: Directly provides an existing [Injected] instance for this subtree.
  /// - [builder]: A widget builder whose [BuildContext] is below this scope.
  /// - [child]: An optional child widget (used if [builder] is omitted).
  /// - [loading]: Widget shown while an async [stateOverride] resolves.
  /// - [error]: Widget shown if an async [stateOverride] fails.
  Widget inherited({
    Key? key,
    FutureOr<T> Function()? stateOverride,
    Injected<T> Function()? injectedOverride,
    Widget Function(BuildContext context)? builder,
    Widget? child,
    WidgetBuilder? loading,
    Widget Function(BuildContext context, Object error, StackTrace stackTrace)?
    error,
  }) {
    assert(
      builder != null || child != null,
      'Either builder or child must be provided to .inherited()',
    );
    assert(
      _hasGlobal || stateOverride != null || injectedOverride != null,
      'Scoped-only TreeScoping<$T> (name: "${name ?? 'unnamed'}") requires '
      'stateOverride or injectedOverride in .inherited()',
    );

    return _Scope<T>(
      key: key,
      token: this,
      stateOverride: stateOverride,
      injectedOverride: injectedOverride,
      defaultCreate: _create,
      builder: builder ?? (_) => child!,
      loading: loading,
      error: error,
    );
  }

  /// Returns the [Injected] instance for the given [BuildContext].
  ///
  /// Resolves to the nearest enclosing [inherited] scope for this token,
  /// or falls back to [global] if available.
  Injected<T> of(BuildContext context, {bool global = false}) {
    if (global) return this.global;
    final scoped = _findInjected<T>(context, this);
    if (scoped != null) return scoped;
    if (_hasGlobal) return this.global;

    throw StateError(
      'No inherited scope found for TreeScoping<$T> (name: "${name ?? 'unnamed'}") '
      'in the given BuildContext, and no global state is configured. '
      'Wrap your widget tree with ${name ?? 'token'}.inherited(...).',
    );
  }

  /// Finds the [Injected] instance in the scope, or returns null if unscoped
  /// and no global is available.
  Injected<T>? maybeOf(BuildContext context, {bool global = false}) {
    if (global) return _hasGlobal ? this.global : null;
    return _findInjected<T>(context, this) ?? (_hasGlobal ? this.global : null);
  }

  /// Tracked read of the current state: `token(context)`.
  ///
  /// Subscribes the current reactive context ([SignalConsumer], [Watch], or [effect])
  /// to state changes on the resolved [Injected] instance.
  T call(BuildContext context, {bool global = false}) {
    return of(context, global: global).value;
  }

  /// Reads the current state value without subscribing (untracked).
  ///
  /// Ideal for use in callbacks, gesture handlers, or `initState`.
  T read(BuildContext context, {bool global = false}) {
    return of(context, global: global).peek();
  }

  /// Alias for [read].
  T peek(BuildContext context, {bool global = false}) =>
      read(context, global: global);

  /// Sets the value of the resolved [Injected] in this [context].
  void set(BuildContext context, T next, {bool global = false}) {
    of(context, global: global).set(next);
  }

  /// Updates the value of the resolved [Injected] via an updater function in this [context].
  void update(
    BuildContext context,
    T Function(T current) updater, {
    bool global = false,
  }) {
    of(context, global: global).update(updater);
  }

  @override
  String toString() =>
      'TreeScoping<$T>(${name ?? '-'}${_hasGlobal ? '' : ' [scoped-only]'})';
}

/// Top-level factory for global-fallback [TreeScoping] (Type 1).
TreeScoping<T> treeScoping<T>(T Function() create, {String? name}) =>
    TreeScoping<T>(create, name: name);

/// Top-level factory for scoped-only [TreeScoping] (Type 2).
TreeScoping<T> scopedTreeScoping<T>({String? name}) =>
    TreeScoping<T>.scoped(name: name);

/// Context extensions for clean, fluent tree scoping access.
extension TreeScopingContextExtension on BuildContext {
  /// Tracked read of a [TreeScoping] token in this context: `context.watch(token)` or `context(token)`.
  T watch<T>(TreeScoping<T> token) => token(this);

  /// Untracked read of a [TreeScoping] token in this context.
  T read<T>(TreeScoping<T> token) => token.read(this);

  /// Resolves the [Injected] instance for a [TreeScoping] token in this context.
  Injected<T> injected<T>(TreeScoping<T> token) => token.of(this);
}

/// Extension on [Injected] to easily create scoped subtrees directly.
extension InjectedTreeScopingExtension<T> on Injected<T> {
  /// Builds a subtree scoped with this [Injected] instance or an overridden state.
  Widget inherited({
    Key? key,
    FutureOr<T> Function()? stateOverride,
    Widget Function(BuildContext context)? builder,
    Widget? child,
    WidgetBuilder? loading,
    Widget Function(BuildContext context, Object error, StackTrace stackTrace)?
    error,
  }) {
    final token = TreeScoping<T>.fromInjected(this);
    return token.inherited(
      key: key,
      stateOverride: stateOverride,
      builder: builder,
      child: child,
      loading: loading,
      error: error,
    );
  }
}

Injected<T>? _findInjected<T>(BuildContext context, Object token) {
  final marker =
      context.getElementForInheritedWidgetOfExactType<_Marker>()?.widget
          as _Marker?;
  final res = marker?.find(token);
  return res is Injected<T> ? res : null;
}

class _Scope<T> extends StatefulWidget {
  const _Scope({
    super.key,
    required this.token,
    required this.builder,
    this.stateOverride,
    this.injectedOverride,
    this.defaultCreate,
    this.loading,
    this.error,
  });

  final TreeScoping<T> token;
  final FutureOr<T> Function()? stateOverride;
  final Injected<T> Function()? injectedOverride;
  final T Function()? defaultCreate;
  final WidgetBuilder builder;
  final WidgetBuilder? loading;
  final Widget Function(BuildContext context, Object error, StackTrace stackTrace)?
  error;

  @override
  State<_Scope<T>> createState() => _ScopeState<T>();
}

class _ScopeState<T> extends State<_Scope<T>> {
  Injected<T>? _injected;
  bool _ownsInjected = false;
  Object? _error;
  StackTrace? _stack;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  void _initialize() {
    if (widget.injectedOverride != null) {
      _injected = widget.injectedOverride!();
      _ownsInjected = false;
      SystemObserver.instance?.onTreeScopeCreate(widget.token, _injected);
      return;
    }

    final creator = widget.stateOverride ?? widget.defaultCreate;
    if (creator == null) {
      _error = StateError(
        'No state factory or override provided for scoped TreeScoping<${widget.token.name ?? T}>.',
      );
      return;
    }

    try {
      final result = creator();
      if (result is Future<T>) {
        result.then(_resolve, onError: _fail);
      } else {
        _injected = _createInjected(result);
        _ownsInjected = true;
        SystemObserver.instance?.onTreeScopeCreate(widget.token, _injected);
      }
    } catch (e, s) {
      _fail(e, s);
    }
  }

  Injected<T> _createInjected(T value) {
    return Injected<T>(
      () => value,
      name: widget.token.name != null ? '${widget.token.name}.scoped' : '$T.scoped',
    );
  }

  void _resolve(T value) {
    if (!mounted) return;
    setState(() {
      _injected = _createInjected(value);
      _ownsInjected = true;
      _error = null;
      _stack = null;
      SystemObserver.instance?.onTreeScopeOverride(widget.token, value, isAsync: true);
    });
  }

  void _fail(Object e, StackTrace s) {
    if (!mounted) return;
    setState(() {
      _error = e;
      _stack = s;
    });
  }

  @override
  void didUpdateWidget(covariant _Scope<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If stateOverride changed on rebuild and it is sync, update current state.
    if (widget.stateOverride != null && _injected != null) {
      try {
        final result = widget.stateOverride!();
        if (result is! Future<T>) {
          if (_injected!.peek() != result) {
            _injected!.state = result;
            SystemObserver.instance?.onTreeScopeOverride(widget.token, result);
          }
        }
      } catch (_) {
        // Ignore
      }
    }
  }

  @override
  void dispose() {
    SystemObserver.instance?.onTreeScopeDispose(widget.token);
    if (_ownsInjected) {
      _injected?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      final fallback = widget.error;
      if (fallback == null) {
        throw Error.throwWithStackTrace(_error!, _stack ?? StackTrace.current);
      }
      return fallback(context, _error!, _stack ?? StackTrace.current);
    }

    final injected = _injected;
    if (injected == null) {
      return widget.loading?.call(context) ?? const SizedBox.shrink();
    }

    return _Marker(
      token: widget.token,
      injected: injected,
      parent:
          context.getElementForInheritedWidgetOfExactType<_Marker>()?.widget
              as _Marker?,
      child: Builder(builder: widget.builder),
    );
  }
}

class _Marker extends InheritedWidget {
  const _Marker({
    required this.token,
    required this.injected,
    required this.parent,
    required super.child,
  });

  final Object token;
  final Injected injected;
  final _Marker? parent;

  /// Traverses ancestors to find the [Injected] matching [t].
  Injected? find(Object t) =>
      identical(t, token) ? injected : parent?.find(t);

  @override
  bool updateShouldNotify(_Marker old) => false;
}
