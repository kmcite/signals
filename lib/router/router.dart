/// A [Signal]-backed [RouterConfig]: [SignalRouter] holds a typed route
/// stack and drives Navigator 2.0 through [push]/[pop]/[replaceTop]/
/// [replaceAll], with optional async [RouteGuard]s run before every
/// transition, and pushes each entry as a [MaterialPage] or — when
/// [SignalRouter.useCupertinoPage] is set — a [CupertinoPage]. [BranchedShell]
/// composes multiple [BranchSpec]s into typed multi-branch (bottom-nav-style)
/// navigation, owning one lazily-created [SignalRouter] per branch and
/// exposing them through [BranchScope] / [context.shell].
library;

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:signals/core/core.dart';
import 'package:signals/core/debug_events.dart';
import 'package:signals/core/signals.dart';

import '../collections/collections.dart';
import '../signal_consumer/signal_consumer.dart';

// ============================================================
// 1. STACK ENTRY — unique identity + pop-result completer
// ============================================================
class _StackEntry<R> {
  _StackEntry(this.route) : id = _nextId++;
  static int _nextId = 0;

  final R route;
  final int id;
  final Completer<Object?> popCompleter = Completer<Object?>();

  LocalKey get key => ValueKey<int>(id);

  void complete([Object? result]) {
    if (!popCompleter.isCompleted) popCompleter.complete(result);
  }
}

// ============================================================
// 2. SIGNAL ROUTER CORE (GENERIC)
// ============================================================
typedef RouteGuard<R> = FutureOr<R?> Function(R current, R proposed);

/// Every [SignalRouter] created and not yet [SignalRouter.dispose]d.
final debugRouters = <SignalRouter<dynamic>>{};

class SignalRouter<R> implements RouterConfig<List<R>> {
  SignalRouter({
    required R initialRoute,
    required this.builder,
    this.urlFor,
    this.useCupertinoPage = false,
    List<RouteGuard<R>> guards = const [],
    BackButtonDispatcher? backButtonDispatcher,
    String? name,
  }) : _initialRoute = initialRoute,
       _guards = List<RouteGuard<R>>.unmodifiable(guards),
       _backButtonDispatcher = backButtonDispatcher,
       name = name ?? 'SignalRouter<$R>' {
    _stack = listSignal<_StackEntry<R>>(
      [
        _StackEntry(initialRoute),
      ],
      name: this.name,
    );
    debugRouters.add(this);
  }

  final Widget Function(R route) builder;

  /// Optional: maps a route to a URL for browser address bar reporting (web).
  /// NOTE: deep-link *parsing* is intentionally not implemented.
  final String Function(R route)? urlFor;

  /// When true, pages are pushed as [CupertinoPage] (iOS-style slide
  /// transition) instead of the default [MaterialPage].
  final bool useCupertinoPage;

  final String name;

  final R _initialRoute;
  final List<RouteGuard<R>> _guards;

  late final ListSignal<_StackEntry<R>> _stack;

  /// Invalidation token for in-flight async guard runs.
  int _generation = 0;

  /// Results stashed by [pop], keyed by the page being popped, so that
  /// concurrent pops can never deliver each other's result.
  final Map<LocalKey, Object?> _pendingResults = <LocalKey, Object?>{};

  bool _disposed = false;
  bool get isDisposed => _disposed;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  // ---- RouterConfig members (lazy: nested routers never allocate the
  // platform provider / root dispatcher they don't use) ----

  _SignalRouterDelegate<R>? _delegate;
  @override
  RouterDelegate<List<R>> get routerDelegate =>
      _delegate ??= _SignalRouterDelegate<R>(this);

  _SignalRouteInformationParser<R>? _parser;
  @override
  RouteInformationParser<List<R>> get routeInformationParser =>
      _parser ??= _SignalRouteInformationParser<R>(_initialRoute, urlFor);

  PlatformRouteInformationProvider? _infoProvider;
  @override
  RouteInformationProvider get routeInformationProvider =>
      _infoProvider ??= PlatformRouteInformationProvider(
        initialRouteInformation: RouteInformation(
          uri: Uri.parse(urlFor?.call(_initialRoute) ?? '/'),
        ),
      );

