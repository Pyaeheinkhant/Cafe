import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cafe_ordering_app/features/owner/domain/owner_finance.dart';

typedef Record = Map<String, dynamic>;
typedef Doc = QueryDocumentSnapshot<Record>;

class OwnerPage extends StatefulWidget {
  const OwnerPage({super.key, required this.user});
  final User user;

  @override
  State<OwnerPage> createState() => _OwnerPageState();
}

class _OwnerPageState extends State<OwnerPage> {
  final db = FirebaseFirestore.instance;
  int tab = 0;
  String? cafeId;
  static const titles = ['Dashboard', 'Menu & margins', 'Expenses', 'Operations'];
  static const icons = [Icons.dashboard_outlined, Icons.restaurant_menu,
    Icons.account_balance_wallet_outlined, Icons.business_outlined];

  void message(Object value) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$value')));
    }
  }

  Future<void> run(Future<void> Function() action) async {
    try { await action(); } catch (e) { message('Could not save: $e'); }
  }

  Widget records(String collection, Widget Function(List<Doc>) builder,
      {bool scoped = true}) => StreamBuilder<QuerySnapshot<Record>>(
    stream: db.collection(collection).snapshots(),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Padding(padding: const EdgeInsets.all(20),
          child: Text('Could not load $collection. Check your connection and account permissions.\n${snapshot.error}'));
      }
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final docs = snapshot.data!.docs.where((doc) => !scoped ||
        doc.data()['cafeId'] == cafeId ||
        (cafeId == 'cafe1' && doc.data()['cafeId'] == null)).toList();
      return builder(docs);
    },
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('BrewFlow • Owner'), actions: [
      IconButton(tooltip: 'Sign out', onPressed: () => FirebaseAuth.instance.signOut(),
        icon: const Icon(Icons.logout)),
    ]),
    body: records('cafes', (cafes) {
      if (cafes.isEmpty) return const Center(child: Text('Create your café in Firestore to get started.'));
      final selected = cafes.where((c) => c.id == cafeId).firstOrNull ?? cafes.first;
      cafeId = selected.id;
      return Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [
            const Icon(Icons.storefront_outlined), const SizedBox(width: 12),
            Expanded(child: DropdownButton<String>(
              isExpanded: true, value: cafeId,
              items: cafes.map((c) => DropdownMenuItem(value: c.id,
                child: Text(c.data()['name']?.toString() ?? c.id))).toList(),
              onChanged: (value) => setState(() => cafeId = value))),
          ])),
        Expanded(child: KeyedSubtree(key: ValueKey('$cafeId-$tab'), child:
          [dashboard, menu, expenses, () => operations(selected)][tab]())),
      ]);
    }, scoped: false),
    bottomNavigationBar: NavigationBar(selectedIndex: tab,
      onDestinationSelected: (value) => setState(() => tab = value),
      destinations: List.generate(4, (i) => NavigationDestination(
        icon: Icon(icons[i]), label: titles[i]))),
  );

  Widget heading(String title, {VoidCallback? add}) => Row(children: [
    Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
    if (add != null) IconButton(tooltip: 'Add $title', onPressed: add, icon: const Icon(Icons.add)),
  ]);

  Widget metric(String title, String value) => SizedBox(width: 210, child: Card(
    child: Padding(padding: const EdgeInsets.all(20), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title), const SizedBox(height: 8),
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
      ]))));

  String money(num value) => 'RM ${value.toStringAsFixed(2)}';
  double number(dynamic v) => v is num ? v.toDouble() : 0;
  DateTime? date(dynamic v) => v is Timestamp ? v.toDate() : null;

  Widget dashboard() => records('orders', (orders) => records('expenses', (expenses) =>
    records('menuItems', (menu) {
      final now = DateTime.now();
      final today = orders.where((o) => o.data()['status'] == 'Collected' &&
        date(o.data()['createdAt']) != null && sameDay(date(o.data()['createdAt'])!, now)).toList();
      final revenue = today.fold<double>(0, (s, o) => s + number(o.data()['total']));
      final spending = expenses.where((e) => date(e.data()['date']) != null &&
        sameDay(date(e.data()['date'])!, now)).fold<double>(0, (s,e) => s + number(e.data()['amount']));
      final costs = {for (final m in menu) m.id: number(m.data()['cost'])};
      double ingredients = 0;
      bool incomplete = false;
      final popular = <String, double>{};
      for (final order in today) {
        for (final raw in (order.data()['items'] as List? ?? [])) {
          final item = Map<String, dynamic>.from(raw as Map);
          final qty = number(item['qty']);
          final cost = item['cost'] is num ? number(item['cost']) : costs[item['menuItemId']];
          if (cost == null) incomplete = true;
          ingredients += (cost ?? 0) * qty;
          final name = item['name']?.toString() ?? 'Item';
          popular[name] = (popular[name] ?? 0) + qty;
        }
      }
      final ranked = popular.entries.toList()..sort((a,b) => b.value.compareTo(a.value));
      return ListView(padding: const EdgeInsets.all(20), children: [
        heading('Today at a glance'),
        const Text('Collected orders placed today • RM'),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          metric('Sales', money(revenue)), metric('Completed orders', '${today.length}'),
          metric('Recorded expenses', money(spending)),
          metric('Estimated profit', incomplete ? 'Costs incomplete' : money(revenue - ingredients - spending)),
        ]),
        const Padding(padding: EdgeInsets.symmetric(vertical: 16),
          child: Text('Profit uses saved item costs when present, otherwise current menu costs. Expenses are counted on their recorded date.')),
        heading('Best sellers today'),
        if (ranked.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No sales yet.')),
        for (final entry in ranked.take(8)) Padding(
          padding: const EdgeInsets.symmetric(vertical: 8), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${entry.key} • ${entry.value.toInt()} sold'),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: entry.value / ranked.first.value, minHeight: 12),
            ])),
      ]);
    })));

  Widget menu() => records('menuItems', (docs) => ListView(
    padding: const EdgeInsets.all(20), children: [
      heading('Menu & margins', add: () => editMenu()),
      if (docs.isEmpty) const Text('No menu items yet. Tap + to add one.'),
      for (final doc in docs) Card(child: ExpansionTile(
        leading: thumbnail(doc.data()['imageUrl']),
        title: Text(doc.data()['name']?.toString() ?? 'Item'),
        subtitle: Text('${money(number(doc.data()['price']))} • Margin ${marginPercent(number(doc.data()['price']), number(doc.data()['cost'])).toStringAsFixed(1)}%'),
        children: [
          SwitchListTile(title: const Text('Available to order'), value: doc.data()['available'] == true,
            onChanged: (v) => run(() => doc.reference.update({'available': v}))),
          ListTile(title: Text('Ingredient cost: ${money(number(doc.data()['cost']))}'),
            subtitle: Text('Suggested price at 65% margin: ${number(doc.data()['cost']) > 0 ? money(suggestedPrice(number(doc.data()['cost']), 65)) : "Enter a cost first"}')),
          ButtonBarCompat(children: [
            TextButton.icon(onPressed: () => editMenu(doc), icon: const Icon(Icons.edit), label: const Text('Edit / pricing')),
            TextButton.icon(onPressed: () => remove(doc), icon: const Icon(Icons.delete_outline), label: const Text('Delete')),
          ]),
        ])),
    ]));

  Widget thumbnail(dynamic url) => url is String && url.isNotEmpty
    ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(url,
        width: 48, height: 48, fit: BoxFit.cover,
        errorBuilder: (_, error, stack) => const Icon(Icons.broken_image_outlined)))
    : const Icon(Icons.local_cafe_outlined);

  Future<void> remove(Doc doc) async {
    final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Delete record?'),
      content: const Text('This removes the record. Existing orders keep their item names and prices.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
      ]));
    if (yes == true) await run(() => doc.reference.delete());
  }

  Future<void> editMenu([Doc? doc]) async {
    final data = doc?.data() ?? {};
    final ref = doc?.reference ?? db.collection('menuItems').doc();
    try {
      var vendorDocs = <Doc>[];
      try {
        final vendors = await db.collection('vendors').where('cafeId', isEqualTo: cafeId).get();
        vendorDocs = vendors.docs;
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
        message('Vendor access is unavailable. You can still add in-house items.');
      }
      if (!mounted) return;
      await showDialog<void>(context: context, barrierDismissible: false,
        builder: (_) => MenuEditor(itemId: ref.id,
          onSave: (values) => ref.set(values, SetOptions(merge: true)),
          data: data, cafeId: cafeId!,
          vendors: vendorDocs, ownerId: widget.user.uid));
    } catch (e) {
      message('Could not open menu editor: $e');
    }
  }

  Widget expenses() => records('expenses', (docs) {
    final now = DateTime.now();
    final monthly = docs.where((e) {
      final d = date(e.data()['date']);
      return d != null && d.year == now.year && d.month == now.month;
    }).fold<double>(0, (s,e) => s + number(e.data()['amount']));
    return ListView(padding: const EdgeInsets.all(20), children: [
      heading('Expenses', add: () => editRecord('expenses')),
      metric('This month', money(monthly)),
      if (docs.isEmpty) const Text('No expenses recorded.'),
      for (final doc in docs) Card(child: ListTile(
        title: Text('${doc.data()['category']} • ${money(number(doc.data()['amount']))}'),
        subtitle: Text('${doc.data()['description'] ?? ""}\n${date(doc.data()['date'])?.toString().split(" ").first ?? ""}'),
        isThreeLine: true,
        onTap: () => editRecord('expenses', doc),
        trailing: IconButton(tooltip: 'Delete expense', onPressed: () => remove(doc), icon: const Icon(Icons.delete_outline)))),
    ]);
  });

  Widget operations(Doc cafe) => ListView(padding: const EdgeInsets.all(20), children: [
    heading('Operations'),
    Card(child: ListTile(leading: const Icon(Icons.schedule), title: const Text('Opening hours & promotions'),
      subtitle: Text('${cafe.data()['openingHours'] ?? "Not set"}'),
      onTap: () => editRecord('cafes', cafe))),
    heading('Staff & shifts', add: () => editRecord('shifts')),
    records('shifts', (docs) => Column(children: [
      if (docs.isEmpty) const ListTile(title: Text('No shifts planned.')),
      for (final doc in docs) ListTile(
        title: Text('${doc.data()['staffName']} • ${doc.data()['position']}'),
        subtitle: Text('${date(doc.data()['date'])?.toString().split(" ").first ?? ""} • ${doc.data()['hours']}\nSupervisor: ${doc.data()['supervisor']}\nTraining: ${doc.data()['trainingChecklist']}'),
        onTap: () => editRecord('shifts', doc),
        trailing: IconButton(tooltip: 'Delete shift', onPressed: () => remove(doc), icon: const Icon(Icons.delete_outline))),
    ])),
    heading('Vendors', add: () => editRecord('vendors')),
    records('vendors', (docs) => Column(children: [
      if (docs.isEmpty) const ListTile(title: Text('No vendors yet.')),
      for (final doc in docs) ListTile(
        title: Text('${doc.data()['name']} • ${doc.data()['status']}'),
        subtitle: Text('${doc.data()['contact']}\n${doc.data()['items'] ?? ""}'),
        onTap: () => editRecord('vendors', doc),
        trailing: IconButton(tooltip: 'Delete vendor', onPressed: () => remove(doc), icon: const Icon(Icons.delete_outline))),
    ])),
    heading('Customer feedback'),
    records('feedback', (docs) => Column(children: [
      if (docs.isEmpty) const ListTile(title: Text('No feedback yet.')),
      for (final doc in docs) ListTile(leading: const Icon(Icons.star_outline),
        title: Text('${doc.data()['rating'] ?? "—"} / 5'),
        subtitle: Text(doc.data()['comment']?.toString() ?? '')),
    ])),
  ]);

  Future<void> editRecord(String collection, [Doc? doc]) async {
    final data = doc?.data() ?? {};
    final fields = switch (collection) {
      'expenses' => ['category', 'amount', 'description'],
      'shifts' => ['staffName', 'staffId', 'position', 'supervisor', 'hours', 'trainingChecklist'],
      'vendors' => ['name', 'contact', 'items'],
      _ => ['openingHours', 'earlyBirdPromotion'],
    };
    final controllers = {for (final f in fields) f: TextEditingController(text: data[f]?.toString() ?? '')};
    final form = GlobalKey<FormState>();
    var day = date(data['date']) ?? DateTime.now();
    var approved = data['status'] == 'approved';
    var open = data['isOpen'] == true;
    var saving = false;
    String? error;
    if (!mounted) return;
    final route = DialogRoute<void>(context: context, barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: Text('${doc == null ? "Add" : "Edit"} $collection'),
        content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(
          key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final f in fields) TextFormField(controller: controllers[f],
              decoration: InputDecoration(labelText: const {
                'category': 'Category', 'amount': 'Amount (RM)', 'description': 'Description',
                'staffName': 'Staff name', 'staffId': 'Staff account UID', 'position': 'Position',
                'supervisor': 'Supervisor', 'hours': 'Shift hours', 'trainingChecklist': 'Training checklist notes',
                'name': 'Vendor name', 'contact': 'Contact', 'items': 'Supplied items',
                'openingHours': 'Opening hours', 'earlyBirdPromotion': 'Early-bird promotion text',
              }[f] ?? f),
              keyboardType: f == 'amount' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
              validator: (v) {
                if (f == 'description' || f == 'earlyBirdPromotion' || f == 'trainingChecklist') return null;
                if (v == null || v.trim().isEmpty) return 'Required';
                if (f == 'amount') {
                  final amount = double.tryParse(v);
                  if (amount == null || !amount.isFinite || amount <= 0) return 'Enter a positive amount';
                }
                return null;
              }),
            if (collection == 'expenses' || collection == 'shifts') TextButton.icon(
              icon: const Icon(Icons.calendar_month), label: Text(day.toString().split(' ').first),
              onPressed: saving ? null : () async {
                final chosen = await showDatePicker(context: context, initialDate: day,
                  firstDate: DateTime(2020), lastDate: DateTime(2100));
                if (chosen != null) update(() => day = chosen);
              }),
            if (collection == 'vendors') SwitchListTile(title: const Text('Tasted and approved'),
              value: approved, onChanged: saving ? null : (v) => update(() => approved = v)),
            if (collection == 'cafes') SwitchListTile(title: const Text('Open for orders'),
              value: open, onChanged: saving ? null : (v) => update(() => open = v)),
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ])))),
        actions: [
          TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: saving ? null : () async {
            if (!form.currentState!.validate()) return;
            update(() { saving = true; error = null; });
            try {
              final values = <String, dynamic>{for (final f in fields) f: controllers[f]!.text.trim(),
                'updatedAt': FieldValue.serverTimestamp(), 'updatedBy': widget.user.uid};
              if (collection != 'cafes') values['cafeId'] = cafeId;
              if (collection == 'expenses') values['amount'] = double.parse(controllers['amount']!.text);
              if (collection == 'expenses' || collection == 'shifts') values['date'] = Timestamp.fromDate(day);
              if (collection == 'vendors') values['status'] = approved ? 'approved' : 'pending';
              if (collection == 'cafes') values['isOpen'] = open;
              final ref = doc?.reference ?? db.collection(collection).doc();
              await ref.set(values, SetOptions(merge: true));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            } catch (e) {
              if (context.mounted) update(() { saving = false; error = 'Save failed: $e'; });
            }
          }, child: Text(saving ? 'Saving…' : 'Save')),
        ],
      )));
    await Navigator.of(context).push(route);
    await route.completed;
    for (final controller in controllers.values) { controller.dispose(); }
  }
}

