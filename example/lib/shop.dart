import 'package:flutter/material.dart';
import 'package:signals/signals.dart';

// truly global — no scope needed, falls back to this default anywhere.
final cartTotal = TreeScoping<int>(
  () => 0,
  name: 'cartTotal',
);

// template — must be overridden per row; reading it unscoped is a bug, so it throws.
final quantity = TreeScoping<int>(
  () => 0,
  name: 'quantity:template',
);

class Product {
  Product(this.name, this.price);
  final String name;
  final int price;
}

final products = [
  Product('Amoxicillin 500mg', 120),
  Product('Paracetamol 500mg', 40),
  Product('ORS Sachet', 25),
];

class ShopPage extends SignalConsumer {
  const ShopPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Cart: Rs ${cartTotal(context)}'), // auto-tracked, no Watch
      ),
      body: ListView.builder(
        itemCount: products.length,
        itemBuilder: (context, i) {
          final product = products[i];
          return quantity.inherited(
            stateOverride: () => 0,
            builder: (context) => ProductRow(product: product),
          );
        },
      ),
    );
  }
}

class ProductRow extends SignalConsumer {
  const ProductRow({super.key, required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final qty = quantity.of(context); // resolved once per build
    final cart = cartTotal.of(context); // resolved signal, for mutation
    final count = qty.value; // tracked read — drives rebuilds

    return ListTile(
      title: Text(product.name),
      subtitle: Text('Rs ${product.price} x $count'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove),
            onPressed: count == 0
                ? null
                : () {
                    qty.value--;
                    cart.value -= product.price;
                  },
          ),
          Text('$count'),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () {
              qty.value++;
              cart.value += product.price;
            },
          ),
        ],
      ),
    );
  }
}
