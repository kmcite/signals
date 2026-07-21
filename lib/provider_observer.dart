/// Provider lifecycle observer interface.
/// Client code can set `Provider.observer = MyProviderObserver();`
abstract class ProviderObserver {
  /// Called when a Provider definition is registered/constructed.
  void onProviderRegistered(String providerName) {}

  /// Called when a Provider instance is created (factory executed).
  void onProviderCreated(String providerName, Object? value) {}

  /// Called when a Provider value is read/resolved (cache hit or created).
  void onProviderRead(String providerName, Object? value) {}

  /// Called when a Provider is disposed/removed from container.
  void onProviderDisposed(String providerName, Object? previousValue) {}
}
