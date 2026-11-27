import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/controllers/staff_orders_controller.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_rules.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Screen 2 – Incoming Orders: full list with filters, newest first.
class StaffOrdersScreen extends StatelessWidget {
  const StaffOrdersScreen({super.key, required this.controller, required this.onOpenOrder});

  final StaffOrdersController controller;
  final void Function(StaffOrder order) onOpenOrder;

  int _count(OrderFilter filter) => OrderRules.filter(controller.orders, filter).length;

  String _emptyMessage(OrderFilter filter) {
    switch (filter) {
      case OrderFilter.all:
        return 'No orders yet.';
      case OrderFilter.newOrders:
        return 'No new orders available.';
      default:
        return 'No ${filter.label.toLowerCase()} orders.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final visible = controller.filteredOrders;
        return Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(children: [
              for (final filter in OrderFilter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('${filter.label} (${_count(filter)})'),
                    selected: controller.filter == filter,
                    onSelected: (_) => controller.filter = filter,
                  ),
                ),
            ]),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (controller.loading)
                    const LoadingState()
                  else if (controller.error != null)
                    ErrorState(message: controller.error!, onRetry: controller.refresh)
                  else if (visible.isEmpty)
                    EmptyState(message: _emptyMessage(controller.filter))
                  else
                    for (final order in visible) OrderCard(order: order, detailed: true, onTap: () => onOpenOrder(order)),
                ],
              ),
            ),
          ),
        ]);
      },
    );
  }
}
