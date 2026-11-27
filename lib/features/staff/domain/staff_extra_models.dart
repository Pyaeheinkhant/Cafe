// Models for amendments, tasks and menu availability (pure Dart).
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';

enum AmendmentStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected');

  const AmendmentStatus(this.label);
  final String label;

  static AmendmentStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final s in values) {
      if (s.name == raw.toLowerCase().trim()) return s;
    }
    return null;
  }
}

/// A customer's request to change an order. The original order is never
/// overwritten; the decision is stored on this separate document.
class StaffAmendment {
  const StaffAmendment({
    required this.id,
    required this.orderId,
    required this.cafeId,
    required this.orderNumber,
    required this.requestedChanges,
    required this.status,
    this.requestedBy,
    this.responseNote = '',
    this.createdAt,
    this.respondedAt,
    this.respondedBy,
  });

  final String id, orderId, cafeId, orderNumber, requestedChanges;
  final AmendmentStatus status;
  final String? requestedBy, respondedBy;
  final String responseNote;
  final DateTime? createdAt, respondedAt;

  static StaffAmendment? tryFromMap(String id, Map<String, dynamic>? data) {
    if (data == null) return null;
    final status = AmendmentStatus.tryParse(data['status']);
    final orderId = '${data['orderId'] ?? ''}';
    if (status == null || orderId.isEmpty) return null;
    return StaffAmendment(
      id: id,
      orderId: orderId,
      cafeId: '${data['cafeId'] ?? ''}',
      orderNumber: '${data['orderNumber'] ?? orderId}',
      requestedChanges: '${data['requestedChanges'] ?? ''}',
      status: status,
      requestedBy: data['requestedBy'] == null ? null : '${data['requestedBy']}',
      responseNote: '${data['responseNote'] ?? ''}',
      createdAt: parseTimestamp(data['createdAt']),
      respondedAt: parseTimestamp(data['respondedAt']),
      respondedBy: data['respondedBy'] == null ? null : '${data['respondedBy']}',
    );
  }
}

enum TaskStatus {
  pending('Pending'),
  completed('Completed');

  const TaskStatus(this.label);
  final String label;

  static TaskStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final s in values) {
      if (s.name == raw.toLowerCase().trim()) return s;
    }
    return null;
  }
}

class StaffTask {
  const StaffTask({
    required this.id,
    required this.cafeId,
    required this.description,
    required this.status,
    this.orderId,
    this.createdAt,
    this.completedAt,
    this.handoverNote = '',
    this.createdBy,
  });

  final String id, cafeId, description, handoverNote;
  final TaskStatus status;
  final String? orderId, createdBy;
  final DateTime? createdAt, completedAt;

  static StaffTask? tryFromMap(String id, Map<String, dynamic>? data) {
    if (data == null) return null;
    final status = TaskStatus.tryParse(data['status']);
    final description = '${data['description'] ?? ''}'.trim();
    if (status == null || description.isEmpty) return null;
    return StaffTask(
      id: id,
      cafeId: '${data['cafeId'] ?? ''}',
      description: description,
      status: status,
      orderId: data['orderId'] == null ? null : '${data['orderId']}',
      createdAt: parseTimestamp(data['createdAt']),
      completedAt: parseTimestamp(data['completedAt']),
      handoverNote: '${data['handoverNote'] ?? ''}',
      createdBy: data['createdBy'] == null ? null : '${data['createdBy']}',
    );
  }
}

/// Menu item as seen by staff. Price is read-only for staff.
class MenuAvailabilityItem {
  const MenuAvailabilityItem({
    required this.id,
    required this.cafeId,
    required this.name,
    required this.category,
    required this.price,
    required this.available,
  });

  final String id, cafeId, name, category;
  final double price;
  final bool available;

  MenuAvailabilityItem copyWith({bool? available}) => MenuAvailabilityItem(
        id: id,
        cafeId: cafeId,
        name: name,
        category: category,
        price: price,
        available: available ?? this.available,
      );

  static MenuAvailabilityItem? tryFromMap(String id, Map<String, dynamic>? data) {
    if (data == null) return null;
    final name = '${data['name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    final price = data['price'];
    return MenuAvailabilityItem(
      id: id,
      cafeId: '${data['cafeId'] ?? ''}',
      name: name,
      category: '${data['category'] ?? ''}',
      price: price is num ? price.toDouble() : (double.tryParse('$price') ?? 0),
      available: data['available'] != false,
    );
  }
}
