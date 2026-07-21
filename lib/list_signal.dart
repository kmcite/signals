import 'dart:collection';

import 'map_signal.dart';

/// ===============================================================
/// ListSignal
/// ===============================================================

class ListSignal<E> extends CollectionSignal<List<E>> with ListMixin<E> {
  ListSignal([
    Iterable<E> initial = const [],
    String? name,
  ]) : super(
         List<E>.of(initial),
         name: name,
       );

  @override
  List<E> clone() => List<E>.of(value);

  @override
  int get length => value.length;

  @override
  set length(int newLength) {
    if (newLength == value.length) return;

    mutate((list) {
      list.length = newLength;
    });
  }

  @override
  E operator [](int index) => value[index];

  @override
  void operator []=(int index, E element) {
    if (value[index] == element) return;

    mutate((list) {
      list[index] = element;
    });
  }

  @override
  void add(E element) {
    mutate((list) => list.add(element));
  }

  @override
  void addAll(Iterable<E> iterable) {
    if (iterable.isEmpty) return;
    mutate((list) => list.addAll(iterable));
  }

  @override
  bool remove(Object? element) {
    if (!value.contains(element)) return false;

    var removed = false;

    mutate((list) {
      removed = list.remove(element);
    });

    return removed;
  }

  @override
  E removeAt(int index) {
    late E removed;

    mutate((list) {
      removed = list.removeAt(index);
    });

    return removed;
  }

  @override
  void insert(int index, E element) {
    mutate((list) => list.insert(index, element));
  }

  @override
  void clear() {
    if (value.isEmpty) return;
    value = <E>[];
  }
}
