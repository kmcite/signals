import 'dart:async';

import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

// ─── Cubit ──────────────────────────────────────────────────────────

class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0, name: 'CounterCubit');

  void increment() => emit(state + 1);
  void decrement() => emit(state - 1);
}

// ─── Bloc (sealed events + onEvent switch) ──────────────────────────

sealed class CounterEvent extends Object {}

final class Increment extends CounterEvent {}

final class Decrement extends CounterEvent {}

final class IncrementLater extends CounterEvent {}

class CounterBloc extends Bloc<CounterEvent, int> {
  CounterBloc() : super(0, name: 'CounterBloc');

  @override
  FutureOr<void> onEvent(CounterEvent event, Emitter<int> emit) {
    switch (event) {
      case Increment():
        emit(state + 1);
      case Decrement():
        emit(state - 1);
      case IncrementLater():
        // Events are awaited — add() completes when the handler finishes.
        return Future<void>.delayed(
          const Duration(milliseconds: 500),
          () => emit(state + 1),
        );
    }
  }
}

// ─── ReplayCubit (undo/redo) ────────────────────────────────────────

class TextCubit extends ReplayCubit<String> {
  TextCubit() : super('edit me', name: 'TextCubit');

  void setText(String text) => emit(text);
}

class BlocScreen extends StatefulWidget {
  const BlocScreen({super.key});

  @override
  State<BlocScreen> createState() => _BlocScreenState();
}

class _BlocScreenState extends State<BlocScreen> {
  final cubit = CounterCubit();
  final bloc = CounterBloc();
  final textCubit = TextCubit();

  @override
  void dispose() {
    cubit.close();
    bloc.close();
    textCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Cubit / Bloc',
      explanation:
          'Cubit exposes state through protected emit(); state is tracked, so '
          'Watch rebuilds on change. Bloc routes events through onEvent and '
          'add() is awaitable. ReplayCubit adds undo/redo on top.',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cubit', style: Theme.of(context).textTheme.titleSmall),
                Watch(
                  (context) => Text(
                    'state = ${cubit.state}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: cubit.increment,
                      child: const Text('+'),
                    ),
                    OutlinedButton(
                      onPressed: cubit.decrement,
                      child: const Text('-'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bloc', style: Theme.of(context).textTheme.titleSmall),
                Watch(
                  (context) => Text(
                    'state = ${bloc.state}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => bloc.add(Increment()),
                      child: const Text('add(Increment)'),
                    ),
                    OutlinedButton(
                      onPressed: () => bloc.add(Decrement()),
                      child: const Text('add(Decrement)'),
                    ),
                    OutlinedButton(
                      onPressed: () async {
                        await bloc.add(IncrementLater());
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('await add() completed'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        }
                      },
                      child: const Text('await add(IncrementLater)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ReplayCubit (undo/redo)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Watch(
                  (context) => TextFormField(
                    key: ValueKey(textCubit.state),
                    initialValue: textCubit.state,
                    onChanged: textCubit.setText,
                  ),
                ),
                Watch(
                  (context) => Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: textCubit.canUndo ? textCubit.undo : null,
                        icon: const Icon(Icons.undo),
                        label: const Text('undo'),
                      ),
                      OutlinedButton.icon(
                        onPressed: textCubit.canRedo ? textCubit.redo : null,
                        icon: const Icon(Icons.redo),
                        label: const Text('redo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
