// Staff Module data models. Pure Dart (no Flutter / Firebase imports) so the
// business rules can be unit-tested without a device or a Firebase project.

/// Error with a message that is safe to show to staff.
class StaffException implements Exception {
  const StaffException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Stored order lifecycle. Names match the Customer module's `OrderStatus`
/// enum (placed, received, inProgress, ready, collected) so both modules can
/// read the same Firestore `status` value.
enum StaffOrderStatus {
  placed('Placed'),
  received('Received'),
  inProgress('In Progress'),
  ready('Ready'),
  collected('Collected');

  const StaffOrderStatus(this.label);
  final String label;

  /// Value written to Firestore.
  String get storageValue => label;

  /// Tolerant parser: accepts 'inProgress', 'In Progress', 'in_progress',
  /// 'Placed' (the capitalised value written by the existing createOrder).
  static StaffOrderStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    final key = raw.toLowerCase().replaceAll(RegExp(r'[\s_\-]'), '');
    for (final status in values) {
      if (status.name.toLowerCase() == key) return status;
    }
    return null;
  }
}

/// Status shown to staff. `partlyReady` is DERIVED from item readiness and is
/// never stored, so the Customer module's status enum stays unchanged.
enum DisplayStatus {
  placed('Placed'),
  received('Received'),
  inProgress('In Progress'),
  partlyReady('Partly Ready'),
  ready('Ready'),
  collected('Collected');

  const DisplayStatus(this.label);
  final String label;
}

/// Converts Firestore Timestamp / DateTime / epoch millis to DateTime.
DateTime? parseTimestamp(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  try {
    final converted = (value as dynamic).toDate();
    if (converted is DateTime) return converted;
  } catch (_) {
    // Not a Timestamp-like object.
  }
  return null;
}

double _toDouble(Object? v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);
int _toInt(Object? v, {int fallback = 0}) => v is num ? v.toInt() : (int.tryParse('$v') ?? fallback);
String? _optionalString(Object? v) {
  if (v == null) return null;
  final text = '$v'.trim();
  return text.isEmpty ? null : text;
}

/// One order line. Readiness is LINE-LEVEL (applies to all units in the line).
class StaffOrderItem {
  const StaffOrderItem({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.specialRequest = '',
    this.isReady = false,
  });

  final String menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;
  final String specialRequest;
  final bool isReady;

  bool get hasSpecialRequest => specialRequest.trim().isNotEmpty;
  double get lineTotal => unitPrice * quantity;

  factory StaffOrderItem.fromMap(Map<String, dynamic> map) {
    final name = '${map['name'] ?? ''}'.trim();
    return StaffOrderItem(
      menuItemId: '${map['menuItemId'] ?? ''}',
      name: name.isEmpty ? 'Unnamed item' : name,
      quantity: _toInt(map['quantity'] ?? map['qty'], fallback: 1),
      unitPrice: _toDouble(map['unitPrice'] ?? map['price']),
      specialRequest: '${map['specialRequest'] ?? map['note'] ?? ''}'.trim(),
      isReady: map['isReady'] == true,
    );
  }

  StaffOrderItem copyWith({bool? isReady}) => StaffOrderItem(
        menuItemId: menuItemId,
        name: name,
        quantity: quantity,
        unitPrice: unitPrice,
        specialRequest: specialRequest,
        isReady: isReady ?? this.isReady,
      );
}

class StaffOrder {
  const StaffOrder({
    required this.id,
    required this.cafeId,
    required this.orderNumber,
    required this.items,
    required this.total,
    required this.status,
    this.createdAt,
    this.updatedAt,
    this.customerId,
    this.tableNumber,
    this.collectionNumber,
  });

  final String id;
  final String cafeId;
  final String orderNumber;
  final List<StaffOrderItem> items;
  final double total;
  final StaffOrderStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? customerId;
  final String? tableNumber;
  final String? collectionNumber;

  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
  int get readyItemCount => items.where((i) => i.isReady).length;
  bool get allItemsReady => items.isNotEmpty && items.every((i) => i.isReady);
  bool get someItemsReady => items.any((i) => i.isReady);
  bool get hasSpecialRequests => items.any((i) => i.hasSpecialRequest);

  String get locationLabel {
    if (tableNumber != null) return 'Table $tableNumber';
    if (collectionNumber != null) return 'Collection #$collectionNumber';
    return 'No table / collection no.';
  }

  /// Partly ready = at least one ready item AND at least one unfinished item,
  /// while the order is being prepared.
  DisplayStatus get displayStatus {
    switch (status) {
      case StaffOrderStatus.placed:
        return DisplayStatus.placed;
      case StaffOrderStatus.received:
        return DisplayStatus.received;
      case StaffOrderStatus.inProgress:
        return (someItemsReady && !allItemsReady) ? DisplayStatus.partlyReady : DisplayStatus.inProgress;
      case StaffOrderStatus.ready:
        return DisplayStatus.ready;
      case StaffOrderStatus.collected:
        return DisplayStatus.collected;
    }
  }

  /// Returns null when the data is unusable (unknown status or malformed items)
  /// so one bad document never crashes the whole list.
  static StaffOrder? tryFromMap(String id, Map<String, dynamic>? data) {
    if (data == null) return null;
    final status = StaffOrderStatus.tryParse(data['status']);
    final rawItems = data['items'];
    if (status == null || rawItems is! List) return null;
    final items = <StaffOrderItem>[];
    for (final raw in rawItems) {
      if (raw is! Map) return null;
      items.add(StaffOrderItem.fromMap(Map<String, dynamic>.from(raw)));
    }
    final total = data['total'] == null ? items.fold<double>(0, (s, i) => s + i.lineTotal) : _toDouble(data['total']);
    return StaffOrder(
      id: id,
      cafeId: '${data['cafeId'] ?? ''}',
      orderNumber: _optionalString(data['orderNumber']) ?? id,
      items: items,
      total: total,
      status: status,
      createdAt: parseTimestamp(data['createdAt']),
      updatedAt: parseTimestamp(data['updatedAt']),
      customerId: _optionalString(data['customerId']),
      tableNumber: _optionalString(data['tableNumber']),
      collectionNumber: _optionalString(data['collectionNumber']),
    );
  }

  StaffOrder copyWith({StaffOrderStatus? status, List<StaffOrderItem>? items, DateTime? updatedAt}) => StaffOrder(
        id: id,
        cafeId: cafeId,
        orderNumber: orderNumber,
        items: items ?? this.items,
        total: total,
        status: status ?? this.status,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        customerId: customerId,
        tableNumber: tableNumber,
        collectionNumber: collectionNumber,
      );
}
