/// Comprehensive observability system for the entire signals ecosystem:
/// tracks reactive primitives ([Signal], [Computed], [ListSignal], [Injected]),
/// widget subtrees ([TreeScoping]), state management ([Bloc], [Cubit], [ReduxStore]),
/// navigation ([SignalRouter]), periodic timers ([TimerSignal]), and dependency injection ([Provider]).
///
/// [SystemObserver.instance] holds the active observer. By default, it is set to
/// [LoggingSystemObserver]. To disable observation completely, set:
/// ```dart
/// SystemObserver.instance = null;
/// ```
library;

import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../bloc_signal/bloc_signal.dart';
import '../injected/async_injected.dart';
import '../injected/async_state.dart';
import '../injected/reactive_core.dart';
import '../redux/redux.dart';
import '../riverpod/riverpod.dart';
import '../router/router.dart';
import '../signal_consumer/signal_consumer.dart';
import '../timers/timer_signals.dart';
import '../tree_scoping/tree_scoping.dart';

/// Base interface for observing all events, state transitions, and lifecycle hooks
/// throughout the library.
abstract class SystemObserver {
  const SystemObserver();

  /// The active global observer. Defaults to [LoggingSystemObserver].
  /// Set to `null` to disable observation.
  static SystemObserver? instance = const LoggingSystemObserver(
    logger: log,
  );

  // ---------------------------------------------------------------------------
  // Reactive Core: Signal, Computed, ListSignal, Effects, Batching
  // ---------------------------------------------------------------------------

  void onSignalCreate(Signal signal, Object? initialValue) {}
  void onSignalUpdate(Signal signal, Object? previousValue, Object? newValue) {}
  void onSignalDispose(Signal signal) {}

  void onComputedCreate(Computed computed, Object? initialValue) {}
  void onComputedUpdate(
    Computed computed,
    Object? previousValue,
    Object? newValue,
  ) {}
  void onComputedDispose(Computed computed) {}

  void onListSignalUpdate(
    ListSignal listSignal,
    String operation,
    Object? details,
  ) {}

  void onBatchStart() {}
  void onBatchEnd() {}

  // ---------------------------------------------------------------------------
  // Injected & Async
  // ---------------------------------------------------------------------------

  void onInjectedCreate(Injected injected, Object? initialValue) {}
  void onInjectedUpdate(
    Injected injected,
    Object? previousValue,
    Object? newValue,
    String reason,
  ) {}
  void onInjectedError(
    Injected injected,
    Object error,
    StackTrace stackTrace,
  ) {}
  void onInjectedDispose(Injected injected) {}

  void onAsyncCreate(InjectedAsync asyncInjected, AsyncState initialState) {}
  void onAsyncUpdate(
    InjectedAsync asyncInjected,
    AsyncState previousState,
    AsyncState nextState,
    String reason,
  ) {}
  void onAsyncError(
    InjectedAsync asyncInjected,
    Object error,
    StackTrace stackTrace,
  ) {}
  void onAsyncDispose(InjectedAsync asyncInjected) {}

  // ---------------------------------------------------------------------------
  // Tree Scoping
  // ---------------------------------------------------------------------------

  void onTreeScopeCreate(TreeScoping scope, Object? injected) {}
  void onTreeScopeOverride(
    TreeScoping scope,
    Object? value, {
    bool isAsync = false,
  }) {}
  void onTreeScopeDispose(TreeScoping scope) {}

  // ---------------------------------------------------------------------------
  // Bloc / Cubit
  // ---------------------------------------------------------------------------

  void onBlocCreate(Cubit cubit) {}
  void onBlocEvent(Bloc bloc, Object? event) {}
  void onBlocChange(Cubit cubit, Object? current, Object? next) {}
  void onBlocError(Cubit cubit, Object error, StackTrace stackTrace) {}
  void onBlocClose(Cubit cubit) {}

  // ---------------------------------------------------------------------------
  // Redux
  // ---------------------------------------------------------------------------

