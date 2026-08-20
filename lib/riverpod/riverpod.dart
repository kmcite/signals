/// Minimal Riverpod-style dependency injection: a [Provider] is a factory
/// keyed by identity, resolved and cached per [ProviderContainer]. Wrap a
/// widget subtree in [ProviderScope] to own a container; nested scopes
/// reuse an ancestor's cached instance before creating their own, and
/// [Override] lets a scope substitute a value for testing/composition.
library;

import 'dart:async' show StreamController;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../observer/system_observer.dart';

typedef ProviderFactory<T> = T Function(BuildContext context);

final class Provider<T> {
  final ProviderFactory<T> _factory;
  final String name;

  Provider(this._factory, {String? name}) : name = name ?? 'Provider<$T>';

  /// single call site — works because `call` is a *class* member
  T call(BuildContext context) =>
      ProviderContainer.of(context)._resolve<T>(this);

  Override overrideWith(T value) => Override._(this, value);
}

Provider<T> provider<T>(ProviderFactory<T> f, {String? name}) =>
    Provider<T>(f, name: name);

final class Override {
  final Provider provider;
  final Object? value;
  const Override._(this.provider, this.value);
}

/// Marker wrapper so we know which cache entries were injected via
/// [Override] (not owned, must not be disposed by this container) vs
/// created locally by a factory (owned, must be disposed).
final class _CacheEntry {
  final Object? value;
  final bool owned;
  const _CacheEntry(this.value, {required this.owned});
}

/// -----------------------------
/// Container (owned by a scope element, not a global)
/// -----------------------------
final class ProviderContainer {
  final ProviderContainer? parent;
  final String name;
  final _cache = <Provider, _CacheEntry>{};

  // Debug-only: tracks every container a given Provider identity has been
  // resolved/created in, so we can warn if a supposedly-singleton provider
  // gets created in more than one place (fix #4).
  static final Map<Provider, Set<ProviderContainer>> _debugCreationSites = {};

  bool _disposed = false;

  ProviderContainer({
    this.parent,
    String? name,
    List<Override> overrides = const [],
  }) : name = name ?? 'container#${identityHashCode(overrides)}' {
    for (final o in overrides) {
      _cache[o.provider] = _CacheEntry(o.value, owned: false);
    }
  }

  // Resolved lazily, fresh, on every call — see fix #7.
  BuildContext? _scopeContext;

  static ProviderContainer of(BuildContext context) {
    final el = context.getElementForInheritedWidgetOfExactType<_ScopeMarker>();
    if (el == null) {
      throw StateError(
        'ProviderContainer.of() called with a context that has no '
        'ProviderScope above it. Wrap this subtree in a ProviderScope.',
      );
    }
    return (el.widget as _ScopeMarker).container;
  }

  T _resolve<T>(Provider<T> def) {
    if (_disposed) {
      throw StateError(
        'Tried to resolve "${def.name}" on container "$name" after it was '
        'disposed.',
      );
    }

    final local = _cache[def];
    if (local != null) return local.value as T;

    // reuse an ancestor instance if one already exists
    for (var c = parent; c != null; c = c.parent) {
      final found = c._cache[def];
      if (found != null) return found.value as T;
    }

    // create here, with THIS scope's context
    final ctx = _scopeContext;
    if (ctx == null) {
      throw StateError(
        'Container "$name" has no context yet — provider "${def.name}" '
        'was resolved before the ProviderScope finished building.',
      );
    }

    if (kDebugMode) {
      final sites = _debugCreationSites.putIfAbsent(def, () => {});
      sites.add(this);
      if (sites.length > 1) {
        debugPrint(
          'Warning: provider "${def.name}" has been created in '
          '${sites.length} different containers (${sites.map((c) => c.name).join(", ")}). '
          'If it is meant to be a singleton, make sure it is resolved from '
          'a shared ancestor scope before nested scopes request it.',
        );
      }
    }

    final value = def._factory(ctx);
    _cache[def] = _CacheEntry(value, owned: true);
    SystemObserver.instance?.onProviderCreate(def, value);
    return value;
  }

  void disposeAll() {
    _disposed = true;
    for (final entry in _cache.values) {
      // Only dispose values this container actually created — never
      // something injected via overrideWith(), which some other owner
      // is responsible for (fix #3).
      if (!entry.owned) continue;
      final v = entry.value;
      if (v is ChangeNotifier) {
        v.dispose();
      } else if (v is ChangeNotifier Function()) {
        // no-op placeholder to keep type promotion happy in case of
        // future variants; real dispatch happens below.
      } else if (v is StreamController) {
        v.close();
      } else if (v is Sink) {
        v.close();
      } else {
        // Fallback: duck-type anything exposing a no-arg dispose()/close()
        // so custom classes aren't silently leaked (fix #5).
        try {
          (v as dynamic).dispose();
        } catch (_) {
          try {
            (v as dynamic).close();
          } catch (_) {
            // genuinely not disposable — fine.
          }
        }
      }
    }
    _cache.clear();
    SystemObserver.instance?.onProviderDispose(this);
  }
}

/// -----------------------------
/// Scope
/// -----------------------------
class ProviderScope extends StatefulWidget {
  final Widget child;
  final List<Override> overrides;
  const ProviderScope({
    super.key,
    required this.child,
    this.overrides = const [],
  });

  @override
  State<ProviderScope> createState() => _ProviderScopeState();
}

class _ProviderScopeState extends State<ProviderScope> {
  late final ProviderContainer _container;

  @override
  void initState() {
    super.initState();
    final parentEl = context
        .getElementForInheritedWidgetOfExactType<_ScopeMarker>();
    _container = ProviderContainer(
      parent: (parentEl?.widget as _ScopeMarker?)?.container,
      overrides: widget.overrides,
    );
  }

  @override
  void didUpdateWidget(ProviderScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Fix #1: overrides are fixed for the lifetime of the container.
    // A container can't safely be reconfigured in place (already-resolved
    // providers may depend on the old override values), so surface this
    // loudly in debug instead of silently ignoring the change.
    if (!listEquals(oldWidget.overrides, widget.overrides)) {
      assert(
        false,
        'ProviderScope.overrides changed after the scope was created. '
        'Overrides are fixed at construction time — give the ProviderScope '
        'a new key to force recreation instead of mutating overrides.',
      );
      if (kDebugMode) {
        debugPrint(
          'Warning: ProviderScope "${_container.name}" received new '
          'overrides on rebuild; they will NOT be applied. Use a new key '
          'to force recreation if you need this.',
        );
      }
    }
  }

  @override
  void dispose() {
    _container.disposeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ScopeMarker(
    container: _container,
    child: Builder(
      builder: (inner) {
        // Fix #7: set fresh on every build rather than `??=` once. If the
        // Builder's element is ever destroyed/recreated (e.g. this widget
        // gets refactored later), stale contexts won't linger.
        _container._scopeContext = inner;
        return widget.child;
      },
    ),
  );
}

class _ScopeMarker extends InheritedWidget {
  final ProviderContainer container;
  const _ScopeMarker({required this.container, required super.child});

  @override
  bool updateShouldNotify(_ScopeMarker old) => container != old.container;
}
