/// Reactive collection primitives built on the core reactive graph:
/// [ListSignal], [SetSignal], and [MapSignal].
///
/// Each collection mixes in [NodeMixin] directly, exactly like [Signal]:
/// reading [value] (or calling the collection) inside a tracking context
/// subscribes the consumer, [peek] reads without subscribing, and mutations
/// copy-on-write into a fresh collection and [notify] once — coalescing
/// cleanly when wrapped in [batch].
library;

import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/core.dart';
import '../core/signals.dart';

// ─────────────────────────── ListSignal ───────────────────────────

/// A trackable, mutable list. Mutations copy-on-write into a fresh list
/// and notify once, so a batch of writes still coalesces the usual
/// way when wrapped in [batch].
class ListSignal<E> with NodeMixin {
  ListSignal(Iterable<E> initial, {String? name})
    : _value = List<E>.of(initial) {
    this.name = name;
  }

  List<E> _value;
  bool _disposed = false;

  /// Whether [dispose] has been called.
  bool get disposed => _disposed;

  /// Tracked read — subscribes the active consumer, if any.
  List<E> get value => link(_value);

  /// Untracked read of the current list.
  List<E> peek() => _value;

  /// Shorthand for [value] (tracked read): `list()` instead of `list.value`.
  /// When [applier] is passed, applies the function to the current list and
  /// writes the result.
  List<E> call([List<E> Function(List<E> current)? applier]) {
    if (applier != null) {
      set(applier(_value));
      return _value;
    }
    return value;
  }

  /// Replace the current list with a copy of [next] and notify subscribers.
  void set(List<E> next) {
    _value = List<E>.of(next);
    notify();
  }

  /// Run [listener] now and again on every change. Returns an unsubscribe
  /// callback (see [effect]).
  VoidCallback subscribe(void Function(List<E> value) listener) =>
      effect(() => listener(value));

  int get length => _value.length;
  bool get isEmpty => _value.isEmpty;
  bool get isNotEmpty => _value.isNotEmpty;
  E get first => _value.first;
  E get last => _value.last;
  E get single => _value.single;

  E operator [](int index) => _value[index];

  void operator []=(int index, E element) {
    final list = List<E>.of(_value);
    list[index] = element;
    _value = list;
    notify();
  }

  void add(E element) {
    _value = List<E>.of(_value)..add(element);
    notify();
  }

  void addAll(Iterable<E> iterable) {
    _value = List<E>.of(_value)..addAll(iterable);
    notify();
  }

  void insert(int index, E element) {
    _value = List<E>.of(_value)..insert(index, element);
    notify();
  }

  void insertAll(int index, Iterable<E> iterable) {
    _value = List<E>.of(_value)..insertAll(index, iterable);
    notify();
  }

  bool remove(Object? value) {
    final list = List<E>.of(_value);
    final result = list.remove(value);
    if (result) {
      _value = list;
      notify();
    }
    return result;
  }

  E removeAt(int index) {
    final list = List<E>.of(_value);
    final removed = list.removeAt(index);
    _value = list;
    notify();
    return removed;
  }

  E removeLast() {
    final list = List<E>.of(_value);
    final removed = list.removeLast();
    _value = list;
    notify();
    return removed;
  }

  void removeWhere(bool Function(E element) test) {
    _value = List<E>.of(_value)..removeWhere(test);
    notify();
  }

  void retainWhere(bool Function(E element) test) {
    _value = List<E>.of(_value)..retainWhere(test);
    notify();
  }

  void sort([int Function(E a, E b)? compare]) {
    _value = List<E>.of(_value)..sort(compare);
    notify();
  }

  void shuffle([math.Random? random]) {
    _value = List<E>.of(_value)..shuffle(random);
    notify();
  }

  void clear() {
    _value = <E>[];
    notify();
  }

  bool contains(Object? element) => _value.contains(element);
  int indexOf(E element, [int start = 0]) => _value.indexOf(element, start);
  int lastIndexOf(E element, [int? start]) => _value.lastIndexOf(element, start);
  List<E> sublist(int start, [int? end]) => _value.sublist(start, end);

