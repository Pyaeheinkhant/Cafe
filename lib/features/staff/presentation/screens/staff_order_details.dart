import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/presentation/utils/staff_format.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_rules.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Screen 3 + 4 – Order Details, item readiness and order status management.
///
/// Readiness is LINE-LEVEL: ticking "Iced Latte × 2" means both units are
/// ready. Per-unit tracking is out of scope for this MVP.
class StaffOrderDetailsScreen extends StatefulWidget {
  const StaffOrderDetailsScreen({super.key, required this.repository, required this.orderId});

  final StaffRepository repository;
  final String orderId;

  @override
  State<StaffOrderDetailsScreen> createState() => _StaffOrderDetailsScreenState();
}

class _StaffOrderDetailsScreenState extends State<StaffOrderDetailsScreen> {
  late final Stream<StaffOrder?> _stream = widget.repository.watchOrder(widget.orderId);

  /// While true every control is disabled, which prevents duplicate updates.
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String successMessage) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showStaffMessage(context, successMessage);
    } on StaffException catch (error) {
      if (mounted) showStaffMessage(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showStaffMessage(context, 'Update failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _actionLabel(StaffOrderStatus next) {
    switch (next) {
      case StaffOrderStatus.received:
        return 'Receive order';
      case StaffOrderStatus.inProgress:
        return 'Start preparing';
      case StaffOrderStatus.ready:
        return 'Mark order ready';
      case StaffOrderStatus.collected:
        return 'Mark as collected';
      case StaffOrderStatus.placed:
        return 'Placed';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order Details')),
      body: StreamBuilder<StaffOrder?>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: ErrorState(message: describeError(snapshot.error)));
          if (snapshot.connectionState == ConnectionState.waiting) return const LoadingState();
          final order = snapshot.data;
          if (order == null) return const Center(child: EmptyState(message: 'This order could not be found.'));
          return Column(children: [
            Expanded(child: _content(context, order)),
            _actionBar(order),
          ]);
        },
      ),
    );
  }

  Widget _content(BuildContext context, StaffOrder order) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Order ${order.orderNumber}', style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
              StatusBadge(order.displayStatus),
            ]),
            const SizedBox(height: 12),
            _InfoRow('Location', order.locationLabel),
            _InfoRow('Placed', formatDateTime(order.createdAt)),
            if (order.customerId != null) _InfoRow('Customer', order.customerId!),
            _InfoRow('Order ID', order.id),
            _InfoRow('Total', formatMoney(order.total)),
          ]),
        ),
      ),
      if (order.displayStatus == DisplayStatus.partlyReady)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Partly ready: ${order.readyItemCount} of ${order.items.length} items ready.', style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        ),
      const SizedBox(height: 16),
      Text('Items', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      Text(
        order.status == StaffOrderStatus.inProgress
            ? 'Tick an item when it is ready. Readiness applies to the whole line (all units).'
            : 'Items can be ticked once the order is In Progress.',
        style: textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      if (order.items.isEmpty)
        const EmptyState(message: 'This order has no items.')
      else
        Card(
          child: Column(children: [
            for (var i = 0; i < order.items.length; i++) _itemTile(order, i),
          ]),
        ),
    ]);
  }

  Widget _itemTile(StaffOrder order, int index) {
    final item = order.items[index];
    final canToggle = order.status == StaffOrderStatus.inProgress && !_busy;
    return CheckboxListTile(
      key: ValueKey('item-$index'),
      value: item.isReady,
      controlAffinity: ListTileControlAffinity.leading,
      onChanged: canToggle
          ? (value) => _run(
                () => widget.repository.setItemReady(order.id, index, value ?? false),
                '${item.name} marked ${value == true ? 'ready' : 'not ready'}.',
              )
          : null,
      title: Text('${item.name} × ${item.quantity}'),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${formatMoney(item.unitPrice)} each · ${item.isReady ? 'Ready' : 'Not ready'}'),
        if (item.hasSpecialRequest)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.edit_note, size: 18, color: Color(0xff6b4e00)),
              const SizedBox(width: 4),
              Expanded(
                child: Text('Special request: ${item.specialRequest}', style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xff6b4e00))),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _actionBar(StaffOrder order) {
    final next = OrderRules.nextStatus(order.status);
    if (next == null) {
      return const SafeArea(
        child: Padding(padding: EdgeInsets.all(16), child: Text('This order has been collected. No further action is needed.')),
      );
    }
    final blockedByItems = next == StaffOrderStatus.ready && !order.allItemsReady;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (blockedByItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Mark every item as ready first (${order.readyItemCount} of ${order.items.length} ready).'),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: (_busy || blockedByItems)
                  ? null
                  : () => _run(
                        () => widget.repository.advanceStatus(order.id, next),
                        'Order ${order.orderNumber} is now ${next.label}.',
                      ),
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.arrow_forward),
              label: Text(_actionLabel(next)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 84, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(value, style: Theme.of(context).textTheme.bodyMedium)),
        ]),
      );
}