  BackButtonDispatcher? _backButtonDispatcher;
  @override
  BackButtonDispatcher get backButtonDispatcher =>
      _backButtonDispatcher ??= RootBackButtonDispatcher();
  set backButtonDispatcher(BackButtonDispatcher value) =>
      _backButtonDispatcher = value;

  // ---- Introspection (tracked reads — safe to use inside build) ----
  List<R> get stack => [for (final e in _stack.value) e.route];
  R get current => _stack.value.last.route;
  bool get canPop => _stack.value.length > 1;

  /// Untracked snapshot used by every mutation, so calling [push]/[pop]
  /// from inside an effect never registers a dependency.
  List<_StackEntry<R>> get _entries =>
      untracked(() => _stack.value.toList(growable: false));

  // ---- Mutations ----

  Future<T?> push<T extends Object?>(R route) async {
    if (_disposed) return null;
    final gen = ++_generation;
    final resolved = await _runGuards(untracked(() => current), route);
    if (resolved == null || gen != _generation || _disposed) {
      if (resolved == null) {
        emitDebugEvent(kDebugCategoryRouter, '$name guard rejected', '$route');
      }
      return null;
    }

    final entry = _StackEntry<R>(resolved);
    _stack.add(entry);
    emitDebugEvent(kDebugCategoryRouter, '$name push → $resolved');

    final result = await entry.popCompleter.future;
    return result is T ? result : null;
  }

  Future<void> pop<T extends Object?>([T? result]) async {
    if (_disposed) return;
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    final entries = _entries;
    if (entries.isEmpty) return;

    final key = entries.last.key;
    _pendingResults[key] = result;
    try {
      final popped = await nav.maybePop<T>(result);
      if (popped) {
        emitDebugEvent(
          kDebugCategoryRouter,
          '$name pop ← ${entries.last.route}',
        );
      } else {
        _pendingResults.remove(key);
      }
    } catch (_) {
      _pendingResults.remove(key);
      rethrow;
    }
  }

  Future<void> replaceTop(R route) async {
    if (_disposed) return;
    final gen = ++_generation;
    final entries = _entries;
    final below = entries.length > 1
        ? entries[entries.length - 2].route
        : entries.last.route;
    final resolved = await _runGuards(below, route);
    if (resolved == null || gen != _generation || _disposed) {
      if (resolved == null) {
        emitDebugEvent(kDebugCategoryRouter, '$name guard rejected', '$route');
      }
      return;
    }

    final live = _entries;
    final old = live.last;
    _stack[live.length - 1] = _StackEntry<R>(resolved);
    emitDebugEvent(kDebugCategoryRouter, '$name replaceTop → $resolved');
    _pendingResults.remove(old.key);
    old.complete();
  }

  Future<void> replaceAll(R route) async {
    if (_disposed) return;
    final gen = ++_generation;
    final resolved = await _runGuards(untracked(() => current), route);
    if (resolved == null || gen != _generation || _disposed) {
      if (resolved == null) {
        emitDebugEvent(kDebugCategoryRouter, '$name guard rejected', '$route');
      }
      return;
    }

    final removed = _entries;
    batch(() {
      _stack.clear();
      _stack.add(_StackEntry<R>(resolved));
    });
    emitDebugEvent(kDebugCategoryRouter, '$name replaceAll → $resolved');
    for (final entry in removed) {
      _pendingResults.remove(entry.key);
      entry.complete();
    }
  }

  /// Truncates back to the root entry without running guards.
  /// Used by [BranchedShell] on tab reselect. Make it public if you want it
  /// on the router surface.
  void _popToRoot() {
    if (_disposed) return;
    final entries = _entries;
    if (entries.length <= 1) return;

    final removed = entries.sublist(1);
    _generation++;
    batch(() {
      for (var i = entries.length - 1; i >= 1; i--) {
        _stack.removeAt(i);
      }
    });
    for (final entry in removed.reversed) {
      final result = _pendingResults.remove(entry.key);
      entry.complete(result);
    }
  }

  Future<R?> _runGuards(R current, R proposed) async {
    if (_guards.isEmpty) return proposed;
    R? target = proposed;
    for (final guard in _guards) {
      target = await guard(current, target as R);
      if (target == null) return null;
    }
    return target;
  }