  Iterable<T> map<T>(T Function(E e) toElement) => _value.map(toElement);
  Iterable<E> where(bool Function(E element) test) => _value.where(test);
  bool any(bool Function(E element) test) => _value.any(test);
  bool every(bool Function(E element) test) => _value.every(test);
  void forEach(void Function(E element) action) => _value.forEach(action);
  T fold<T>(T initialValue, T Function(T previousValue, E element) combine) =>
      _value.fold(initialValue, combine);
  E reduce(E Function(E value, E element) combine) => _value.reduce(combine);
  List<E> toList({bool growable = true}) => _value.toList(growable: growable);
  Set<E> toSet() => _value.toSet();

  /// Sever all dependency edges and mark this signal disposed.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}

ListSignal<E> listSignal<E>(Iterable<E> initial, {String? name}) {
  return ListSignal<E>(initial, name: name);
}

// ─────────────────────────── SetSignal ───────────────────────────

/// A trackable, mutable set. Mutations copy-on-write into a fresh set
/// and notify once.
class SetSignal<E> with NodeMixin {
  SetSignal(Iterable<E> initial, {String? name}) : _value = Set<E>.of(initial) {
    this.name = name;
  }

  Set<E> _value;
  bool _disposed = false;

  /// Whether [dispose] has been called.
  bool get disposed => _disposed;

  /// Tracked read — subscribes the active consumer, if any.
  Set<E> get value => link(_value);

  /// Untracked read of the current set.
  Set<E> peek() => _value;

  /// Shorthand for [value] (tracked read): `set()` instead of `set.value`.
  /// When [applier] is passed, applies the function to the current set and
  /// writes the result.
  Set<E> call([Set<E> Function(Set<E> current)? applier]) {
    if (applier != null) {
      set(applier(_value));
      return _value;
    }
    return value;
  }

  /// Replace the current set with a copy of [next] and notify subscribers.
  void set(Set<E> next) {
    _value = Set<E>.of(next);
    notify();
  }

  /// Run [listener] now and again on every change. Returns an unsubscribe
  /// callback (see [effect]).
  VoidCallback subscribe(void Function(Set<E> value) listener) =>
      effect(() => listener(value));

  int get length => _value.length;
  bool get isEmpty => _value.isEmpty;
  bool get isNotEmpty => _value.isNotEmpty;
  E get first => _value.first;
  E get last => _value.last;
  E get single => _value.single;

  bool add(E value) {
    final next = Set<E>.of(_value);
    final added = next.add(value);
    if (added) {
      _value = next;
      notify();
    }
    return added;
  }

  void addAll(Iterable<E> elements) {
    _value = Set<E>.of(_value)..addAll(elements);
    notify();
  }

  bool remove(Object? value) {
    final next = Set<E>.of(_value);
    final removed = next.remove(value);
    if (removed) {
      _value = next;
      notify();
    }
    return removed;
  }

  void removeAll(Iterable<Object?> elements) {
    _value = Set<E>.of(_value)..removeAll(elements);
    notify();
  }

  void removeWhere(bool Function(E element) test) {
    _value = Set<E>.of(_value)..removeWhere(test);
    notify();
  }

  void retainWhere(bool Function(E element) test) {
    _value = Set<E>.of(_value)..retainWhere(test);
    notify();
  }

  void retainAll(Iterable<Object?> elements) {
    _value = Set<E>.of(_value)..retainAll(elements);
    notify();
  }

  void clear() {
    _value = <E>{};
    notify();
  }

  bool contains(Object? value) => _value.contains(value);
  bool containsAll(Iterable<Object?> other) => _value.containsAll(other);

  Set<E> union(Set<E> other) => _value.union(other);
  Set<E> intersection(Set<Object?> other) => _value.intersection(other);
  Set<E> difference(Set<Object?> other) => _value.difference(other);

  Iterable<T> map<T>(T Function(E e) toElement) => _value.map(toElement);
  Iterable<E> where(bool Function(E element) test) => _value.where(test);
  bool any(bool Function(E element) test) => _value.any(test);
  bool every(bool Function(E element) test) => _value.every(test);
  void forEach(void Function(E element) action) => _value.forEach(action);
  T fold<T>(T initialValue, T Function(T previousValue, E element) combine) =>
      _value.fold(initialValue, combine);
  E reduce(E Function(E value, E element) combine) => _value.reduce(combine);
  List<E> toList({bool growable = true}) => _value.toList(growable: growable);
  Set<E> toSet() => _value.toSet();

