import 'package:flutter_test/flutter_test.dart';
import 'package:signals/collections/collections.dart';
import 'package:signals/core/signals.dart';
import 'package:signals/core/core.dart';

void main() {
  test('ListSignal tracks, mutates, batches', () {
    final list = listSignal<int>([1, 2]);
    var runs = 0;
    final dispose = effect(() {
      list.value;
      runs++;
    });
    expect(runs, 1);
    list.add(3);
    expect(runs, 2);
    batch(() {
      list.add(4);
      list.remove(1);
    });
    expect(runs, 3);
    expect(list.peek(), [2, 3, 4]);
    dispose();
    list.add(5);
    expect(runs, 3);
  });

  test('SetSignal and MapSignal work', () {
    final s = setSignal<int>({1});
    var runs = 0;
    final d1 = effect(() {
      s.value;
      runs++;
    });
    s.add(2);
    s.add(2); // no-op add still notifies? add returns false, no notify
    expect(runs, 2);
    expect(s.peek(), {1, 2});
    d1();

    final m = mapSignal<String, int>({'a': 1});
    var mruns = 0;
    final d2 = effect(() {
      m.value;
      mruns++;
    });
    m['b'] = 2;
    expect(mruns, 2);
    expect(m.peek(), {'a': 1, 'b': 2});
    m.dispose();
    expect(m.disposed, isTrue);
    d2();
  });
}
