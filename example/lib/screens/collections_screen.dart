import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  // Every mutating method (add/remove/sort/...) notifies subscribers.
  final todos = listSignal<String>(['buy milk', 'walk dog'], name: 'todos');
  final tags = setSignal<String>({'work'}, name: 'tags');
  final scores = mapSignal<String, int>({'ada': 3, 'grace': 5}, name: 'scores');

  final _textController = TextEditingController();

  @override
  void dispose() {
    todos.dispose();
    tags.dispose();
    scores.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DemoScaffold(
      title: 'Collections',
      explanation:
          'listSignal, setSignal and mapSignal wrap the standard collection '
          'APIs and notify watchers on every mutation — no manual set() '
          'needed.',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ListSignal',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        decoration: const InputDecoration(hintText: 'new todo'),
                        onSubmitted: (_) => _addTodo(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: _addTodo,
                    ),
                  ],
                ),
                Watch(
                  (context) => Column(
                    children: [
                      for (var i = 0; i < todos.value.length; i++)
                        ListTile(
                          dense: true,
                          title: Text(todos.value[i]),
                          trailing: IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => todos.removeAt(i),
                          ),
                        ),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => todos.sort(),
                      child: const Text('sort()'),
                    ),
                    OutlinedButton(
                      onPressed: () => todos.clear(),
                      child: const Text('clear()'),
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
                  'SetSignal',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Watch(
                  (context) => Wrap(
                    spacing: 8,
                    children: [
                      for (final t in const ['work', 'home', 'urgent', 'fun'])
                        FilterChip(
                          label: Text(t),
                          selected: tags.value.contains(t),
                          onSelected: (on) => on ? tags.add(t) : tags.remove(t),
                        ),
                    ],
                  ),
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
                  'MapSignal',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Watch(
                  (context) => Column(
                    children: [
                      for (final entry in scores.value.entries)
                        ListTile(
                          dense: true,
                          title: Text(entry.key),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: () =>
                                    scores[entry.key] = entry.value - 1,
                              ),
                              Text('${entry.value}'),
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () =>
                                    scores[entry.key] = entry.value + 1,
                              ),
                            ],
                          ),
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

  void _addTodo() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    todos.add(text);
    _textController.clear();
  }
}
