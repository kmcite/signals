/// Reactive collection primitives built on top of [Signal]: [ListSignal],
/// [SetSignal], and [MapSignal].
///
/// Mutations copy-on-write into a fresh collection and notify subscribers once,
/// coalescing cleanly when wrapped in [batch]. Each collection supports the
/// callable `.call()` API for tracked reads and functional updates.
library;

import 'dart:math' as math;

import '../core/reactive_core.dart';

// ─────────────────────────── ListSignal ───────────────────────────

/// A trackable, mutable list. Mutations copy-on-write into a fresh list
/// and notify once, so a batch of writes still coalesces the usual
/// way when wrapped in [batch].
class ListSignal<E> implements ReadonlySignal<List<E>> {
  ListSignal(Iterable<E> initial, {this.name})
    : _storage = Signal<List<E>>(List<E>.of(initial), name: name);

  final String? name;
  final Signal<List<E>> _storage;

  @override
  bool get disposed => _storage.disposed;

  @override
  List<E> get value => _storage.value;

  set value(List<E> next) => _storage.value = List<E>.of(next);

  /// Shorthand for [value] (tracked read): `list()` instead of `list.value`.
  /// When [applier] is passed, applies the function to the current list and writes the result.
  List<E> call([List<E> Function(List<E> current)? applier]) {
    if (applier != null) {
      final next = applier(peek());
      _storage.value = List<E>.of(next);
      return _storage.value;
    }
    return value;
  }

  @override
  List<E> peek() => _storage.peek();

  @override
  Dispose subscribe(void Function(List<E> value) listener) =>
      _storage.subscribe(listener);

  bool set(List<E> next) => _storage.set(List<E>.of(next));

  int get length => peek().length;
  bool get isEmpty => peek().isEmpty;
  bool get isNotEmpty => peek().isNotEmpty;
  E get first => peek().first;
  E get last => peek().last;
  E get single => peek().single;

  E operator [](int index) => peek()[index];

  void operator []=(int index, E element) {
    final list = List<E>.of(peek());
    list[index] = element;
    _storage.set(list);
  }

  void add(E element) {
    final list = List<E>.of(peek())..add(element);
    _storage.set(list);
  }

  void addAll(Iterable<E> iterable) {
    final list = List<E>.of(peek())..addAll(iterable);
    _storage.set(list);
  }

  void insert(int index, E element) {
    final list = List<E>.of(peek())..insert(index, element);
    _storage.set(list);
  }

  void insertAll(int index, Iterable<E> iterable) {
    final list = List<E>.of(peek())..insertAll(index, iterable);
    _storage.set(list);
  }

  bool remove(Object? value) {
    final list = List<E>.of(peek());
    final result = list.remove(value);
    if (result) _storage.set(list);
    return result;
  }

  E removeAt(int index) {
    final list = List<E>.of(peek());
    final removed = list.removeAt(index);
    _storage.set(list);
    return removed;
  }

  E removeLast() {
    final list = List<E>.of(peek());
    final removed = list.removeLast();
    _storage.set(list);
    return removed;
  }

  void removeWhere(bool Function(E element) test) {
    final list = List<E>.of(peek())..removeWhere(test);
    _storage.set(list);
  }

  void retainWhere(bool Function(E element) test) {
    final list = List<E>.of(peek())..retainWhere(test);
    _storage.set(list);
  }

  void sort([int Function(E a, E b)? compare]) {
    final list = List<E>.of(peek())..sort(compare);
    _storage.set(list);
  }

  void shuffle([math.Random? random]) {
    final list = List<E>.of(peek())..shuffle(random);
    _storage.set(list);
  }

  void clear() {
    _storage.set(<E>[]);
  }

  bool contains(Object? element) => peek().contains(element);
  int indexOf(E element, [int start = 0]) => peek().indexOf(element, start);
  int lastIndexOf(E element, [int? start]) =>
      peek().lastIndexOf(element, start);
  List<E> sublist(int start, [int? end]) => peek().sublist(start, end);

