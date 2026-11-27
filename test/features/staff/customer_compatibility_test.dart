import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('staff reads existing customer order fields without losing quantities or requests', () {
    final order = StaffOrder.tryFromMap('order1', {
      'cafeId': 'cafe1', 'status': 'Placed', 'total': 24,
      'items': [{'menuItemId': 'latte', 'name': 'Latte', 'qty': 2, 'price': 12, 'note': 'No sugar'}],
    })!;
    expect(order.itemCount, 2);
    expect(order.items.single.lineTotal, 24);
    expect(order.items.single.specialRequest, 'No sugar');
  });
  test('staff writes the lifecycle values used by customer tracking and owner finance', () {
    expect(StaffOrderStatus.values.map((s) => s.storageValue),
      ['Placed', 'Received', 'In Progress', 'Ready', 'Collected']);
  });
}