  void onReduxInit(ReduxStore store, Object? initialState) {}
  void onReduxAction(
    ReduxStore store,
    Object? action,
    Object? previousState,
    Object? nextState,
  ) {}
  void onReduxError(
    ReduxStore store,
    Object? action,
    Object error,
    StackTrace stackTrace,
  ) {}
  void onReduxDispose(ReduxStore store) {}

  // ---------------------------------------------------------------------------
  // Router
  // ---------------------------------------------------------------------------

  void onRoutePush(SignalRouter router, Object? route) {}
  void onRoutePop(SignalRouter router, Object? route, Object? result) {}
  void onRouteReplace(
    SignalRouter router,
    Object? oldRoute,
    Object? newRoute,
  ) {}

  // ---------------------------------------------------------------------------
  // Timers
  // ---------------------------------------------------------------------------

  void onTimerStart(TimerSignal timer, Duration period) {}
  void onTimerTick(TimerSignal timer, Object? tickValue) {}
  void onTimerStop(TimerSignal timer) {}
  void onTimerReset(TimerSignal timer) {}

  // ---------------------------------------------------------------------------
  // SignalConsumer / UI Widgets
  // ---------------------------------------------------------------------------

  void onWidgetInit(SignalConsumer widget, BuildContext context) {}
  void onWidgetRebuild(SignalConsumer widget, BuildContext context) {}
  void onWidgetDispose(SignalConsumer widget, BuildContext context) {}

  // ---------------------------------------------------------------------------
  // Riverpod DI
  // ---------------------------------------------------------------------------

  void onProviderCreate(Provider provider, Object? value) {}
  void onProviderDispose(ProviderContainer container) {}

  // ---------------------------------------------------------------------------
  // General Error & Log
  // ---------------------------------------------------------------------------

