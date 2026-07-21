import 'logging_observer.dart';
import 'provider_observer.dart';

/// -----------------------------
/// Lightweight DI (Provider-like) integrated with ProviderObserver
/// -----------------------------

final class Ref {
  final ProviderContainer _container;
  Ref(this._container);

  T call<T>(Provider<T> provider) => _container._resolve(provider);
}

typedef ProviderFactory<T> = T Function(Ref ref);

final class Provider<T> {
  static ProviderObserver? observer = LoggingProviderObserver();
  final ProviderFactory<T> _factory;
  final String name;

  Provider(this._factory, {String? name})
    : name = name ?? 'Provider<${T.toString()}>#${_factory.runtimeType.hashCode}' {
    // notify provider registered
    try {
      observer?.onProviderRegistered(this.name);
    } catch (_) {}
  }
}

Provider<T> provider<T>(ProviderFactory<T> factory, {String? name}) =>
    Provider<T>(factory, name: name);

final class ProviderContainer {
  final _cache = <Provider, Object>{};
  final String name;

  ProviderContainer({String? name})
    : name = name ?? 'ProviderContainer#${DateTime.now().microsecondsSinceEpoch}';

  T _resolve<T>(Provider<T> def) {
    if (_cache.containsKey(def)) {
      final cached = _cache[def];
      // notify static observer about read/cache hit
      try {
        Provider.observer?.onProviderRead(def.name, cached);
      } catch (_) {}
      return cached as T;
    }
    // notify that provider is being created (factory will run)
    try {
      Provider.observer?.onProviderCreated(def.name, null);
    } catch (_) {}
    final value = def._factory(Ref(this));
    _cache[def] = value as Object;
    // notify created with value
    try {
      Provider.observer?.onProviderCreated(def.name, value);
    } catch (_) {}
    // notify read after creation
    try {
      Provider.observer?.onProviderRead(def.name, value);
    } catch (_) {}
    return value;
  }

  T call<T>(Provider<T> def) => _resolve(def);

  /// Dispose a provider instance from this container (if present).
  /// Calls provider disposed observers with the previous value.
  void disposeProvider<T>(Provider<T> def) {
    if (_cache.containsKey(def)) {
      final prev = _cache.remove(def);
      try {
        Provider.observer?.onProviderDisposed(def.name, prev);
      } catch (_) {}
    }
  }

  /// Dispose all providers in this container.
  void disposeAll() {
    final entries = Map<Provider, Object>.from(_cache);
    _cache.clear();
    for (final e in entries.entries) {
      try {
        Provider.observer?.onProviderDisposed(e.key.name, e.value);
      } catch (_) {}
    }
  }
}

/// public global container
final ProviderContainer globalContainer = ProviderContainer(name: 'globalContainer');