  void _handleDidRemovePage(Page<Object?> page) {
    final entries = _entries;
    if (entries.length <= 1) return;
    final idx = entries.lastIndexWhere((e) => e.key == page.key);
    if (idx < 0) return;

    final entry = entries[idx];
    _generation++;
    _stack.removeAt(idx);
    final result = _pendingResults.remove(entry.key);
    entry.complete(result);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    debugRouters.remove(this);
    _generation++;
    _pendingResults.clear();
    for (final entry in _entries) {
      entry.complete();
    }
    _delegate?.dispose();
    _infoProvider?.dispose();
    _stack.dispose();
  }
}

class _SignalRouterDelegate<R> extends RouterDelegate<List<R>>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<List<R>> {
  _SignalRouterDelegate(this.router) {
    _unsubscribe = router._stack.subscribe((_) => notifyListeners());
  }

  final SignalRouter<R> router;
  late final void Function() _unsubscribe;
  bool _disposed = false;

  @override
  GlobalKey<NavigatorState> get navigatorKey => router.navigatorKey;

  @override
  List<R> get currentConfiguration => untracked(() => router.stack);

  @override
  Widget build(BuildContext context) {
    final entries = untracked(
      () => router._stack.value.toList(growable: false),
    );
    return RouterScope(
      router: router,
      child: Navigator(
        key: navigatorKey,
        pages: [
          for (final entry in entries) _buildPage(entry),
        ],
        onDidRemovePage: router._handleDidRemovePage,
      ),
    );
  }

  Page<Object?> _buildPage(_StackEntry<R> entry) {
    final name =
        router.urlFor?.call(entry.route) ?? entry.route.runtimeType.toString();
    final child = router.builder(entry.route);
    return router.useCupertinoPage
        ? CupertinoPage<Object?>(key: entry.key, name: name, child: child)
        : MaterialPage<Object?>(key: entry.key, name: name, child: child);
  }

  @override
  Future<void> setNewRoutePath(List<R> configuration) async {}

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _unsubscribe();
    super.dispose();
  }
}

class _SignalRouteInformationParser<R> extends RouteInformationParser<List<R>> {
  const _SignalRouteInformationParser(this.initialRoute, this.urlFor);
  final R initialRoute;
  final String Function(R route)? urlFor;

  @override
  Future<List<R>> parseRouteInformation(RouteInformation routeInfo) async => [
    initialRoute,
  ];

  @override
  RouteInformation? restoreRouteInformation(List<R> configuration) {
    final map = urlFor;
    if (map == null || configuration.isEmpty) return null;
    return RouteInformation(uri: Uri.parse(map(configuration.last)));
  }
}

// ============================================================
// 3. SCOPES — router / shell lookup from context
// ============================================================

/// Published by every [SignalRouter]'s delegate above its [Navigator], so the
/// *nearest enclosing* router is always reachable from a screen's context —
/// inside a branch that resolves to the branch router, not the root one.
class RouterScope extends InheritedWidget {
  const RouterScope({super.key, required this.router, required super.child});

  final SignalRouter router;

  static SignalRouter of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RouterScope>();
    assert(scope != null, 'No SignalRouter found above this context.');
    return scope!.router;
  }

  static SignalRouter? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RouterScope>()?.router;

  @override
  bool updateShouldNotify(RouterScope oldWidget) =>
      !identical(oldWidget.router, router);
}

/// Publishes the shell controller (and therefore every branch router) to the
/// subtree. Branch routers are never global — they live here.
class BranchScope extends InheritedWidget {
  const BranchScope({super.key, required this.shell, required super.child});

  final BranchedShellController shell;

  static BranchedShellController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<BranchScope>();
    assert(scope != null, 'No BranchedShell found above this context.');
    return scope!.shell;
  }

  static BranchedShellController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BranchScope>()?.shell;

  @override
  bool updateShouldNotify(BranchScope oldWidget) =>
      !identical(oldWidget.shell, shell);
}

extension SignalRouterContext on BuildContext {
  /// Nearest enclosing router (branch router when inside a [BranchedShell]).
  SignalRouter get router => RouterScope.of(this);

  /// Nearest enclosing router, cast to its route type.
  SignalRouter<R> routerOf<R>() => RouterScope.of(this) as SignalRouter<R>;

  /// Enclosing shell controller.
  BranchedShellController get shell => BranchScope.of(this);

