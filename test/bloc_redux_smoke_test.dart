import 'package:flutter_test/flutter_test.dart';
import 'package:signals/bloc/bloc.dart';
import 'package:signals/redux/redux.dart';

sealed class CounterEvent {}
final class Increment extends CounterEvent {}
final class Decrement extends CounterEvent {}

class CounterBloc extends Bloc<CounterEvent, int> {
  CounterBloc() : super(0);

  @override
  void onEvent(CounterEvent event, Emitter<int> emit) => emit(switch (event) {
        Increment() => state + 1,
        Decrement() => state - 1,
      });
}

void main() {
  test('Cubit emit/state/listen/select', () {
    final c = _IntCubit(0);
    final seen = <int>[];
    c.listen(seen.add);
    c.emit(1);
    c.emit(2);
    expect(c.state, 2);
    expect(seen, [1, 2]);
    expect(c.select((s) => s.isEven, cacheKey: 'even').value, isTrue);
    c.close();
    expect(c.isClosed, isTrue);
  });

  test('Bloc dispatch + transitions + replay', () async {
    final bloc = _ReplayCounterBloc();
    await bloc.add(Increment());
    await bloc.add(Increment());
    await bloc.add(Decrement());
    expect(bloc.state, 1);
    expect(bloc.canUndo, isTrue);
    bloc.undo();
    expect(bloc.state, 2);
    bloc.redo();
    expect(bloc.state, 1);
    bloc.close();
  });

  test('ReduxStore dispatch/select/middleware', () async {
    final log = <String>[];
    final store = reduxStore<int, String>(
      0,
      (s, a) => a == 'inc' ? s + 1 : s,
      middleware: [
        (store, action, next) {
          log.add(action);
          return next(action);
        },
      ],
    );
    await store.dispatch('inc');
    store('inc');
    expect(store.state, 2);
    expect(log, ['inc', 'inc']);
    expect(store.select((s) => s * 10, cacheKey: 'x10').value, 20);
    var runs = 0;
    final unsub = store.subscribe((_) => runs++);
    store.dispatch('inc');
    expect(runs, greaterThan(1));
    unsub();
    store.dispose();
    expect(store.disposed, isTrue);
  });
}

class _IntCubit extends Cubit<int> {
  _IntCubit(super.initialState);
  @override
  void emit(int newState) => super.emit(newState);
}

class _ReplayCounterBloc extends Bloc<CounterEvent, int> with ReplayMixin<int> {
  _ReplayCounterBloc() : super(0);

  @override
  void onEvent(CounterEvent event, Emitter<int> emit) => emit(switch (event) {
        Increment() => state + 1,
        Decrement() => state - 1,
      });
}