  Iterable<T> map<T>(T Function(E e) toElement) => peek().map(toElement);
  Iterable<E> where(bool Function(E element) test) => peek().where(test);
  bool any(bool Function(E element) test) => peek().any(test);
  bool every(bool Function(E element) test) => peek().every(test);
  void forEach(void Function(E element) action) => peek().forEach(action);
  T fold<T>(T initialValue, T Function(T previousValue, E element) combine) =>
      peek().fold(initialValue, combine);
  E reduce(E Function(E value, E element) combine) => peek().reduce(combine);
  List<E> toList({bool growable = true}) => peek().toList(growable: growable);
  Set<E> toSet() => peek().toSet();

  void dispose() => _storage.dispose();
}

ListSignal<E> listSignal<E>(Iterable<E> initial, {String? name}) {
  return ListSignal<E>(initial, name: name);
}

// ─────────────────────────── SetSignal ───────────────────────────

/// A trackable, mutable set. Mutations copy-on-write into a fresh set
/// and notify once.
class SetSignal<E> implements ReadonlySignal<Set<E>> {
  SetSignal(Iterable<E> initial, {this.name})
    : _storage = Signal<Set<E>>(Set<E>.of(initial), name: name);

  final String? name;
  final Signal<Set<E>> _storage;

  @override
  bool get disposed => _storage.disposed;

  @override
  Set<E> get value => _storage.value;

  set value(Set<E> next) => _storage.value = Set<E>.of(next);

  /// Shorthand for [value] (tracked read): `set()` instead of `set.value`.
  /// When [applier] is passed, applies the function to the current set and writes the result.
  Set<E> call([Set<E> Function(Set<E> current)? applier]) {
    if (applier != null) {
      final next = applier(peek());
      _storage.value = Set<E>.of(next);
      return _storage.value;
    }
    return value;
  }

  @override
  Set<E> peek() => _storage.peek();

  @override
  Dispose subscribe(void Function(Set<E> value) listener) =>
      _storage.subscribe(listener);

  bool set(Set<E> next) => _storage.set(Set<E>.of(next));

  int get length => peek().length;
  bool get isEmpty => peek().isEmpty;
  bool get isNotEmpty => peek().isNotEmpty;
  E get first => peek().first;
  E get last => peek().last;
  E get single => peek().single;

  bool add(E value) {
    final set = Set<E>.of(peek());
    final added = set.add(value);
    if (added) _storage.set(set);
    return added;
  }

  void addAll(Iterable<E> elements) {
    final set = Set<E>.of(peek())..addAll(elements);
    _storage.set(set);
  }

  bool remove(Object? value) {
    final set = Set<E>.of(peek());
    final removed = set.remove(value);
    if (removed) _storage.set(set);
    return removed;
  }

  void removeAll(Iterable<Object?> elements) {
    final set = Set<E>.of(peek())..removeAll(elements);
    _storage.set(set);
  }

  void removeWhere(bool Function(E element) test) {
    final set = Set<E>.of(peek())..removeWhere(test);
    _storage.set(set);
  }

  void retainWhere(bool Function(E element) test) {
    final set = Set<E>.of(peek())..retainWhere(test);
    _storage.set(set);
  }

  void retainAll(Iterable<Object?> elements) {
    final set = Set<E>.of(peek())..retainAll(elements);
    _storage.set(set);
  }

  void clear() {
    _storage.set(<E>{});
  }

  bool contains(Object? value) => peek().contains(value);
  bool containsAll(Iterable<Object?> other) => peek().containsAll(other);

  Set<E> union(Set<E> other) => peek().union(other);
  Set<E> intersection(Set<Object?> other) => peek().intersection(other);
  Set<E> difference(Set<Object?> other) => peek().difference(other);

  Iterable<T> map<T>(T Function(E e) toElement) => peek().map(toElement);
  Iterable<E> where(bool Function(E element) test) => peek().where(test);
  bool any(bool Function(E element) test) => peek().any(test);
  bool every(bool Function(E element) test) => peek().every(test);
  void forEach(void Function(E element) action) => peek().forEach(action);
  T fold<T>(T initialValue, T Function(T previousValue, E element) combine) =>
      peek().fold(initialValue, combine);
  E reduce(E Function(E value, E element) combine) => peek().reduce(combine);
  List<E> toList({bool growable = true}) => peek().toList(growable: growable);
  Set<E> toSet() => peek().toSet();

