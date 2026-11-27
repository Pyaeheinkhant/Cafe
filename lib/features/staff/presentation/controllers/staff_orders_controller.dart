import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_rules.dart';

/// Holds the live order list for one café (loading / error / data / filter).
/// Shared by the Dashboard and Orders screens so both show the same data.
class StaffOrdersController extends ChangeNotifier {
  StaffOrdersController({required this.repository, required this.cafeId});

  final StaffRepository repository;
  final String cafeId;

  StreamSubscription<List<StaffOrder>>? _subscription;
  List<StaffOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  OrderFilter _filter = OrderFilter.all;
  bool _disposed = false;

  List<StaffOrder> get orders => _orders;
  bool get loading => _loading;
  String? get error => _error;
  OrderFilter get filter => _filter;
  List<StaffOrder> get filteredOrders => OrderRules.filter(_orders, _filter);
  StaffOrderCounts get counts => OrderRules.counts(_orders);

  set filter(OrderFilter value) {
    _filter = value;
    _notify();
  }

  /// Starts listening to the order stream.
  void start() {
    _listen();
  }

  /// Pull-to-refresh: re-subscribes and waits for the first result.
  Future<void> refresh() {
    _loading = true;
    _error = null;
    _notify();
    return _listen().timeout(const Duration(seconds: 8), onTimeout: () {});
  }

  Future<void> _listen() {
    _subscription?.cancel();
    final firstResult = Completer<void>();
    _subscription = repository.watchOrders(cafeId).listen(
      (orders) {
        _orders = OrderRules.sortNewestFirst(orders);
        _loading = false;
        _error = null;
        _notify();
        if (!firstResult.isCompleted) firstResult.complete();
      },
      onError: (Object error) {
        _error = error is StaffException ? error.message : 'Could not load orders. Please try again.';
        _loading = false;
        _notify();
        if (!firstResult.isCompleted) firstResult.complete();
      },
    );
    return firstResult.future;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
