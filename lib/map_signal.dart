import 'dart:collection';

import 'package:meta/meta.dart';

import 'signal.dart';

/// ===============================================================
/// CollectionSignal
/// ===============================================================

abstract class CollectionSignal<T> extends Signal<T> {
  CollectionSignal(
    super.value, {
    super.name,
  });

  @protected
  T clone();

  @protected
  void mutate(void Function(T value) mutation) {
    final copy = clone();
    mutation(copy);
    value = copy;
  }
}

/// ===============================================================
/// MapSignal
/// ===============================================================

class MapSignal<K, V> extends CollectionSignal<Map<K, V>> with MapMixin<K, V> {
  MapSignal([
    Map<K, V>? initial,
    String? name,
  ]) : super(
         initial == null ? <K, V>{} : Map<K, V>.of(initial),
         name: name,
       );

  @override
  Map<K, V> clone() => Map<K, V>.of(value);

  @override
  Iterable<K> get keys => value.keys;

  @override
  V? operator [](Object? key) => value[key];

  @override
  void operator []=(K key, V newValue) {
    if (value[key] == newValue && value.containsKey(key)) return;

    mutate((map) {
      map[key] = newValue;
    });
  }

  @override
  V? remove(Object? key) {
    if (!value.containsKey(key)) return null;

    V? removed;

    mutate((map) {
      removed = map.remove(key);
    });

    return removed;
  }

  @override
  void clear() {
    if (value.isEmpty) return;
    value = <K, V>{};
  }

  void addAll(Map<K, V> other) {
    if (other.isEmpty) return;
    mutate((map) => map.addAll(other));
  }

  void updateAllValues(V Function(K key, V value) updater) {
    if (value.isEmpty) return;
    mutate((map) => map.updateAll(updater));
  }
}
