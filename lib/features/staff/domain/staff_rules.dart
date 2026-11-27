// Business rules for the order lifecycle, filtering and counting (pure Dart).
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';

enum OrderFilter {
  all('All'),
  newOrders('New'),
  inProgress('In Progress'),
  partlyReady('Partly Ready'),
  ready('Ready'),
  collected('Collected');

  const OrderFilter(this.label);
  final String label;
}

class StaffOrderCounts {
  const StaffOrderCounts({
    this.newOrders = 0,
    this.inProgress = 0,
    this.partlyReady = 0,
    this.ready = 0,
    this.collected = 0,
  });

  /// New = Placed or Received (not yet being prepared).
  final int newOrders, inProgress, partlyReady, ready, collected;
  int get total => newOrders + inProgress + partlyReady + ready + collected;
}

class OrderRules {
  const OrderRules._();

  /// Linear lifecycle: Placed -> Received -> In Progress -> Ready -> Collected.
  static StaffOrderStatus? nextStatus(StaffOrderStatus status) {
    switch (status) {
      case StaffOrderStatus.placed:
        return StaffOrderStatus.received;
      case StaffOrderStatus.received:
        return StaffOrderStatus.inProgress;
      case StaffOrderStatus.inProgress:
        return StaffOrderStatus.ready;
      case StaffOrderStatus.ready:
        return StaffOrderStatus.collected;
      case StaffOrderStatus.collected:
        return null;
    }
  }

  /// Returns an error message, or null when the transition is allowed.
  /// Only the single next step is allowed, so going backwards, skipping steps
  /// and repeating a step (duplicate button press) are all rejected.
  static String? validateTransition(StaffOrder order, StaffOrderStatus to) {
    if (order.status == StaffOrderStatus.collected) {
      return 'This order has already been collected and cannot be changed.';
    }
    if (to != nextStatus(order.status)) {
      return 'Cannot change a ${order.status.label} order to ${to.label}.';
    }
    if (to == StaffOrderStatus.ready && !order.allItemsReady) {
      return 'Mark every item as ready before marking the order ready.';
    }
    return null;
  }

  /// Items can only be changed while the order is In Progress.
  static String? validateItemToggle(StaffOrder order, int index, bool ready) {
    if (index < 0 || index >= order.items.length) return 'Item not found.';
    if (order.status.index < StaffOrderStatus.inProgress.index) {
      return 'Start preparing the order before marking items ready.';
    }
    if (order.status != StaffOrderStatus.inProgress) {
      return 'Items cannot be changed on a ${order.status.label} order.';
    }
    if (order.items[index].isReady == ready) {
      return 'This item is already marked ${ready ? 'ready' : 'not ready'}.';
    }
    return null;
  }

  static bool matches(StaffOrder order, OrderFilter filter) {
    final status = order.displayStatus;
    switch (filter) {
      case OrderFilter.all:
        return true;
      case OrderFilter.newOrders:
        return status == DisplayStatus.placed || status == DisplayStatus.received;
      case OrderFilter.inProgress:
        return status == DisplayStatus.inProgress;
      case OrderFilter.partlyReady:
        return status == DisplayStatus.partlyReady;
      case OrderFilter.ready:
        return status == DisplayStatus.ready;
      case OrderFilter.collected:
        return status == DisplayStatus.collected;
    }
  }

  static List<StaffOrder> filter(List<StaffOrder> orders, OrderFilter filter) =>
      orders.where((o) => matches(o, filter)).toList();

  /// Newest first. Orders whose server timestamp has not arrived yet (null)
  /// are treated as the newest.
  static List<StaffOrder> sortNewestFirst(List<StaffOrder> orders) {
    final far = DateTime.fromMillisecondsSinceEpoch(8640000000000000, isUtc: true);
    final sorted = List<StaffOrder>.of(orders);
    sorted.sort((a, b) => (b.createdAt ?? far).compareTo(a.createdAt ?? far));
    return sorted;
  }

  static StaffOrderCounts counts(List<StaffOrder> orders) {
    var fresh = 0, progress = 0, partly = 0, ready = 0, collected = 0;
    for (final order in orders) {
      switch (order.displayStatus) {
        case DisplayStatus.placed:
        case DisplayStatus.received:
          fresh++;
        case DisplayStatus.inProgress:
          progress++;
        case DisplayStatus.partlyReady:
          partly++;
        case DisplayStatus.ready:
          ready++;
        case DisplayStatus.collected:
          collected++;
      }
    }
    return StaffOrderCounts(newOrders: fresh, inProgress: progress, partlyReady: partly, ready: ready, collected: collected);
  }
}