  void dispose() => _storage.dispose();
}

SetSignal<E> setSignal<E>(Iterable<E> initial, {String? name}) {
  return SetSignal<E>(initial, name: name);
}

// ─────────────────────────── MapSignal ───────────────────────────

/// A trackable, mutable map. Mutations copy-on-write into a fresh map
/// and notify once.
class MapSignal<K, V> implements ReadonlySignal<Map<K, V>> {
  MapSignal(Map<K, V> initial, {this.name})
    : _storage = Signal<Map<K, V>>(Map<K, V>.of(initial), name: name);

  final String? name;
  final Signal<Map<K, V>> _storage;

  @override
  bool get disposed => _storage.disposed;

  @override
  Map<K, V> get value => _storage.value;

  set value(Map<K, V> next) => _storage.value = Map<K, V>.of(next);

  /// Shorthand for [value] (tracked read): `map()` instead of `map.value`.
  /// When [applier] is passed, applies the function to the current map and writes the result.
  Map<K, V> call([Map<K, V> Function(Map<K, V> current)? applier]) {
    if (applier != null) {
      final next = applier(peek());
      _storage.value = Map<K, V>.of(next);
      return _storage.value;
    }
    return value;
  }

  @override
  Map<K, V> peek() => _storage.peek();

  @override
  Dispose subscribe(void Function(Map<K, V> value) listener) =>
      _storage.subscribe(listener);

  bool set(Map<K, V> next) => _storage.set(Map<K, V>.of(next));

  int get length => peek().length;
  bool get isEmpty => peek().isEmpty;
  bool get isNotEmpty => peek().isNotEmpty;
  Iterable<K> get keys => peek().keys;
  Iterable<V> get values => peek().values;
  Iterable<MapEntry<K, V>> get entries => peek().entries;

  V? operator [](Object? key) => peek()[key];

  void operator []=(K key, V value) {
    final map = Map<K, V>.of(peek());
    map[key] = value;
    _storage.set(map);
  }

  void addAll(Map<K, V> other) {
    final map = Map<K, V>.of(peek())..addAll(other);
    _storage.set(map);
  }

  void addEntries(Iterable<MapEntry<K, V>> newEntries) {
    final map = Map<K, V>.of(peek())..addEntries(newEntries);
    _storage.set(map);
  }

  V putIfAbsent(K key, V Function() ifAbsent) {
    final map = Map<K, V>.of(peek());
    final result = map.putIfAbsent(key, ifAbsent);
    _storage.set(map);
    return result;
  }

  V update(K key, V Function(V value) update, {V Function()? ifAbsent}) {
    final map = Map<K, V>.of(peek());
    final result = map.update(key, update, ifAbsent: ifAbsent);
    _storage.set(map);
    return result;
  }

  void updateAll(V Function(K key, V value) update) {
    final map = Map<K, V>.of(peek())..updateAll(update);
    _storage.set(map);
  }

  V? remove(Object? key) {
    final map = Map<K, V>.of(peek());
    final removed = map.remove(key);
    _storage.set(map);
    return removed;
  }

  void removeWhere(bool Function(K key, V value) test) {
    final map = Map<K, V>.of(peek())..removeWhere(test);
    _storage.set(map);
  }

  void clear() {
    _storage.set(<K, V>{});
  }

  bool containsKey(Object? key) => peek().containsKey(key);
  bool containsValue(Object? value) => peek().containsValue(value);
  void forEach(void Function(K key, V value) action) => peek().forEach(action);
  Map<K2, V2> map<K2, V2>(
    MapEntry<K2, V2> Function(K key, V value) transform,
  ) => peek().map(transform);

  void dispose() => _storage.dispose();
}

MapSignal<K, V> mapSignal<K, V>(Map<K, V> initial, {String? name}) {
  return MapSignal<K, V>(initial, name: name);
}