class ButtonBarCompat extends StatelessWidget {
  const ButtonBarCompat({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, children: children);
}

class MenuEditor extends StatefulWidget {
  const MenuEditor({super.key, required this.itemId, required this.onSave, required this.data,
    required this.cafeId, required this.vendors, required this.ownerId});
  final String itemId;
  final Future<void> Function(Record values) onSave;
  final Record data;
  final String cafeId, ownerId;
  final List<Doc> vendors;
  @override
  State<MenuEditor> createState() => _MenuEditorState();
}

class _MenuEditorState extends State<MenuEditor> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.data['name']?.toString() ?? '');
  late final category = TextEditingController(text: widget.data['category']?.toString() ?? '');
  late final price = TextEditingController(text: widget.data['price']?.toString() ?? '');
  late final cost = TextEditingController(text: widget.data['cost']?.toString() ?? '');
  final target = TextEditingController(text: '65');
  late bool available = widget.data['available'] != false;
  late String? vendorId = widget.data['vendorId'] as String?;
  XFile? photo;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    for (final c in [name, category, price, cost, target]) { c.dispose(); }
    super.dispose();
  }

  String? positive(String? value) {
    final v = double.tryParse(value ?? '');
    return v == null || !v.isFinite || v <= 0 ? 'Enter a number above zero' : null;
  }

  Future<void> pick() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery,
        maxWidth: 1200, maxHeight: 1200, imageQuality: 85);
      if (file != null && await file.length() > 5 * 1024 * 1024) {
        throw StateError('Choose an image smaller than 5 MB.');
      }
      if (mounted && file != null) setState(() => photo = file);
    } catch (e) { if (mounted) setState(() => error = '$e'); }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final p = double.parse(price.text), c = double.parse(cost.text);
    if (p < c) {
      final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const Text('Price is below cost'),
        content: const Text('This item has a negative margin. Save anyway?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Review')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save anyway')),
        ]));
      if (yes != true || !mounted) return;
    }
    setState(() { saving = true; error = null; });
    Reference? uploaded;
    var saved = false;
    try {
      if (vendorId != null) {
        final vendor = await FirebaseFirestore.instance.collection('vendors').doc(vendorId).get();
        if (vendor.data()?['status'] != 'approved') throw StateError('Vendor must be tasted and approved first.');
      }
      var url = widget.data['imageUrl']?.toString() ?? '';
      if (photo != null) {
        final bytes = await photo!.readAsBytes();
        final mime = photo!.mimeType ?? (photo!.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
        uploaded = FirebaseStorage.instance.ref('menuItems/${widget.itemId}/${DateTime.now().microsecondsSinceEpoch}');
        await uploaded.putData(bytes, SettableMetadata(contentType: mime));
        url = await uploaded.getDownloadURL();
      }
      await widget.onSave({
        'name': name.text.trim(), 'category': category.text.trim(),
        'price': p, 'cost': c, 'available': available,
        'cafeId': widget.cafeId, 'vendorId': vendorId, 'imageUrl': url,
        'updatedAt': FieldValue.serverTimestamp(), 'updatedBy': widget.ownerId,
      });
      saved = true;
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!saved && uploaded != null) { try { await uploaded.delete(); } catch (_) {} }
      if (mounted) setState(() { saving = false; error = 'Save failed: $e'; });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(canPop: !saving, child: AlertDialog(
    title: Text(widget.data.isEmpty ? 'Add menu item' : 'Edit menu item'),
    content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(key: form,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Name'),
          validator: (v) => v == null || v.trim().isEmpty ? 'Enter a name' : null),
        TextFormField(controller: category, decoration: const InputDecoration(labelText: 'Category'),
          validator: (v) => v == null || v.trim().isEmpty ? 'Enter a category' : null),
        for (final entry in {'Price (RM)': price, 'Ingredient cost (RM)': cost}.entries)
          TextFormField(controller: entry.value, validator: positive,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: entry.key)),
        Text('Margin: ${marginPercent(double.tryParse(price.text) ?? 0, double.tryParse(cost.text) ?? 0).toStringAsFixed(1)}%'),
        TextFormField(controller: target, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Target margin (%)'),
          validator: (v) {
            final n = double.tryParse(v ?? '');
            return n == null || !n.isFinite || n < 0 || n >= 100 ? 'Use 0 to below 100' : null;
          }),
        TextButton(onPressed: saving ? null : () {
          try { setState(() => price.text = suggestedPrice(double.parse(cost.text), double.parse(target.text)).toStringAsFixed(2)); }
          catch (_) { setState(() => error = 'Enter a positive cost and a margin below 100.'); }
        }, child: const Text('Apply suggested price')),
        DropdownButtonFormField<String>(
          initialValue: widget.vendors.any((v) => v.id == vendorId) ? vendorId : null,
          decoration: const InputDecoration(labelText: 'Vendor'),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text('In-house')),
            for (final v in widget.vendors) DropdownMenuItem(value: v.id,
              child: Text('${v.data()['name']} (${v.data()['status']})')),
          ], onChanged: saving ? null : (v) => setState(() => vendorId = v)),
        SwitchListTile(title: const Text('Available'), value: available,
          onChanged: saving ? null : (v) => setState(() => available = v)),
        OutlinedButton.icon(onPressed: saving ? null : pick,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(photo == null ? 'Choose photo (up to 5 MB)' : photo!.name)),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ])))),
    actions: [
      TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving…' : 'Save item')),
    ],
  ));
}
