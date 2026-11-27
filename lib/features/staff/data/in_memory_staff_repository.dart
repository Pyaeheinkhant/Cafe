import 'dart:async';

import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_rules.dart';

/// Holds a value and re-emits it to every listener whenever it changes.
class _Feed<T> {
  _Feed(this._value);
  T _value;
  final StreamController<T> _changes = StreamController<T>.broadcast();

  T get value => _value;
  set value(T next) {
    _value = next;
    _changes.add(next);
  }

  Stream<T> get stream => Stream<T>.multi((controller) {
        controller.add(_value);
        final sub = _changes.stream.listen(controller.add);
        controller.onCancel = () => sub.cancel();
      });
}

/// DEMO / TEST repository. Data lives only in memory and is lost when the app
/// closes. It is NOT a backend integration. It applies the same OrderRules as
/// the Firestore repository, so UI behaviour matches.
class InMemoryStaffRepository implements StaffRepository {
  InMemoryStaffRepository({
    List<StaffOrder> orders = const [],
    List<StaffAmendment> amendments = const [],
    List<StaffTask> tasks = const [],
    List<MenuAvailabilityItem> menu = const [],
  })  : _orders = _Feed(List.of(orders)),
        _amendments = _Feed(List.of(amendments)),
        _tasks = _Feed(List.of(tasks)),
        _menu = _Feed(List.of(menu));

  /// Demo data matching the café used by the existing Customer demo (c1).
  factory InMemoryStaffRepository.demo({DateTime? now}) {
    final t = now ?? DateTime.now();
    StaffOrderItem item(String id, String name, int qty, double price, {String request = '', bool ready = false}) =>
        StaffOrderItem(menuItemId: id, name: name, quantity: qty, unitPrice: price, specialRequest: request, isReady: ready);

    final orders = <StaffOrder>[
      StaffOrder(
        id: 'demo-1043', cafeId: 'c1', orderNumber: 'CF-1043', tableNumber: 'T05', customerId: 'cust-demo-1',
        status: StaffOrderStatus.placed, createdAt: t.subtract(const Duration(minutes: 2)), total: 42,
        items: [item('m1', 'Iced Latte', 2, 12, request: 'Less sugar'), item('m4', 'Chicken Pesto Toastie', 1, 18, request: 'No onion')],
      ),
      StaffOrder(
        id: 'demo-1042', cafeId: 'c1', orderNumber: 'CF-1042', tableNumber: 'T02', customerId: 'cust-demo-2',
        status: StaffOrderStatus.inProgress, createdAt: t.subtract(const Duration(minutes: 9)), total: 24,
        items: [item('m2', 'Butter Croissant', 1, 9, ready: true), item('m3', 'Matcha Oat Latte', 1, 15, request: 'Extra hot')],
      ),
      StaffOrder(
        id: 'demo-1041', cafeId: 'c1', orderNumber: 'CF-1041', collectionNumber: '7',
        status: StaffOrderStatus.received, createdAt: t.subtract(const Duration(minutes: 14)), total: 12,
        items: [item('m1', 'Iced Latte', 1, 12)],
      ),
      StaffOrder(
        id: 'demo-1040', cafeId: 'c1', orderNumber: 'CF-1040', collectionNumber: '6',
        status: StaffOrderStatus.ready, createdAt: t.subtract(const Duration(minutes: 20)), total: 18,
        items: [item('m2', 'Butter Croissant', 2, 9, ready: true)],
      ),
      StaffOrder(
        id: 'demo-1039', cafeId: 'c1', orderNumber: 'CF-1039', tableNumber: 'T01',
        status: StaffOrderStatus.collected, createdAt: t.subtract(const Duration(minutes: 45)), total: 15,
        items: [item('m3', 'Matcha Oat Latte', 1, 15, ready: true)],
      ),
    ];
    return InMemoryStaffRepository(
      orders: orders,
      amendments: [
        StaffAmendment(
          id: 'demo-am-1', orderId: 'demo-1043', cafeId: 'c1', orderNumber: 'CF-1043',
          requestedChanges: 'Change one Iced Latte to oat milk.', status: AmendmentStatus.pending,
          requestedBy: 'cust-demo-1', createdAt: t.subtract(const Duration(minutes: 1)),
        ),
      ],
      tasks: [
        StaffTask(
          id: 'demo-task-1', cafeId: 'c1', description: 'Check special request for Order CF-1043',
          status: TaskStatus.pending, orderId: 'demo-1043', createdAt: t.subtract(const Duration(minutes: 2)),
        ),
      ],
      menu: const [
        MenuAvailabilityItem(id: 'm1', cafeId: 'c1', name: 'Iced Latte', category: 'Coffee', price: 12, available: true),
        MenuAvailabilityItem(id: 'm2', cafeId: 'c1', name: 'Butter Croissant', category: 'Bakery', price: 9, available: true),
        MenuAvailabilityItem(id: 'm3', cafeId: 'c1', name: 'Matcha Oat Latte', category: 'Coffee', price: 15, available: true),
        MenuAvailabilityItem(id: 'm4', cafeId: 'c1', name: 'Chicken Pesto Toastie', category: 'Food', price: 18, available: false),
      ],
    );
  }

  final _Feed<List<StaffOrder>> _orders;
  final _Feed<List<StaffAmendment>> _amendments;
  final _Feed<List<StaffTask>> _tasks;
  final _Feed<List<MenuAvailabilityItem>> _menu;
  int _taskCounter = 0;

