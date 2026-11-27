import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../app/cafe_theme.dart';

class CustomerPage extends StatefulWidget {
  const CustomerPage({required this.user, super.key});
  final User user;
  @override
  State<CustomerPage> createState() => _CustomerPageState();
}

class _CustomerPageState extends State<CustomerPage> {
  int tab = 0;
  String? cafeId;
  String cafeName = '';
  final cart = <String, _CartItem>{};
  bool busy = false;
  String? error;
  String payment = 'Pay at counter';
  double get total => cart.values.fold(
    0,
    (subtotal, line) => subtotal + line.price * line.quantity,
  );

  void add(String id, Map<String, dynamic> item) {
    setState(() {
      final old = cart[id];
      if (old == null) {
        cart[id] = _CartItem(
          id,
          item['name']?.toString() ?? 'Item',
          (item['price'] as num?)?.toDouble() ?? 0,
          1,
        );
      } else if (old.quantity < 20) {
        old.quantity++;
      }
    });
  }

  void remove(String id) {
    setState(() {
      final old = cart[id];
      if (old == null) return;
      if (old.quantity == 1) {
        cart.remove(id);
      } else {
        old.quantity--;
      }
    });
  }

  Future<void> placeOrder() async {
    if (cart.isEmpty || cafeId == null || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final db = FirebaseFirestore.instance;
      final ids = cart.keys.toList();
      final docs = await Future.wait(
        ids.map((id) => db.collection('menuItems').doc(id).get()),
      );
      for (final doc in docs) {
        final item = doc.data();
        if (item == null ||
            item['available'] != true ||
            (item['cafeId'] != null && item['cafeId'] != cafeId)) {
          throw StateError(
            '${item?['name'] ?? 'An item'} is unavailable. Please update your cart.',
          );
        }
      }
      final items = docs.map((doc) {
        final item = doc.data()!;
        final line = cart[doc.id]!;
        return {
          'menuItemId': doc.id,
          'name': item['name'],
          'price': item['price'],
          'qty': line.quantity,
          'note': line.note,
        };
      }).toList();
      final amount = docs.fold<double>(
        0,
        (subtotal, doc) =>
            subtotal +
            (doc.data()!['price'] as num).toDouble() * cart[doc.id]!.quantity,
      );
      await db.collection('orders').add({
        'customerId': widget.user.uid,
        'cafeId': cafeId,
        'items': items,
        'total': amount,
        'paymentMethod': payment,
        'status': 'Placed',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        setState(() {
          cart.clear();
          tab = 2;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _cafes(), _orders(), _loyalty(), _profile()];
    return Scaffold(
      appBar: AppBar(
        title: const Text('BrewFlow'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: pages[tab],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.local_cafe_outlined),
            label: 'Cafes',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.stars_outlined),
            label: 'Loyalty',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _home() => ListView(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
    children: [
      Text(
        'Your daily dose\nof something good.',
        style: Theme.of(context).textTheme.headlineLarge,
      ),
      const SizedBox(height: 12),
      const Text(
        'Made to order. Ready when you are.',
        style: TextStyle(color: CafeTheme.muted, fontSize: 16),
      ),
      const SizedBox(height: 28),
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: CafeTheme.green,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.local_cafe_outlined,
              size: 40,
              color: CafeTheme.sage,
            ),
            const SizedBox(height: 24),
            const Text(
              'Good coffee.\nGreat little moments.',
              style: TextStyle(
                color: CafeTheme.onGreen,
                fontSize: 28,
                height: 1.15,
                fontWeight: FontWeight.w700,
                letterSpacing: -.6,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Find your cafe and make your next cup yours.',
              style: TextStyle(
                color: CafeTheme.sage,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: CafeTheme.sage,
                  foregroundColor: CafeTheme.green,
                ),
                onPressed: () => setState(() => tab = 1),
                icon: const Icon(Icons.local_cafe_outlined),
                label: const Text('Order your favourites'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 32),
      Text(
        'Make it your moment',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 16),
      Card(
        child: ListTile(
          leading: const Icon(Icons.shopping_bag_outlined),
          title: Text(
            cart.isEmpty
                ? 'Your next coffee starts here'
                : 'Your bag: ${cart.values.fold<int>(0, (subtotal, line) => subtotal + line.quantity)} items',
          ),
          subtitle: Text(
            cart.isEmpty
                ? 'Explore the menu and find your favourite.'
                : 'RM ${total.toStringAsFixed(2)}\nContinue your order',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: cafeId == null
              ? () => setState(() => tab = 1)
              : cart.isEmpty
              ? _openMenu
              : _openCheckout,
        ),
      ),
      ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        leading: const Icon(Icons.stars_outlined),
        title: const Text('A little more rewarding'),
        subtitle: const Text('Check your points and your next milestone.'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => setState(() => tab = 3),
      ),
    ],
  );

  Widget _cafes() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance.collection('cafes').snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Could not load cafes: ${snapshot.error}'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.data!.docs.isEmpty) {
        return const Center(child: Text('No cafes found in Firestore.'));
      }
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Nearby cafes',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          ...snapshot.data!.docs.map((doc) {
            final cafe = doc.data();
            return Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(cafe['name']?.toString() ?? 'Cafe'),
                subtitle: Text(
                  '${cafe['address'] ?? ''}\n${cafe['busyLevel'] ?? 'Unknown'}',
                ),
                trailing: cafe['isOpen'] == false
                    ? const Text('Closed')
                    : const Icon(Icons.chevron_right),
                onTap: cafe['isOpen'] == false
                    ? null
                    : () {
                        if (cafeId != doc.id) setState(() => cart.clear());
                        setState(() {
                          cafeId = doc.id;
                          cafeName = cafe['name']?.toString() ?? 'Menu';
                        });
                        _openMenu();
                      },
              ),
            );
          }),
        ],
      );
    },
  );

  void _openMenu() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatefulBuilder(
          builder: (context, update) => Scaffold(
            appBar: AppBar(title: Text(cafeName)),
            bottomNavigationBar: cart.isEmpty
                ? null
                : SafeArea(
                    minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _openCheckout();
                      },
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: Text('View bag: RM ${total.toStringAsFixed(2)}'),
                    ),
                  ),
            body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('menuItems')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Could not load menu: ${snapshot.error}'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data!.docs
                    .where(
                      (doc) =>
                          doc.data()['cafeId'] == null ||
                          doc.data()['cafeId'] == cafeId,
                    )
                    .toList();
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (items.isEmpty)
                      const Text('No menu items for this cafe.'),
                    ...items.map((doc) {
                      final item = doc.data();
                      return Card(
                        child: ListTile(
                          title: Text(item['name']?.toString() ?? 'Item'),
                          subtitle: Text(
                            '${item['category'] ?? ''}\nRM ${((item['price'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                          ),
                          trailing: item['available'] == true
                              ? IconButton(
                                  tooltip:
                                      'Add ${item['name'] ?? 'item'} to bag',
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () {
                                    add(doc.id, item);
                                    update(() {});
                                  },
                                )
                              : const Chip(label: Text('Sold out')),
                        ),
                      );
                    }),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void _openCheckout() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatefulBuilder(
          builder: (context, update) => Scaffold(
            appBar: AppBar(title: const Text('Checkout')),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                ...cart.values.map(
                  (line) => Card(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(line.name),
                          subtitle: Text(
                            'RM ${line.price.toStringAsFixed(2)} each',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () {
                                  remove(line.id);
                                  update(() {});
                                },
                                icon: const Icon(Icons.remove),
                              ),
                              Text('${line.quantity}'),
                              IconButton(
                                onPressed: () {
                                  add(line.id, {
                                    'name': line.name,
                                    'price': line.price,
                                  });
                                  update(() {});
                                },
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: TextFormField(
                            initialValue: line.note,
                            decoration: const InputDecoration(
                              labelText: 'Special request',
                            ),
                            onChanged: (value) => line.note = value,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Total RM ${total.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: payment,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Pay at counter',
                      child: Text('Pay at counter'),
                    ),
                    DropdownMenuItem(
                      value: 'E-wallet (mock)',
                      child: Text('E-wallet (mock)'),
                    ),
                  ],
                  onChanged: (value) => setState(() => payment = value!),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy || cart.isEmpty
                      ? null
                      : () async {
                          await placeOrder();
                          if (context.mounted && error == null) {
                            Navigator.pop(context);
                          }
                        },
                  child: Text(busy ? 'Placing order...' : 'Place order'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _orders() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance
        .collection('orders')
        .where('customerId', isEqualTo: widget.user.uid)
        .snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Could not load orders: ${snapshot.error}'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final docs = [...snapshot.data!.docs]
        ..sort((a, b) {
          final left = a.data()['createdAt'] as Timestamp?;
          final right = b.data()['createdAt'] as Timestamp?;
          return (right?.millisecondsSinceEpoch ?? 0).compareTo(
            left?.millisecondsSinceEpoch ?? 0,
          );
        });
      if (docs.isEmpty) return const Center(child: Text('No orders yet.'));
      const stages = [
        'Placed',
        'Received',
        'In Progress',
        'Ready',
        'Collected',
      ];
      return ListView(
        padding: const EdgeInsets.all(20),
        children: docs.map((doc) {
          final order = doc.data();
          final status = order['status']?.toString() ?? 'Placed';
          final stage = stages.indexOf(status);
          final rawItems = order['items'] as List<dynamic>? ?? [];
          return Card(
            child: ExpansionTile(
              title: Text(
                'Order ${doc.id.substring(0, 6)} • RM ${order['total'] ?? 0}',
              ),
              subtitle: Text(status),
              children: [
                for (final raw in rawItems)
                  ListTile(
                    title: Text(
                      '${raw['qty'] ?? 1} × ${raw['name'] ?? 'Item'}',
                    ),
                    subtitle: Text(raw['note']?.toString() ?? ''),
                  ),
                if (stage >= 0)
                  LinearProgressIndicator(value: (stage + 1) / stages.length),
                for (final step in stages)
                  ListTile(
                    leading: Icon(
                      stages.indexOf(step) <= stage
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                    ),
                    title: Text(step),
                  ),
                TextButton(
                  onPressed: () {
                    final lines = rawItems
                        .map(
                          (raw) => _CartItem(
                            raw['menuItemId']?.toString() ?? '',
                            raw['name']?.toString() ?? 'Item',
                            (raw['price'] as num?)?.toDouble() ?? 0,
                            (raw['qty'] as num?)?.toInt() ?? 1,
                          ),
                        )
                        .where((line) => line.id.isNotEmpty);
                    setState(() {
                      cart.clear();
                      for (final line in lines) {
                        cart[line.id] = line;
                      }
                      cafeId = order['cafeId']?.toString();
                      tab = 1;
                    });
                  },
                  child: const Text('Reorder'),
                ),
              ],
            ),
          );
        }).toList(),
      );
    },
  );

  Widget _loyalty() => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance
        .collection('orders')
        .where('customerId', isEqualTo: widget.user.uid)
        .snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Center(child: Text('Could not load loyalty: ${snapshot.error}'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final points = snapshot.data!.docs.fold<int>(
        0,
        (subtotal, doc) =>
            subtotal +
            (doc.data()['status'] == 'Collected'
                ? ((doc.data()['total'] as num?)?.floor() ?? 0)
                : 0),
      );
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Loyalty wallet',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$points points',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: (points % 100) / 100),
                  const SizedBox(height: 12),
                  Text('${100 - points % 100} points to the next RM5 reward'),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _profile() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const CircleAvatar(radius: 32, child: Icon(Icons.person)),
      const SizedBox(height: 16),
      Text(
        widget.user.email ?? '',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 24),
      const ListTile(
        leading: Icon(Icons.badge_outlined),
        title: Text('Customer account'),
      ),
      ListTile(
        leading: const Icon(Icons.logout),
        title: const Text('Sign out'),
        onTap: () => FirebaseAuth.instance.signOut(),
      ),
    ],
  );
}

class _CartItem {
  _CartItem(this.id, this.name, this.price, this.quantity);
  final String id, name;
  final double price;
  int quantity;
  String note = '';
}
