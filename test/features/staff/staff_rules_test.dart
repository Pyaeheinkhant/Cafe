import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

void main() {
  group('Status transitions (UT-01..UT-05)', () {
    test('UT-01 follows Placed > Received > In Progress > Ready > Collected', () {
      expect(OrderRules.nextStatus(StaffOrderStatus.placed), StaffOrderStatus.received);
      expect(OrderRules.nextStatus(StaffOrderStatus.received), StaffOrderStatus.inProgress);
      expect(OrderRules.nextStatus(StaffOrderStatus.inProgress), StaffOrderStatus.ready);
      expect(OrderRules.nextStatus(StaffOrderStatus.ready), StaffOrderStatus.collected);
      expect(OrderRules.nextStatus(StaffOrderStatus.collected), isNull);
    });

    test('UT-02 allows the next step', () {
      final order = makeOrder(status: StaffOrderStatus.placed);
      expect(OrderRules.validateTransition(order, StaffOrderStatus.received), isNull);
    });

    test('UT-03 rejects skipping a step', () {
      final order = makeOrder(status: StaffOrderStatus.placed);
      expect(OrderRules.validateTransition(order, StaffOrderStatus.inProgress), isNotNull);
    });

    test('UT-04 rejects going backwards and changing a collected order', () {
      final ready = makeOrder(status: StaffOrderStatus.ready);
      final collected = makeOrder(status: StaffOrderStatus.collected);
      expect(OrderRules.validateTransition(ready, StaffOrderStatus.inProgress), isNotNull);
      expect(OrderRules.validateTransition(collected, StaffOrderStatus.placed), isNotNull);
      expect(OrderRules.validateTransition(collected, StaffOrderStatus.collected), isNotNull);
    });

    test('UT-05 rejects repeating the same step (duplicate press)', () {
      final order = makeOrder(status: StaffOrderStatus.received);
      expect(OrderRules.validateTransition(order, StaffOrderStatus.received), isNotNull);
    });
  });

  group('Readiness (UT-06..UT-10)', () {
    test('UT-06 no ready items = In Progress, not partly ready', () {
      final order = makeOrder(status: StaffOrderStatus.inProgress);
      expect(order.someItemsReady, isFalse);
      expect(order.displayStatus, DisplayStatus.inProgress);
    });

    test('UT-07 some ready and some not = Partly Ready', () {
      final order = makeOrder(status: StaffOrderStatus.inProgress, items: [makeItem('A', ready: true), makeItem('B')]);
      expect(order.displayStatus, DisplayStatus.partlyReady);
      expect(order.allItemsReady, isFalse);
    });

    test('UT-08 allItemsReady is true only when every item is ready', () {
      expect(makeOrder(items: [makeItem('A', ready: true), makeItem('B', ready: true)]).allItemsReady, isTrue);
      expect(makeOrder(items: [makeItem('A', ready: true), makeItem('B')]).allItemsReady, isFalse);
      expect(makeOrder(items: []).allItemsReady, isFalse);
    });

    test('UT-09 order cannot be marked Ready until all items are ready', () {
      final partial = makeOrder(status: StaffOrderStatus.inProgress, items: [makeItem('A', ready: true), makeItem('B')]);
      final complete = makeOrder(status: StaffOrderStatus.inProgress, items: [makeItem('A', ready: true), makeItem('B', ready: true)]);
      expect(OrderRules.validateTransition(partial, StaffOrderStatus.ready), isNotNull);
      expect(OrderRules.validateTransition(complete, StaffOrderStatus.ready), isNull);
    });

    test('UT-10 items can only be toggled while In Progress, and not twice', () {
      expect(OrderRules.validateItemToggle(makeOrder(status: StaffOrderStatus.received), 0, true), isNotNull);
      expect(OrderRules.validateItemToggle(makeOrder(status: StaffOrderStatus.ready), 0, false), isNotNull);
      final inProgress = makeOrder(status: StaffOrderStatus.inProgress);
      expect(OrderRules.validateItemToggle(inProgress, 0, true), isNull);
      expect(OrderRules.validateItemToggle(inProgress, 0, false), isNotNull); // already not ready
      expect(OrderRules.validateItemToggle(inProgress, 9, true), isNotNull); // out of range
    });
  });

  group('Filtering, sorting, counting (UT-11..UT-14)', () {
    final orders = [
      makeOrder(id: '1', status: StaffOrderStatus.placed, createdAt: DateTime(2026, 11, 1, 10, 0)),
      makeOrder(id: '2', status: StaffOrderStatus.received, createdAt: DateTime(2026, 11, 1, 10, 5)),
      makeOrder(id: '3', status: StaffOrderStatus.inProgress, createdAt: DateTime(2026, 11, 1, 10, 10)),
      makeOrder(id: '4', status: StaffOrderStatus.inProgress, createdAt: DateTime(2026, 11, 1, 10, 15), items: [makeItem('A', ready: true), makeItem('B')]),
      makeOrder(id: '5', status: StaffOrderStatus.ready, createdAt: DateTime(2026, 11, 1, 10, 20)),
      makeOrder(id: '6', status: StaffOrderStatus.collected, createdAt: DateTime(2026, 11, 1, 10, 25)),
    ];

    List<String> ids(OrderFilter f) => OrderRules.filter(orders, f).map((o) => o.id).toList();

    test('UT-11 filters by each tab', () {
      expect(ids(OrderFilter.all), ['1', '2', '3', '4', '5', '6']);
      expect(ids(OrderFilter.newOrders), ['1', '2']);
      expect(ids(OrderFilter.inProgress), ['3']);
      expect(ids(OrderFilter.partlyReady), ['4']);
      expect(ids(OrderFilter.ready), ['5']);
      expect(ids(OrderFilter.collected), ['6']);
    });

    test('UT-12 sorts newest first', () {
      expect(OrderRules.sortNewestFirst(orders).map((o) => o.id).toList(), ['6', '5', '4', '3', '2', '1']);
    });

    test('UT-13 counts orders from real data', () {
      final c = OrderRules.counts(orders);
      expect(c.newOrders, 2);
      expect(c.inProgress, 1);
      expect(c.partlyReady, 1);
      expect(c.ready, 1);
      expect(c.collected, 1);
      expect(c.total, 6);
    });

    test('UT-14 counts are zero for an empty list', () {
      expect(OrderRules.counts(const []).total, 0);
    });
  });

  group('Parsing (UT-15..UT-18)', () {
    test('UT-15 parses customer status values including capitalised "Placed"', () {
      expect(StaffOrderStatus.tryParse('Placed'), StaffOrderStatus.placed);
      expect(StaffOrderStatus.tryParse('inProgress'), StaffOrderStatus.inProgress);
      expect(StaffOrderStatus.tryParse('In Progress'), StaffOrderStatus.inProgress);
      expect(StaffOrderStatus.tryParse('nonsense'), isNull);
      expect(StaffOrderStatus.tryParse(null), isNull);
    });

    test('UT-16 tryFromMap builds an order with special requests', () {
      final order = StaffOrder.tryFromMap('abc', {
        'cafeId': 'c1',
        'orderNumber': 'CF-9',
        'tableNumber': 'T01',
        'status': 'Placed',
        'total': 24,
        'items': [
          {'menuItemId': 'm1', 'name': 'Iced Latte', 'quantity': 2, 'unitPrice': 12, 'specialRequest': 'Less sugar', 'isReady': false},
        ],
      });
      expect(order, isNotNull);
      expect(order!.orderNumber, 'CF-9');
      expect(order.itemCount, 2);
      expect(order.hasSpecialRequests, isTrue);
      expect(order.locationLabel, 'Table T01');
    });

    test('UT-17 tryFromMap rejects invalid data instead of throwing', () {
      expect(StaffOrder.tryFromMap('x', null), isNull);
      expect(StaffOrder.tryFromMap('x', {'status': 'bogus', 'items': []}), isNull);
      expect(StaffOrder.tryFromMap('x', {'status': 'placed'}), isNull);
      expect(StaffOrder.tryFromMap('x', {'status': 'placed', 'items': ['not a map']}), isNull);
    });

    test('UT-18 collection number is used when there is no table', () {
      final order = makeOrder(table: null, collection: '12');
      expect(order.locationLabel, 'Collection #12');
    });
  });
}