  /// Router for a specific branch — mounts that branch's router on demand,
  /// so you can push into a tab the user hasn't opened yet.
  SignalRouter branchRouter(int branch) =>
      BranchScope.of(this).routerAt(branch);
}

// ============================================================
// 4. SHELL SUBSYSTEM — typed multi-branch navigation
// ============================================================

typedef ShellBuilder = Widget Function(
  BuildContext context,
  int activeBranch,
  Widget branchContent,
  void Function(int branch) switchBranch,
);

/// Declarative description of one branch. The shell owns construction, so no
/// router instance has to exist before the shell is built.
class BranchSpec<R> {
  const BranchSpec({
    required this.initialRoute,
    required this.builder,
    this.guards = const [],
    this.urlFor,
    this.useCupertinoPage = false,
    this.debugLabel,
  });

  final R initialRoute;
  final Widget Function(R route) builder;
  final List<RouteGuard<R>> guards;
  final String Function(R route)? urlFor;
  final bool useCupertinoPage;
  final String? debugLabel;

  SignalRouter<R> createRouter() => SignalRouter<R>(
    initialRoute: initialRoute,
    builder: builder,
    guards: guards,
    urlFor: urlFor,
    useCupertinoPage: useCupertinoPage,
    name: debugLabel ?? 'Branch<$R>',
  );
}

/// Owns the branch routers, the active-branch signal, the per-branch back
/// dispatchers, and the branch visit history. Created once per shell element,
/// reachable via [BranchScope] / `context.shell`.
class BranchedShellController {
  BranchedShellController({
    required this.branches,
    required int initialBranch,
    required this.restoreBranchOnBack,
    required this.resetOnReselect,
  }) : assert(branches.isNotEmpty, 'BranchedShell needs at least one branch'),
       assert(initialBranch >= 0 && initialBranch < branches.length) {
    activeBranch = signal<int>(initialBranch, name: 'BranchedShell.active');
    _routers = List<SignalRouter?>.filled(branches.length, null);
    _history.add(initialBranch);
  }

  final List<BranchSpec> branches;
  final bool restoreBranchOnBack;
  final bool resetOnReselect;

  late final Signal<int> activeBranch;
  late final List<SignalRouter?> _routers;
  final List<ChildBackButtonDispatcher> _dispatchers = [];
  final List<int> _history = [];

  _ShellBackButtonDispatcher? _shellDispatcher;
  bool _disposed = false;

  int get length => branches.length;
  int get index => untracked(() => activeBranch.value);
  bool isMounted(int branch) => _routers[branch] != null;

  ChildBackButtonDispatcher dispatcherAt(int branch) => _dispatchers[branch];

  /// Lazily instantiates the branch router. Safe to call for a branch whose
  /// subtree isn't mounted yet — pushes queue up in the stack signal and
  /// render as soon as the branch is first shown.
  SignalRouter routerAt(int branch) {
    final existing = _routers[branch];
    if (existing != null) return existing;
    final created = branches[branch].createRouter();
    if (_dispatchers.isNotEmpty) {
      created.backButtonDispatcher = _dispatchers[branch];
    }
    _routers[branch] = created;
    return created;
  }

  /// Idempotent — called from build, where the parent [Router] lookup is legal.
  void attach(BackButtonDispatcher Function() parent) {
    if (_disposed || _dispatchers.isNotEmpty) return;

    final shell = _ShellBackButtonDispatcher(parent());
    // A dispatcher must own a callback before children may defer to it, and
    // this callback is exactly the "nothing below handled back" hook.
    shell.addCallback(_handleUnhandledBack);
    _shellDispatcher = shell;

    for (var i = 0; i < branches.length; i++) {
      _dispatchers.add(ChildBackButtonDispatcher(shell));
      _routers[i]?.backButtonDispatcher = _dispatchers[i];
    }
    shell.takePriority();
    _dispatchers[index].takePriority();
  }

  void switchTo(int branch) {
    if (_disposed || branch < 0 || branch >= length) return;
    if (branch == index) {
      if (resetOnReselect) _routers[branch]?._popToRoot();
      return;
    }
    _history.remove(branch);
    _history.add(branch);
    activeBranch.set(branch);
    if (_dispatchers.isNotEmpty) _dispatchers[branch].takePriority();
  }

  void popToRoot([int? branch]) => _routers[branch ?? index]?._popToRoot();

