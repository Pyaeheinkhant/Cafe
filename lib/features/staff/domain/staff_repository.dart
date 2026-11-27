import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';

/// Data boundary for the Staff Module. UI code only talks to this interface,
/// so it can run on Firestore (real) or in memory (demo / tests).
abstract class StaffRepository {
  /// True for the in-memory demo implementation (NOT a real backend).
  bool get isDemo;

  // Orders
  Stream<List<StaffOrder>> watchOrders(String cafeId);
  Stream<StaffOrder?> watchOrder(String orderId);
  Future<void> advanceStatus(String orderId, StaffOrderStatus to);
  Future<void> setItemReady(String orderId, int itemIndex, bool isReady);

  // Amendments
  Stream<List<StaffAmendment>> watchAmendments(String cafeId);
  Future<void> respondToAmendment({
    required String amendmentId,
    required bool accept,
    required String staffName,
    String note = '',
  });

  // Tasks and handover
  Stream<List<StaffTask>> watchTasks(String cafeId);
  Future<void> createTask({required String cafeId, required String description, required String createdBy, String? orderId});
  Future<void> completeTask(String taskId);
  Future<void> setHandoverNote(String taskId, String note);

  // Item availability (price is intentionally not editable here)
  Stream<List<MenuAvailabilityItem>> watchMenu(String cafeId);
  Future<void> setAvailability(String itemId, bool available);
}
