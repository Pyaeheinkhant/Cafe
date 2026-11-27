import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_rules.dart';

/// Firestore implementation. Uses the SAME `orders` documents as the Customer
/// module (collection names: orders, menuItems, orderAmendments, staffTasks).
///
/// Queries filter by `cafeId` only and sort on the client, so no composite
/// index is required. Every multi-field write runs in a transaction and
/// re-validates the rule against the freshly read document.
class FirestoreStaffRepository implements StaffRepository {
  FirestoreStaffRepository(this._db);
  final FirebaseFirestore _db;

  @override
  bool get isDemo => false;

  CollectionReference<Map<String, dynamic>> get _orders => _db.collection('orders');
  CollectionReference<Map<String, dynamic>> get _amendments => _db.collection('orderAmendments');
  CollectionReference<Map<String, dynamic>> get _tasks => _db.collection('staffTasks');
  CollectionReference<Map<String, dynamic>> get _menu => _db.collection('menuItems');

  static StaffException _mapError(Object error) {
    if (error is StaffException) return error;
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return const StaffException('You do not have permission to do this. Make sure you are signed in as staff for this café.');
        case 'unavailable':
        case 'deadline-exceeded':
        case 'network-request-failed':
          return const StaffException('No internet connection. Check your network and try again.');
        case 'not-found':
          return const StaffException('The record could not be found.');
        default:
          return StaffException('Database error (${error.code}). Please try again.');
      }
    }
    return const StaffException('Something went wrong. Please try again.');
  }

  /// Converts any stream error into a StaffException with a friendly message.
  Stream<T> _guard<T>(Stream<T> source) async* {
    try {
      await for (final value in source) {
        yield value;
      }
    } catch (error) {
      throw _mapError(error);
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      throw _mapError(error);
    }
  }

  List<T> _parse<T>(QuerySnapshot<Map<String, dynamic>> snap, T? Function(String, Map<String, dynamic>?) parser) {
    final result = <T>[];
    for (final doc in snap.docs) {
      final parsed = parser(doc.id, doc.data());
      if (parsed != null) result.add(parsed); // Invalid documents are skipped.
    }
    return result;
  }

  @override
  Stream<List<StaffOrder>> watchOrders(String cafeId) => _guard(
        _orders.where('cafeId', isEqualTo: cafeId).snapshots().map((snap) => OrderRules.sortNewestFirst(_parse(snap, StaffOrder.tryFromMap))),
      );

  @override
  Stream<StaffOrder?> watchOrder(String orderId) => _guard(
        _orders.doc(orderId).snapshots().map((doc) => doc.exists ? StaffOrder.tryFromMap(doc.id, doc.data()) : null),
      );

  @override
  Future<void> advanceStatus(String orderId, StaffOrderStatus to) => _run(
        () => _db.runTransaction<void>((tx) async {
          final ref = _orders.doc(orderId);
          final snap = await tx.get(ref);
          if (!snap.exists) throw const StaffException('This order no longer exists.');
          final order = StaffOrder.tryFromMap(snap.id, snap.data());
          if (order == null) throw const StaffException('This order has invalid data and cannot be updated.');
          final error = OrderRules.validateTransition(order, to);
          if (error != null) throw StaffException(error);
          tx.update(ref, {'status': to.storageValue, 'updatedAt': FieldValue.serverTimestamp()});
        }),
      );

  @override
  Future<void> setItemReady(String orderId, int itemIndex, bool isReady) => _run(
        () => _db.runTransaction<void>((tx) async {
          final ref = _orders.doc(orderId);
          final snap = await tx.get(ref);
          if (!snap.exists) throw const StaffException('This order no longer exists.');
          final order = StaffOrder.tryFromMap(snap.id, snap.data());
          if (order == null) throw const StaffException('This order has invalid data and cannot be updated.');
          final error = OrderRules.validateItemToggle(order, itemIndex, isReady);
          if (error != null) throw StaffException(error);
          // Edit the raw maps so unknown fields written by other modules survive.
          final rawItems = (snap.data()!['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          rawItems[itemIndex]['isReady'] = isReady;
          tx.update(ref, {'items': rawItems, 'updatedAt': FieldValue.serverTimestamp()});
        }),
      );

  @override
  Stream<List<StaffAmendment>> watchAmendments(String cafeId) => _guard(
        _amendments.where('cafeId', isEqualTo: cafeId).snapshots().map((snap) {
          final list = _parse(snap, StaffAmendment.tryFromMap);
          list.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
          return list;
        }),
      );

  @override
  Future<void> respondToAmendment({
    required String amendmentId,
    required bool accept,
    required String staffName,
    String note = '',
  }) =>
      _run(
        () => _db.runTransaction<void>((tx) async {
          final ref = _amendments.doc(amendmentId);
          final snap = await tx.get(ref);
          final amendment = snap.exists ? StaffAmendment.tryFromMap(snap.id, snap.data()) : null;
          if (amendment == null) throw const StaffException('This amendment request no longer exists.');
          if (amendment.status != AmendmentStatus.pending) {
            throw StaffException('This amendment has already been ${amendment.status.label.toLowerCase()}.');
          }
          // Only the amendment document changes; the original order is untouched.
          tx.update(ref, {
            'status': accept ? AmendmentStatus.accepted.name : AmendmentStatus.rejected.name,
            'responseNote': note.trim(),
            'respondedAt': FieldValue.serverTimestamp(),
            'respondedBy': staffName,
          });
        }),
      );

  @override
  Stream<List<StaffTask>> watchTasks(String cafeId) => _guard(
        _tasks.where('cafeId', isEqualTo: cafeId).snapshots().map((snap) {
          final list = _parse(snap, StaffTask.tryFromMap);
          list.sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
          return list;
        }),
      );

  @override
  Future<void> createTask({
    required String cafeId,
    required String description,
    required String createdBy,
    String? orderId,
  }) {
    final text = description.trim();
    if (text.isEmpty) throw const StaffException('Please enter a task description.');
    return _run(() async {
      await _tasks.add({
        'cafeId': cafeId,
        'orderId': orderId,
        'description': text,
        'status': TaskStatus.pending.name,
        'createdAt': FieldValue.serverTimestamp(),
        'completedAt': null,
        'handoverNote': '',
        'createdBy': createdBy,
      });
    });
  }

  @override
  Future<void> completeTask(String taskId) => _run(
        () => _db.runTransaction<void>((tx) async {
          final ref = _tasks.doc(taskId);
          final snap = await tx.get(ref);
          final task = snap.exists ? StaffTask.tryFromMap(snap.id, snap.data()) : null;
          if (task == null) throw const StaffException('This task no longer exists.');
          if (task.status == TaskStatus.completed) throw const StaffException('This task is already completed.');
          tx.update(ref, {'status': TaskStatus.completed.name, 'completedAt': FieldValue.serverTimestamp()});
        }),
      );

  @override
  Future<void> setHandoverNote(String taskId, String note) => _run(
        () => _tasks.doc(taskId).update({'handoverNote': note.trim()}),
      );

  @override
  Stream<List<MenuAvailabilityItem>> watchMenu(String cafeId) => _guard(
        _menu.where('cafeId', isEqualTo: cafeId).snapshots().map((snap) {
          final list = _parse(snap, MenuAvailabilityItem.tryFromMap);
          list.sort((a, b) => a.name.compareTo(b.name));
          return list;
        }),
      );

  @override
  Future<void> setAvailability(String itemId, bool available) => _run(
        () => _menu.doc(itemId).update({'available': available, 'updatedAt': FieldValue.serverTimestamp()}),
      );
}