  /// Sever all dependency edges and mark this signal disposed.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}

SetSignal<E> setSignal<E>(Iterable<E> initial, {String? name}) {
  return SetSignal<E>(initial, name: name);
}

// ─────────────────────────── MapSignal ───────────────────────────

/// A trackable, mutable map. Mutations copy-on-write into a fresh map
/// and notify once.
class MapSignal<K, V> with NodeMixin, MapMixin<K, V> {
  MapSignal(Map<K, V> initial, {String? name})
    : _value = Map<K, V>.of(initial) {
    this.name = name;
  }

  Map<K, V> _value;
  bool _disposed = false;

  /// Whether [dispose] has been called.
  bool get disposed => _disposed;

  /// Tracked read — subscribes the active consumer, if any.
  Map<K, V> get value => link(_value);

  /// Untracked read of the current map.
  Map<K, V> peek() => _value;

  /// Shorthand for [value] (tracked read): `map()` instead of `map.value`.
  /// When [applier] is passed, applies the function to the current map and
  /// writes the result.
  Map<K, V> call([Map<K, V> Function(Map<K, V> current)? applier]) {
    if (applier != null) {
      set(applier(_value));
      return _value;
    }
    return value;
  }

  /// Replace the current map with a copy of [next] and notify subscribers.
  void set(Map<K, V> next) {
    _value = Map<K, V>.of(next);
    notify();
  }

  /// Run [listener] now and again on every change. Returns an unsubscribe
  /// callback (see [effect]).
  VoidCallback subscribe(void Function(Map<K, V> value) listener) =>
      effect(() => listener(value));

  @override
  int get length => _value.length;
  bool get isEmpty => _value.isEmpty;
  bool get isNotEmpty => _value.isNotEmpty;
  @override
  Iterable<K> get keys => _value.keys;
  Iterable<V> get values => _value.values;
  Iterable<MapEntry<K, V>> get entries => _value.entries;

  @override
  V? operator [](Object? key) => _value[key];

  @override
  void operator []=(K key, V value) {
    final map = Map<K, V>.of(_value);
    map[key] = value;
    _value = map;
    notify();
  }

  void addAll(Map<K, V> other) {
    _value = Map<K, V>.of(_value)..addAll(other);
    notify();
  }

  void addEntries(Iterable<MapEntry<K, V>> newEntries) {
    _value = Map<K, V>.of(_value)..addEntries(newEntries);
    notify();
  }

  V putIfAbsent(K key, V Function() ifAbsent) {
    final map = Map<K, V>.of(_value);
    final result = map.putIfAbsent(key, ifAbsent);
    _value = map;
    notify();
    return result;
  }

  V update(K key, V Function(V value) update, {V Function()? ifAbsent}) {
    final map = Map<K, V>.of(_value);
    final result = map.update(key, update, ifAbsent: ifAbsent);
    _value = map;
    notify();
    return result;
  }

  void updateAll(V Function(K key, V value) update) {
    _value = Map<K, V>.of(_value)..updateAll(update);
    notify();
  }

  @override
  V? remove(Object? key) {
    final map = Map<K, V>.of(_value);
    final removed = map.remove(key);
    _value = map;
    notify();
    return removed;
  }

  void removeWhere(bool Function(K key, V value) test) {
    _value = Map<K, V>.of(_value)..removeWhere(test);
    notify();
  }

  @override
  void clear() {
    _value = <K, V>{};
    notify();
  }

  bool containsKey(Object? key) => _value.containsKey(key);
  bool containsValue(Object? value) => _value.containsValue(value);
  void forEach(void Function(K key, V value) action) => _value.forEach(action);
  Map<K2, V2> map<K2, V2>(
    MapEntry<K2, V2> Function(K key, V value) transform,
  ) => _value.map(transform);

  /// Sever all dependency edges and mark this signal disposed.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}

MapSignal<K, V> mapSignal<K, V>(Map<K, V> initial, {String? name}) {
  return MapSignal<K, V>(initial, name: name);
}
