import 'dart:collection';

import 'map_signal.dart';

/// ===============================================================
/// SetSignal
/// ===============================================================

class SetSignal<E> extends CollectionSignal<Set<E>> with SetMixin<E> {
  SetSignal([
    Iterable<E> initial = const {},
    String? name,
  ]) : super(
         Set<E>.of(initial),
         name: name,
       );

  @override
  Set<E> clone() => Set<E>.of(value);

  @override
  Iterator<E> get iterator => value.iterator;

  @override
  int get length => value.length;

  @override
  bool contains(Object? element) => value.contains(element);

  @override
  E? lookup(Object? element) => value.lookup(element);

  @override
  Set<E> toSet() => Set<E>.of(value);

  @override
  bool add(E element) {
    if (value.contains(element)) return false;

    mutate((set) {
      set.add(element);
    });

    return true;
  }

  @override
  bool remove(Object? element) {
    if (!value.contains(element)) return false;

    var removed = false;

    mutate((set) {
      removed = set.remove(element);
    });

    return removed;
  }

  @override
  void clear() {
    if (value.isEmpty) return;
    value = <E>{};
  }

  void addAll(Iterable<E> elements) {
    if (elements.isEmpty) return;
    mutate((set) => set.addAll(elements));
  }

  void retainWhere(bool Function(E element) test) {
    mutate((set) => set.retainWhere(test));
  }

  void removeWhere(bool Function(E element) test) {
    mutate((set) => set.removeWhere(test));
  }
}
