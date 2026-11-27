import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';

StaffOrderItem makeItem(String name, {int qty = 1, double price = 10, String request = '', bool ready = false}) =>
    StaffOrderItem(menuItemId: name.toLowerCase(), name: name, quantity: qty, unitPrice: price, specialRequest: request, isReady: ready);

StaffOrder makeOrder({
  String id = 'o1',
  String number = 'CF-001',
  StaffOrderStatus status = StaffOrderStatus.placed,
  List<StaffOrderItem>? items,
  DateTime? createdAt,
  String cafeId = 'c1',
  String? table = 'T05',
  String? collection,
}) =>
    StaffOrder(
      id: id,
      cafeId: cafeId,
      orderNumber: number,
      tableNumber: table,
      collectionNumber: collection,
      status: status,
      createdAt: createdAt ?? DateTime(2026, 11, 1, 10, 0),
      total: 40,
      items: items ?? [makeItem('Iced Latte', qty: 2, request: 'Less sugar'), makeItem('Chicken Sandwich', request: 'No onion')],
    );
