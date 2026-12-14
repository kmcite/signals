/// Minimal Riverpod-style dependency injection: a [Provider] is a factory
/// keyed by identity, resolved and cached per [ProviderContainer]. Wrap a
/// widget subtree in [ProviderScope] to own a container; nested scopes
/// reuse an ancestor's cached instance before creating their own, and
/// [Override] lets a scope substitute a value for testing/composition.
library;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

typedef Create<T> = T Function(BuildContext context);

class Provider<T> {
  Provider(
    this._factory, {
    String? name,
  }) : name = name ?? 'Provider<$T>';

  final Create<T> _factory;

  /// Debug name shown in overlay / error messages.
  final String name;

  /// Resolve this provider from [context] (same as `context(provider)`).
  T call(BuildContext context) => context(this);
}

class LazyProvider<T> extends Provider<T> {
  LazyProvider({String? name})
      : super(
          (_) => throw UnimplementedError(
            'LazyProvider has no factory — supply an Override in ProviderScope.',
          ),
          name: name ?? 'LazyProvider<$T>',
        );

  Override<T> override(T value) => Override(this, value);
}

Provider<T> provider<T>(Create<T> create, {String? name}) =>
    Provider<T>(create, name: name);

LazyProvider<T> lazyProvider<T>({String? name}) => LazyProvider<T>(name: name);

typedef Override<T> = MapEntry<Provider<T>, T>;

/// -----------------------------
/// Container (per scope)
/// -----------------------------
class ProviderContainer {
  ProviderContainer(this.overrides) {
    for (final override in overrides) {
      _instances[override.key] = override.value;
    }
  }

  final List<Override> overrides;
  final _instances = <Provider, dynamic>{};

  /// Resolved overrides and lazily-created instances (debug / introspection).
  Map<Provider, dynamic> get container => Map.unmodifiable(_instances);

  /// Returns a cached or override value from this container only.
  T? readCached<T>(Provider<T> key) {
    if (!_instances.containsKey(key)) return null;
    return _instances[key] as T;
  }

  /// Replaces override entries when a [ProviderScope] rebuilds with new overrides.
  void applyOverrides(List<Override> next) {
    for (final entry in next) {
      _instances[entry.key] = entry.value;
    }
  }

  /// Creates via [key]'s factory when absent, stores the result, and returns it.
  T readOrCreate<T>(Provider<T> key, BuildContext context) {
    final existing = readCached<T>(key);
    if (existing != null) return existing;
    final created = key._factory(context);
    _instances[key] = created;
    return created;
  }
}

/// -----------------------------
/// Scope
/// -----------------------------

/// Every [ProviderContainer] owned by a mounted [ProviderScope]. The debug
/// UI enumerates these to inspect per-scope cached providers.
final debugProviderContainers = <ProviderContainer>[];

class ProviderScope extends InheritedWidget {
  ProviderScope({
    super.key,
    this.overrides = const [],
    required super.child,
  }) : providerContainer = ProviderContainer(overrides) {
    debugProviderContainers.add(providerContainer);
  }

  final List<Override> overrides;
  final ProviderContainer providerContainer;

  @override
  bool updateShouldNotify(ProviderScope oldWidget) => false;

  @override
  InheritedElement createElement() => _ProviderScopeElement(this);
}

class _ProviderScopeElement extends InheritedElement {
  _ProviderScopeElement(super.widget);

  @override
  void update(ProviderScope newWidget) {
    super.update(newWidget);
    final oldWidget = widget as ProviderScope;
    if (!listEquals(oldWidget.overrides, newWidget.overrides)) {
      newWidget.providerContainer.applyOverrides(newWidget.overrides);
    }
  }

  @override
  void unmount() {
    debugProviderContainers.remove((widget as ProviderScope).providerContainer);
    super.unmount();
  }
}

extension ProviderExtension on BuildContext {
  /// Resolves [key] from the nearest [ProviderScope] upward.
  ///
  /// Walks ancestor scopes for a cached value or override first; if none
  /// exists, lazily creates once in the nearest scope and caches it there.
  T call<T>(Provider<T> key) {
    final nearest = dependOnInheritedWidgetOfExactType<ProviderScope>();
    if (nearest == null) {
      throw StateError(
        'Provider<${key.name}> read with no ProviderScope ancestor. '
        'Wrap the app in ProviderScope.',
      );
    }

    Object? hit;
    visitAncestorElements((element) {
      if (element.widget is! ProviderScope) return true;
      final cached = (element.widget as ProviderScope)
          .providerContainer
          .readCached<T>(key);
      if (cached != null) {
        hit = cached;
        return false;
      }
      return true;
    });

    if (hit != null) return hit as T;

    return nearest.providerContainer.readOrCreate(key, this);
  }
}