  Future<bool> _handleUnhandledBack() async {
    if (_disposed || !restoreBranchOnBack || _history.length <= 1) return false;
    _history.removeLast();
    final target = _history.last;
    activeBranch.set(target);
    _dispatchers[target].takePriority();
    return true;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;

    final shell = _shellDispatcher;
    if (shell != null) {
      for (final child in _dispatchers) {
        shell.forget(child);
      }
      // Drops the callback, which makes ChildBackButtonDispatcher detach
      // itself from its parent.
      shell.removeCallback(_handleUnhandledBack);
      _shellDispatcher = null;
    }
    _dispatchers.clear();

    for (final router in _routers) {
      router?.dispose();
    }
    activeBranch.dispose();
  }
}

/// Sits between the parent dispatcher and the branch dispatchers so the shell
/// gets the back event only after every branch has declined it.
class _ShellBackButtonDispatcher extends ChildBackButtonDispatcher {
  _ShellBackButtonDispatcher(super.parent);
}

class BranchedShell extends SignalConsumer {
  BranchedShell({
    super.key,
    required this.branches,
    required this.builder,
    this.initialBranch = 0,
    this.restoreBranchOnBack = true,
    this.resetOnReselect = true,
  }) : assert(branches.isNotEmpty, 'BranchedShell needs at least one branch');

  /// Declarative branch descriptions — the shell constructs and owns a router
  /// per branch, lazily, on first visit.
  final List<BranchSpec> branches;
  final ShellBuilder builder;
  final int initialBranch;

  /// Android back on a non-initial branch returns to the previously active
  /// branch instead of falling through to the parent navigator.
  final bool restoreBranchOnBack;

  /// Re-selecting the active branch pops that branch back to its root.
  final bool resetOnReselect;

  static const _controllerSlot = #branchedShellController;

  // Held via `local()`, not plain fields — a parent rebuild can construct a
  // fresh BranchedShell instance at any time, and plain fields would reset
  // (active branch back to 0, routers rebuilt) every time that happened.
  BranchedShellController _controller(BuildContext context) => local(
    context,
    _controllerSlot,
    () => BranchedShellController(
      branches: branches,
      initialBranch: initialBranch,
      restoreBranchOnBack: restoreBranchOnBack,
      resetOnReselect: resetOnReselect,
    ),
  );

  @override
  void dispose(BuildContext context) => _controller(context).dispose();

  @override
  Widget build(BuildContext context) {
    final controller = _controller(context);
    assert(
      controller.length == branches.length,
      'BranchedShell branch count changed after mount; give the shell a new '
      'key instead of mutating the branch list.',
    );
    // Inherited lookup happens here (legal), not in init().
    controller.attach(
      () =>
          Router.maybeOf(context)?.backButtonDispatcher ??
          RootBackButtonDispatcher(),
    );
    return BranchScope(
      shell: controller,
      child: _ShellBody(builder: builder),
    );
  }
}

/// Separate element so the [ShellBuilder]'s context sits *below* [BranchScope]
/// and can therefore resolve `context.shell` / `context.branchRouter(i)`.
class _ShellBody extends SignalConsumer {
  _ShellBody({required this.builder});

  final ShellBuilder builder;

  @override
  Widget build(BuildContext context) {
    final shell = BranchScope.of(context);
    final currentIndex = shell.activeBranch.watch(context);

    final branchContent = IndexedStack(
      index: currentIndex,
      sizing: StackFit.expand,
      children: [
        for (var i = 0; i < shell.length; i++)
          // Lazy: an unvisited branch costs one SizedBox, not a Router +
          // Navigator + full screen subtree. Once visited it stays mounted,
          // so branch state survives switching.
          if (i == currentIndex || shell.isMounted(i))
            _BranchHost(shell: shell, branch: i)
          else
            const SizedBox.shrink(),
      ],
    );

    return builder(context, currentIndex, branchContent, shell.switchTo);
  }
}

class _BranchHost extends StatelessWidget {
  const _BranchHost({required this.shell, required this.branch});

  final BranchedShellController shell;
  final int branch;

  @override
  Widget build(BuildContext context) {
    final router = shell.routerAt(branch);
    return Router(
      routerDelegate: router.routerDelegate,
      backButtonDispatcher: shell.dispatcherAt(branch),
    );
  }
}
