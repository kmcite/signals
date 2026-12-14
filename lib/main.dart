// ─── APP STATE (Sources) ─────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:signals/core/core.dart';
import 'package:signals/debug/debug.dart';
import 'package:signals/riverpod/riverpod.dart';
import 'package:signals/signal_consumer/signal_consumer.dart';

class CounterNotifier extends Node {
  int _value = 0;
  int get value => link(_value);
  set value(int v) {
    if (_value != v) {
      _value = v;
      notify();
    }
  }

  @override
  String get name => 'Counter';
}

class DarkNotifier extends Node {
  bool _value = true;
  bool get value => link(_value);
  set value(bool v) {
    if (_value != v) {
      _value = v;
      notify();
    }
  }
}

class QueryNotifier extends Node {
  String _value = 'Hello';
  String get value => link(_value);
  void onQueryChanged(String newValue) {
    if (_value != newValue) {
      _value = newValue;
      notify();
    }
  }
}

// ─── MAIN APP ─────────────────────────────────────────────────────────

void main() => runApp(
  ProviderScope(
    child: DebugOverlay(
      child: const Application(),
    ),
  ),
);

class Application extends SignalConsumer {
  const Application({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: .light(),
      darkTheme: .dark(),
      themeMode: darkProvider(context).value ? .dark : .light,
      home: Scaffold(
        appBar: AppBar(
          title: Text(counterProvider(context).value.toString()),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            counterProvider(context).value++;
          },
        ),
      ),
    );
  }
}

final counterProvider = provider((f) => CounterNotifier());
final darkProvider = provider((f) => DarkNotifier());
