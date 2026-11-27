import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/presentation/utils/staff_format.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/controllers/staff_orders_controller.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_session.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Screen 1 – Staff Dashboard: header, live order counts, incoming orders.
class StaffDashboard extends StatelessWidget {
  const StaffDashboard({
    super.key,
    required this.controller,
    required this.session,
    required this.onOpenOrder,
    required this.onViewAllOrders,
    required this.onOpenAmendments,
  });

  final StaffOrdersController controller;
  final StaffSession session;
  final void Function(StaffOrder order) onOpenOrder;
  final VoidCallback onViewAllOrders;
  final VoidCallback onOpenAmendments;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final counts = controller.counts;
        // Incoming = anything not yet collected.
        final incoming = controller.orders.where((o) => o.status != StaffOrderStatus.collected).toList();
        return RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _Header(session: session),
              const SizedBox(height: 16),
              if (controller.loading)
                const LoadingState()
              else if (controller.error != null)
                ErrorState(message: controller.error!, onRetry: controller.refresh)
              else ...[
                LayoutBuilder(builder: (context, constraints) {
                  final width = (constraints.maxWidth - 12) / 2;
                  Widget cell(String label, int value, IconData icon, Color color) => SizedBox(
                        width: width,
                        child: SummaryCard(label: label, value: value, icon: icon, color: color),
                      );
                  return Wrap(spacing: 12, runSpacing: 12, children: [
                    cell('New Orders', counts.newOrders, Icons.notifications_active, const Color(0xff0d47a1)),
                    cell('In Progress', counts.inProgress, Icons.local_cafe, const Color(0xff9c3a14)),
                    cell('Partly Ready', counts.partlyReady, Icons.timelapse, const Color(0xff8a6100)),
                    cell('Ready for Collection', counts.ready, Icons.check_circle, const Color(0xff14532d)),
                  ]);
                }),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.rule_folder_outlined),
                    title: const Text('Order amendments'),
                    subtitle: const Text('Review customer change requests'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onOpenAmendments,
                  ),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: Text('Incoming orders', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
                  TextButton(onPressed: onViewAllOrders, child: const Text('View all')),
                ]),
                if (incoming.isEmpty)
                  const EmptyState(message: 'No incoming orders right now.')
                else
                  for (final order in incoming) OrderCard(order: order, onTap: () => onOpenOrder(order)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.session});
  final StaffSession session;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      color: kBrandTint,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.local_cafe, color: kBrandColor),
            SizedBox(width: 8),
            Text('CaféFlow', style: TextStyle(fontWeight: FontWeight.bold, color: kBrandColor, fontSize: 16)),
          ]),
          const SizedBox(height: 8),
          Text('Staff Dashboard', style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(session.cafeName, style: textTheme.titleMedium),
          Text(session.isDemo ? '${session.displayName} (demo session)' : session.displayName, style: textTheme.bodyMedium),
          const SizedBox(height: 4),
          Row(children: [
            const Icon(Icons.calendar_today, size: 14, color: Colors.black54),
            const SizedBox(width: 6),
            Text(formatDate(DateTime.now()), style: textTheme.bodySmall),
          ]),
        ]),
      ),
    );
  }
}
