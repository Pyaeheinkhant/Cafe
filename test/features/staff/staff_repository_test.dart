import 'package:cafe_ordering_app/features/staff/data/in_memory_staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

void main() {
  test('RT-01 item readiness persists in the repository and updates the stream', () async {
    final repo = InMemoryStaffRepository(orders: [makeOrder(status: StaffOrderStatus.inProgress)]);
    await repo.setItemReady('o1', 0, true);
    final order = await repo.watchOrder('o1').first;
    expect(order!.items[0].isReady, isTrue);
    expect(order.items[1].isReady, isFalse);
  });

  test('RT-02 full lifecycle works and a second identical call is rejected', () async {
    final repo = InMemoryStaffRepository(orders: [makeOrder()]);
    await repo.advanceStatus('o1', StaffOrderStatus.received);
    await repo.advanceStatus('o1', StaffOrderStatus.inProgress);
    await repo.setItemReady('o1', 0, true);
    await repo.setItemReady('o1', 1, true);
    await repo.advanceStatus('o1', StaffOrderStatus.ready);
    await repo.advanceStatus('o1', StaffOrderStatus.collected);
    expect((await repo.watchOrder('o1').first)!.status, StaffOrderStatus.collected);
    await expectLater(() => repo.advanceStatus('o1', StaffOrderStatus.collected), throwsA(isA<StaffException>()));
  });

  test('RT-03 cannot mark ready before all items are ready', () async {
    final repo = InMemoryStaffRepository(orders: [makeOrder(status: StaffOrderStatus.inProgress)]);
    await expectLater(() => repo.advanceStatus('o1', StaffOrderStatus.ready), throwsA(isA<StaffException>()));
  });

  test('RT-04 missing order throws a friendly StaffException', () async {
    final repo = InMemoryStaffRepository();
    await expectLater(() => repo.advanceStatus('nope', StaffOrderStatus.received), throwsA(isA<StaffException>()));
  });

  test('RT-05 amendment decision is stored, original order is unchanged, cannot be decided twice', () async {
    final order = makeOrder();
    final repo = InMemoryStaffRepository(orders: [order], amendments: [
      const StaffAmendment(id: 'a1', orderId: 'o1', cafeId: 'c1', orderNumber: 'CF-001', requestedChanges: 'Oat milk', status: AmendmentStatus.pending),
    ]);
    await repo.respondToAmendment(amendmentId: 'a1', accept: false, staffName: 'Eaint', note: 'Already made');
    final list = await repo.watchAmendments('c1').first;
    expect(list.single.status, AmendmentStatus.rejected);
    expect(list.single.responseNote, 'Already made');
    expect((await repo.watchOrder('o1').first)!.items.length, order.items.length);
    await expectLater(() => repo.respondToAmendment(amendmentId: 'a1', accept: true, staffName: 'Eaint'), throwsA(isA<StaffException>()));
  });

  test('RT-06 tasks can be created, given a handover note and completed once', () async {
    final repo = InMemoryStaffRepository();
    await repo.createTask(cafeId: 'c1', description: 'Prepare Order CF001', createdBy: 'Eaint');
    var tasks = await repo.watchTasks('c1').first;
    expect(tasks.single.status, TaskStatus.pending);
    await repo.setHandoverNote(tasks.single.id, 'Customer waiting at table 5');
    await repo.completeTask(tasks.single.id);
    tasks = await repo.watchTasks('c1').first;
    expect(tasks.single.status, TaskStatus.completed);
    expect(tasks.single.handoverNote, 'Customer waiting at table 5');
    await expectLater(() => repo.completeTask(tasks.single.id), throwsA(isA<StaffException>()));
    await expectLater(() => repo.createTask(cafeId: 'c1', description: '  ', createdBy: 'x'), throwsA(isA<StaffException>()));
  });

  test('RT-07 availability changes only the available flag', () async {
    final repo = InMemoryStaffRepository(menu: const [
      MenuAvailabilityItem(id: 'm1', cafeId: 'c1', name: 'Iced Latte', category: 'Coffee', price: 12, available: true),
    ]);
    await repo.setAvailability('m1', false);
    final item = (await repo.watchMenu('c1').first).single;
    expect(item.available, isFalse);
    expect(item.price, 12);
  });
}
