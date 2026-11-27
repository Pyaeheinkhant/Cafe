import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/utils/staff_format.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Screen 7 – Item availability. Staff can only change `available`;
/// prices are shown read-only.
class ItemAvailabilityScreen extends StatefulWidget {
  const ItemAvailabilityScreen({super.key, required this.repository, required this.cafeId});

  final StaffRepository repository;
  final String cafeId;

  @override
  State<ItemAvailabilityScreen> createState() => _ItemAvailabilityScreenState();
}

class _ItemAvailabilityScreenState extends State<ItemAvailabilityScreen> {
  late final Stream<List<MenuAvailabilityItem>> _stream = widget.repository.watchMenu(widget.cafeId);
  final TextEditingController _search = TextEditingController();
  final Set<String> _busyIds = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _setAvailable(MenuAvailabilityItem item, bool available) async {
    if (_busyIds.contains(item.id)) return;
    setState(() => _busyIds.add(item.id));
    try {
      await widget.repository.setAvailability(item.id, available);
      if (mounted) showStaffMessage(context, '${item.name} marked ${available ? 'available' : 'unavailable'}.');
    } on StaffException catch (error) {
      if (mounted) showStaffMessage(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showStaffMessage(context, 'Update failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search menu items',
              border: const OutlineInputBorder(),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder<List<MenuAvailabilityItem>>(
            stream: _stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) return Center(child: ErrorState(message: describeError(snapshot.error)));
              if (!snapshot.hasData) return const LoadingState();
              final query = _search.text.trim().toLowerCase();
              final items = snapshot.data!
                  .where((i) => query.isEmpty || i.name.toLowerCase().contains(query) || i.category.toLowerCase().contains(query))
                  .toList();
              if (items.isEmpty) {
                return Center(child: EmptyState(message: query.isEmpty ? 'No menu items found for this café.' : 'No items match "$query".'));
              }
              return ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final item in items)
                  Card(
                    child: SwitchListTile(
                      key: ValueKey('availability-${item.id}'),
                      value: item.available,
                      onChanged: _busyIds.contains(item.id) ? null : (value) => _setAvailable(item, value),
                      title: Text(item.name),
                      subtitle: Text('${item.category} · ${formatMoney(item.price)} · ${item.available ? 'Available' : 'Unavailable'}'),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
