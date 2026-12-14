import 'package:flutter/widgets.dart';

import '../core/signals.dart';
import '../core/debug_events.dart';

/// Every scope binding currently mounted: the [TreeScope] token paired with
/// the [Signal] holding its state. The debug UI enumerates live scopes.
final debugScopeBindings = <({TreeScope<dynamic> token, Signal<dynamic> signal})>[];

class TreeScope<T> {
  const TreeScope({this.name});

  final String? name;

  Widget scope({
    Key? key,
    required T Function() stateOverride,
    required WidgetBuilder builder,
  }) => _Scope<T>(
    key: key,
    token: this,
    stateOverride: stateOverride,
    builder: builder,
  );

  Signal<T> of(BuildContext context) {
    final found =
        context.getElementForInheritedWidgetOfExactType<_Marker>()?.widget
            as _Marker?;
    final signal = found?.find(this);
    if (signal is Signal<T>) return signal;
    throw StateError('No scope found for TreeScope<$T>(${name ?? 'unnamed'}).');
  }

  Signal<T>? maybeOf(BuildContext context) {
    try {
      return of(context);
    } catch (_) {
      return null;
    }
  }

  T call(BuildContext context) => of(context).value;
  T read(BuildContext context) => of(context).peek();
  T peek(BuildContext context) => read(context);
  void set(BuildContext context, T next) => of(context).set(next);
  void update(BuildContext context, T Function(T current) updater) =>
      of(context).set(updater(peek(context)));
}

TreeScope<T> treeScope<T>({String? name}) => TreeScope<T>(name: name);

extension TreeScopeContextExtension on BuildContext {
  T watch<T>(TreeScope<T> token) => token(this);
  T read<T>(TreeScope<T> token) => token.read(this);
  Signal<T> signal<T>(TreeScope<T> token) => token.of(this);
}

class _Scope<T> extends StatefulWidget {
  const _Scope({
    super.key,
    required this.token,
    required this.stateOverride,
    required this.builder,
  });

  final TreeScope<T> token;
  final T Function() stateOverride;
  final WidgetBuilder builder;

  @override
  State<_Scope<T>> createState() => _ScopeState<T>();
}

class _ScopeState<T> extends State<_Scope<T>> {
  late final Signal<T> _signal;

  @override
  void initState() {
    super.initState();
    _signal = Signal<T>(widget.stateOverride(), name: widget.token.name);
    debugScopeBindings.add((token: widget.token, signal: _signal));
  }

  @override
  void didUpdateWidget(covariant _Scope<T> old) {
    super.didUpdateWidget(old);
    try {
      final res = widget.stateOverride();
      if (_signal.peek() != res) {
        _signal.set(res);
        emitDebugEvent(
          kDebugCategoryScope,
          'update: ${widget.token.name ?? 'scope'}',
          '$res',
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    debugScopeBindings.remove((token: widget.token, signal: _signal));
    _signal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _Marker(
      token: widget.token,
      signal: _signal,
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
    required this.signal,
    required this.parent,
    required super.child,
  });
  final Object token;
  final Signal signal;
  final _Marker? parent;

  Signal? find(Object t) => identical(t, token) ? signal : parent?.find(t);

  @override
  bool updateShouldNotify(_Marker old) =>
      old.token != token || old.signal != signal;
}