  void onError(Object error, StackTrace stackTrace, {Object? source}) {}
  void onLog(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

/// A clean, formatted, default [SystemObserver] implementation that prints
/// system-wide events and state transitions to the console.
class LoggingSystemObserver extends SystemObserver {
  const LoggingSystemObserver({
    this.logSignals = true,
    this.logInjected = true,
    this.logTreeScope = true,
    this.logBloc = true,
    this.logRedux = true,
    this.logRouter = true,
    this.logTimers = false,
    this.logWidgets = false,
    this.logProviders = true,
    this.logger,
  });

  final bool logSignals;
  final bool logInjected;
  final bool logTreeScope;
  final bool logBloc;
  final bool logRedux;
  final bool logRouter;
  final bool logTimers;
  final bool logWidgets;
  final bool logProviders;

  final void Function(String message)? logger;

  void _log(String tag, String message) {
    final text = '[$tag] $message';
    if (logger != null) {
      logger!(text);
    } else {
      if (kDebugMode) {
        print(text);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Reactive Core
  // ---------------------------------------------------------------------------

  @override
  void onSignalCreate(Signal signal, Object? initialValue) {
    if (!logSignals) return;
    final name = signal.name ?? 'Signal<${signal.runtimeType}>';
    _log('Signal:Created', '$name initial: $initialValue');
  }

  @override
  void onSignalUpdate(Signal signal, Object? previousValue, Object? newValue) {
    if (!logSignals) return;
    final name = signal.name ?? 'Signal<${signal.runtimeType}>';
    _log('Signal:Update', '$name $previousValue -> $newValue');
  }

  @override
  void onSignalDispose(Signal signal) {
    if (!logSignals) return;
    final name = signal.name ?? 'Signal<${signal.runtimeType}>';
    _log('Signal:Disposed', name);
  }

  @override
  void onComputedCreate(Computed computed, Object? initialValue) {
    if (!logSignals) return;
    final name = computed.name ?? 'Computed<${computed.runtimeType}>';
    _log('Computed:Created', '$name initial: $initialValue');
  }

  @override
  void onComputedUpdate(
    Computed computed,
    Object? previousValue,
    Object? newValue,
  ) {
    if (!logSignals) return;
    final name = computed.name ?? 'Computed<${computed.runtimeType}>';
    _log('Computed:Update', '$name $previousValue -> $newValue');
  }

  @override
  void onComputedDispose(Computed computed) {
    if (!logSignals) return;
    final name = computed.name ?? 'Computed<${computed.runtimeType}>';
    _log('Computed:Disposed', name);
  }

  @override
  void onListSignalUpdate(
    ListSignal listSignal,
    String operation,
    Object? details,
  ) {
    if (!logSignals) return;
    final name = listSignal.name ?? 'ListSignal';
    _log('ListSignal:Update', '$name $operation ($details)');
  }

  // ---------------------------------------------------------------------------
  // Injected
  // ---------------------------------------------------------------------------

  @override
  void onInjectedCreate(Injected injected, Object? initialValue) {
    if (!logInjected) return;
    final name = injected.name ?? '${injected.runtimeType}';
    _log('Injected:Created', '$name initial: $initialValue');
  }

  @override
  void onInjectedUpdate(
    Injected injected,
    Object? previousValue,
    Object? newValue,
    String reason,
  ) {
    if (!logInjected) return;
    final name = injected.name ?? '${injected.runtimeType}';
    _log('Injected:Update', '$name $previousValue --$reason--> $newValue');
  }

  @override
  void onInjectedError(Injected injected, Object error, StackTrace stackTrace) {
    if (!logInjected) return;
    final name = injected.name ?? '${injected.runtimeType}';
    _log('Injected:Error', '$name threw: $error');
  }

  @override
  void onInjectedDispose(Injected injected) {
    if (!logInjected) return;
    final name = injected.name ?? '${injected.runtimeType}';
    _log('Injected:Disposed', name);
  }

  @override
  void onAsyncCreate(InjectedAsync asyncInjected, AsyncState initialState) {
    if (!logInjected) return;
    final name = asyncInjected.name ?? 'InjectedAsync';
    _log('InjectedAsync:Created', '$name initial: $initialState');
  }

  @override
  void onAsyncUpdate(
    InjectedAsync asyncInjected,
    AsyncState previousState,
    AsyncState nextState,
    String reason,
  ) {
    if (!logInjected) return;
    final name = asyncInjected.name ?? 'InjectedAsync';
    _log(
      'InjectedAsync:Update',
      '$name $previousState --$reason--> $nextState',
    );
  }

  @override
  void onAsyncError(
    InjectedAsync asyncInjected,
    Object error,
    StackTrace stackTrace,
  ) {
    if (!logInjected) return;
    final name = asyncInjected.name ?? 'InjectedAsync';
    _log('InjectedAsync:Error', '$name error: $error');
  }

  @override
  void onAsyncDispose(InjectedAsync asyncInjected) {
    if (!logInjected) return;
    final name = asyncInjected.name ?? 'InjectedAsync';
    _log('InjectedAsync:Disposed', name);
  }

  // ---------------------------------------------------------------------------
  // Tree Scoping
  // ---------------------------------------------------------------------------

  @override
  void onTreeScopeCreate(TreeScoping scope, Object? injected) {
    if (!logTreeScope) return;
    _log('TreeScope:Created', '$scope');
  }

  @override
  void onTreeScopeOverride(
    TreeScoping scope,
    Object? value, {
    bool isAsync = false,
  }) {
    if (!logTreeScope) return;
    _log('TreeScope:Override', '$scope value: $value (async: $isAsync)');
  }

  @override
  void onTreeScopeDispose(TreeScoping scope) {
    if (!logTreeScope) return;
    _log('TreeScope:Disposed', '$scope');
  }

  // ---------------------------------------------------------------------------
  // Bloc / Cubit
  // ---------------------------------------------------------------------------

  @override
  void onBlocCreate(Cubit cubit) {
    if (!logBloc) return;
    _log('Bloc:Created', '${cubit.runtimeType} state: ${cubit.stateNoTrack}');
  }

  @override
  void onBlocEvent(Bloc bloc, Object? event) {
    if (!logBloc) return;
    _log('Bloc:Event', '${bloc.runtimeType} event: $event');
  }

  @override
  void onBlocChange(Cubit cubit, Object? current, Object? next) {
    if (!logBloc) return;
    _log('Bloc:Change', '${cubit.runtimeType} $current -> $next');
  }

  @override
  void onBlocError(Cubit cubit, Object error, StackTrace stackTrace) {
    if (!logBloc) return;
    _log('Bloc:Error', '${cubit.runtimeType} error: $error');
  }

  @override
  void onBlocClose(Cubit cubit) {
    if (!logBloc) return;
    _log('Bloc:Closed', '${cubit.runtimeType}');
  }

  // ---------------------------------------------------------------------------
  // Redux
  // ---------------------------------------------------------------------------

  @override
  void onReduxInit(ReduxStore store, Object? initialState) {
    if (!logRedux) return;
    _log('Redux:Init', 'Initial state: $initialState');
  }

  @override
  void onReduxAction(
    ReduxStore store,
    Object? action,
    Object? previousState,
    Object? nextState,
  ) {
    if (!logRedux) return;
    _log('Redux:Action', 'Action: $action | $previousState -> $nextState');
  }

  @override
  void onReduxError(
    ReduxStore store,
    Object? action,
    Object error,
    StackTrace stackTrace,
  ) {
    if (!logRedux) return;
    _log('Redux:Error', 'Action: $action | Error: $error');
  }

  @override
  void onReduxDispose(ReduxStore store) {
    if (!logRedux) return;
    _log('Redux:Disposed', 'ReduxStore');
  }

  // ---------------------------------------------------------------------------
  // Router
  // ---------------------------------------------------------------------------

  @override
  void onRoutePush(SignalRouter router, Object? route) {
    if (!logRouter) return;
    _log('Router:Push', 'Route: $route');
  }

  @override
  void onRoutePop(SignalRouter router, Object? route, Object? result) {
    if (!logRouter) return;
    _log('Router:Pop', 'Route: $route | Result: $result');
  }

  @override
  void onRouteReplace(SignalRouter router, Object? oldRoute, Object? newRoute) {
    if (!logRouter) return;
    _log('Router:Replace', '$oldRoute -> $newRoute');
  }

  // ---------------------------------------------------------------------------
  // Timers
  // ---------------------------------------------------------------------------

  @override
  void onTimerStart(TimerSignal timer, Duration period) {
    if (!logTimers) return;
    _log('Timer:Start', '${timer.runtimeType} period: $period');
  }

  @override
  void onTimerTick(TimerSignal timer, Object? tickValue) {
    if (!logTimers) return;
    _log('Timer:Tick', '${timer.runtimeType} value: $tickValue');
  }

  @override
  void onTimerStop(TimerSignal timer) {
    if (!logTimers) return;
    _log('Timer:Stop', '${timer.runtimeType}');
  }

  @override
  void onTimerReset(TimerSignal timer) {
    if (!logTimers) return;
    _log('Timer:Reset', '${timer.runtimeType}');
  }

  // ---------------------------------------------------------------------------
  // SignalConsumer / UI
  // ---------------------------------------------------------------------------

  @override
  void onWidgetInit(SignalConsumer widget, BuildContext context) {
    if (!logWidgets) return;
    _log('Widget:Init', widget.debugName);
  }

  @override
  void onWidgetRebuild(SignalConsumer widget, BuildContext context) {
    if (!logWidgets) return;
    _log('Widget:Rebuild', widget.debugName);
  }

  @override
  void onWidgetDispose(SignalConsumer widget, BuildContext context) {
    if (!logWidgets) return;
    _log('Widget:Dispose', widget.debugName);
  }

  // ---------------------------------------------------------------------------
  // Riverpod DI
  // ---------------------------------------------------------------------------

  @override
  void onProviderCreate(Provider provider, Object? value) {
    if (!logProviders) return;
    _log('Provider:Create', '${provider.name} -> $value');
  }

  @override
  void onProviderDispose(ProviderContainer container) {
    if (!logProviders) return;
    _log('ProviderContainer:Dispose', container.name);
  }

  // ---------------------------------------------------------------------------
  // General Error & Log
  // ---------------------------------------------------------------------------

  @override
  void onError(Object error, StackTrace stackTrace, {Object? source}) {
    _log('System:Error', '$error (source: $source)');
  }

  @override
  void onLog(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      tag ?? 'System:Log',
      '$message ${error != null ? '| error: $error' : ''}',
    );
  }
}
