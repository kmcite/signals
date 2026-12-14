import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

import 'core_screen.dart';

/// One token per piece of scoped state. There is NO global fallback: a token
/// must be provided with `.scope(...)` before anything reads it.
final cartScope = treeScope<Map<String, int>>(name: 'cart');

/// Scoped per product row — the classic "row pattern": each row provides its
/// own product id, so the row's buttons know which item they act on without
/// threading the id through every widget constructor.
final productScope = treeScope<String>(name: 'product');

const catalog = {
  'apple': 0.99,
  'banana': 0.59,
  'cherry': 2.49,
  'dragonfruit': 4.99,
};

class TreeScopingScreen extends StatelessWidget {
  const TreeScopingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Provide the cart to the whole screen.
    return cartScope.scope(
      stateOverride: () => <String, int>{},
      builder: (context) => DemoScaffold(
        title: 'Tree scoping (shop)',
        explanation:
            'treeScope creates a token; .scope() provides a Signal for a '
            'subtree. token(context) reads it tracked (rebuilds on change), '
            'token.set/update mutate it, and nested scopes shadow outer ones '
            '— each product row scopes its own product id.',
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Catalog'),
                  SizedBox(height: 8),
                  // Each row scopes its product id.
                  _ProductRow(product: 'apple'),
                  _ProductRow(product: 'banana'),
                  _ProductRow(product: 'cherry'),
                  _ProductRow(product: 'dragonfruit'),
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
                  const _CartSummary(),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) => OutlinedButton(
                      onPressed: () => cartScope.set(context, {}),
                      child: const Text('clear cart'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              // Nested scope: this preview cart SHADOWS the outer cart, so
              // changes here never touch the real one.
              child: cartScope.scope(
                stateOverride: () => {'apple': 10},
                builder: (context) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nested scope (shadowed cart preview)',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Watch(
                      (context) => Text('preview cart: ${cartScope(context)}'),
                    ),
                    OutlinedButton(
                      onPressed: () => cartScope.update(
                        context,
                        (cart) => {...cart, 'banana': 3},
                      ),
                      child: const Text('add bananas to preview only'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product});

  final String product;

  @override
  Widget build(BuildContext context) {
    // The row pattern: provide the product id to everything below.
    return productScope.scope(
      stateOverride: () => product,
      builder: (context) => const ListTile(
        dense: true,
        title: _ProductName(),
        trailing: _QuantityControls(),
      ),
    );
  }
}

class _ProductName extends StatelessWidget {
  const _ProductName();

  @override
  Widget build(BuildContext context) {
    final product = context.watch(productScope);
    return Text('$product — \$${catalog[product]!.toStringAsFixed(2)}');
  }
}

class _QuantityControls extends StatelessWidget {
  const _QuantityControls();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: () {
            final product = productScope.read(context); // untracked read
            cartScope.update(context, (cart) {
              final next = {...cart};
              final qty = (next[product] ?? 0) - 1;
              qty <= 0 ? next.remove(product) : next[product] = qty;
              return next;
            });
          },
        ),
        Watch((context) {
          final product = productScope(context); // tracked read
          final cart = cartScope(context);
          return Text('${cart[product] ?? 0}');
        }),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          onPressed: () {
            final product = productScope.read(context);
            cartScope.update(
              context,
              (cart) => {...cart, product: (cart[product] ?? 0) + 1},
            );
          },
        ),
      ],
    );
  }
}

class _CartSummary extends StatelessWidget {
  const _CartSummary();

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final cart = cartScope(context);
      final total = cart.entries.fold<double>(
        0,
        (sum, e) => sum + catalog[e.key]! * e.value,
      );
      return Text(
        cart.isEmpty
            ? 'Cart is empty'
            : 'Cart: $cart\ntotal: \$${total.toStringAsFixed(2)}',
      );
    });
  }
}