  @override
  bool get isDemo => true;

  StaffOrder _findOrder(String id) {
    for (final order in _orders.value) {
      if (order.id == id) return order;
    }
    throw const StaffException('This order no longer exists.');
  }

  void _replaceOrder(StaffOrder updated) {
    _orders.value = [for (final o in _orders.value) o.id == updated.id ? updated : o];
  }

  @override
  Stream<List<StaffOrder>> watchOrders(String cafeId) =>
      _orders.stream.map((all) => OrderRules.sortNewestFirst(all.where((o) => o.cafeId == cafeId).toList()));

  @override
  Stream<StaffOrder?> watchOrder(String orderId) => _orders.stream.map((all) {
        for (final o in all) {
          if (o.id == orderId) return o;
        }
        return null;
      });

  @override
  Future<void> advanceStatus(String orderId, StaffOrderStatus to) async {
    final order = _findOrder(orderId);
    final error = OrderRules.validateTransition(order, to);
    if (error != null) throw StaffException(error);
    _replaceOrder(order.copyWith(status: to, updatedAt: DateTime.now()));
  }

  @override
  Future<void> setItemReady(String orderId, int itemIndex, bool isReady) async {
    final order = _findOrder(orderId);
    final error = OrderRules.validateItemToggle(order, itemIndex, isReady);
    if (error != null) throw StaffException(error);
    final items = [
      for (var i = 0; i < order.items.length; i++) i == itemIndex ? order.items[i].copyWith(isReady: isReady) : order.items[i],
    ];
    _replaceOrder(order.copyWith(items: items, updatedAt: DateTime.now()));
  }

  @override
  Stream<List<StaffAmendment>> watchAmendments(String cafeId) =>
      _amendments.stream.map((all) => all.where((a) => a.cafeId == cafeId).toList());

  @override
  Future<void> respondToAmendment({
    required String amendmentId,
    required bool accept,
    required String staffName,
    String note = '',
  }) async {
    final list = _amendments.value;
    final index = list.indexWhere((a) => a.id == amendmentId);
    if (index < 0) throw const StaffException('This amendment request no longer exists.');
    final current = list[index];
    if (current.status != AmendmentStatus.pending) {
      throw StaffException('This amendment has already been ${current.status.label.toLowerCase()}.');
    }
    final updated = StaffAmendment(
      id: current.id, orderId: current.orderId, cafeId: current.cafeId, orderNumber: current.orderNumber,
      requestedChanges: current.requestedChanges, requestedBy: current.requestedBy, createdAt: current.createdAt,
      status: accept ? AmendmentStatus.accepted : AmendmentStatus.rejected,
      responseNote: note, respondedAt: DateTime.now(), respondedBy: staffName,
    );
    _amendments.value = [for (final a in list) a.id == amendmentId ? updated : a];
  }

  @override
  Stream<List<StaffTask>> watchTasks(String cafeId) => _tasks.stream.map((all) {
        final mine = all.where((t) => t.cafeId == cafeId).toList();
        mine.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
        return mine;
      });

  @override
  Future<void> createTask({
    required String cafeId,
    required String description,
    required String createdBy,
    String? orderId,
  }) async {
    final text = description.trim();
    if (text.isEmpty) throw const StaffException('Please enter a task description.');
    _taskCounter++;
    _tasks.value = [
      ..._tasks.value,
      StaffTask(
        id: 'task-$_taskCounter', cafeId: cafeId, description: text, status: TaskStatus.pending,
        orderId: orderId, createdAt: DateTime.now(), createdBy: createdBy,
      ),
    ];
  }

  StaffTask _findTask(String id) {
    for (final t in _tasks.value) {
      if (t.id == id) return t;
    }
    throw const StaffException('This task no longer exists.');
  }

  StaffTask _copyTask(StaffTask t, {TaskStatus? status, DateTime? completedAt, String? note}) => StaffTask(
        id: t.id, cafeId: t.cafeId, description: t.description, orderId: t.orderId, createdAt: t.createdAt,
        createdBy: t.createdBy, status: status ?? t.status, completedAt: completedAt ?? t.completedAt,
        handoverNote: note ?? t.handoverNote,
      );

  @override
  Future<void> completeTask(String taskId) async {
    final task = _findTask(taskId);
    if (task.status == TaskStatus.completed) throw const StaffException('This task is already completed.');
    final updated = _copyTask(task, status: TaskStatus.completed, completedAt: DateTime.now());
    _tasks.value = [for (final t in _tasks.value) t.id == taskId ? updated : t];
  }

  @override
  Future<void> setHandoverNote(String taskId, String note) async {
    final updated = _copyTask(_findTask(taskId), note: note.trim());
    _tasks.value = [for (final t in _tasks.value) t.id == taskId ? updated : t];
  }

  @override
  Stream<List<MenuAvailabilityItem>> watchMenu(String cafeId) =>
      _menu.stream.map((all) => all.where((m) => m.cafeId == cafeId).toList());

  @override
  Future<void> setAvailability(String itemId, bool available) async {
    final index = _menu.value.indexWhere((m) => m.id == itemId);
    if (index < 0) throw const StaffException('This menu item no longer exists.');
    _menu.value = [for (final m in _menu.value) m.id == itemId ? m.copyWith(available: available) : m];
  }
}
