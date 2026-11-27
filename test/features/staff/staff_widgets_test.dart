import 'dart:async';

import 'package:cafe_ordering_app/features/staff/data/in_memory_staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_dashboard.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_order_details.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_orders.dart';
import 'package:cafe_ordering_app/features/staff/presentation/controllers/staff_orders_controller.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_session.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_data.dart';

const _session = StaffSession(uid: 'u1', displayName: 'Eaint', cafeId: 'c1', cafeName: 'Brew & Bloom', isDemo: true);

Future<void> _tallScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(600, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

StaffOrdersController _controller(InMemoryStaffRepository repo) {
  final controller = StaffOrdersController(repository: repo, cafeId: 'c1')..start();
  addTearDown(controller.dispose);
  return controller;
}

Widget _dashboard(StaffOrdersController c, {void Function(StaffOrder)? onOpen}) => MaterialApp(
      home: Scaffold(
        body: StaffDashboard(
          controller: c,
          session: _session,
          onOpenOrder: onOpen ?? (_) {},
          onViewAllOrders: () {},
          onOpenAmendments: () {},
        ),
      ),
    );

String _summary(WidgetTester tester, String label) =>
    (tester.widget<Text>(find.byKey(ValueKey('summary-value-$label'))).data) ?? '';

void main() {
  final orders = [
    makeOrder(id: '1', number: 'CF-001', status: StaffOrderStatus.placed),
    makeOrder(id: '2', number: 'CF-002', status: StaffOrderStatus.inProgress, items: [makeItem('A', ready: true), makeItem('B')]),
    makeOrder(id: '3', number: 'CF-003', status: StaffOrderStatus.ready, items: [makeItem('A', ready: true)]),
  ];

  group('Dashboard (WT-01..WT-04)', () {
    testWidgets('WT-01 shows header, summary counts from data and order cards', (tester) async {
      await _tallScreen(tester);
      await tester.pumpWidget(_dashboard(_controller(InMemoryStaffRepository(orders: orders))));
      await tester.pumpAndSettle();
      expect(find.text('Staff Dashboard'), findsOneWidget);
      expect(find.text('Brew & Bloom'), findsOneWidget);
      expect(_summary(tester, 'New Orders'), '1');
      expect(_summary(tester, 'In Progress'), '0');
      expect(_summary(tester, 'Partly Ready'), '1');
      expect(_summary(tester, 'Ready for Collection'), '1');
      expect(find.text('CF-001'), findsOneWidget);
      expect(find.text('View Details'), findsNWidgets(3));
    });

    testWidgets('WT-02 order cards show the special request indicator', (tester) async {
      await _tallScreen(tester);
      await tester.pumpWidget(_dashboard(_controller(InMemoryStaffRepository(orders: [makeOrder()]))));
      await tester.pumpAndSettle();
      expect(find.text('Special request'), findsOneWidget);
      expect(find.text('NEW'), findsOneWidget);
    });

    testWidgets('WT-03 shows an empty state when there are no orders', (tester) async {
      await _tallScreen(tester);
      await tester.pumpWidget(_dashboard(_controller(InMemoryStaffRepository())));
      await tester.pumpAndSettle();
      expect(find.text('No incoming orders right now.'), findsOneWidget);
      expect(_summary(tester, 'New Orders'), '0');
    });

    testWidgets('WT-04 shows a loading indicator before data arrives', (tester) async {
      await _tallScreen(tester);
      await tester.pumpWidget(_dashboard(_controller(_NeverLoadsRepository())));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('WT-05 tapping View Details calls onOpenOrder', (tester) async {
      await _tallScreen(tester);
      StaffOrder? opened;
      await tester.pumpWidget(_dashboard(_controller(InMemoryStaffRepository(orders: [makeOrder()])), onOpen: (o) => opened = o));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Details'));
      expect(opened?.id, 'o1');
    });

    testWidgets('WT-06 shows a friendly message when loading fails', (tester) async {
      await _tallScreen(tester);
      await tester.pumpWidget(_dashboard(_controller(_FailingRepository())));
      await tester.pumpAndSettle();
      expect(find.text('You do not have permission.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('Orders list (WT-07..WT-08)', () {
    testWidgets('WT-07 filter chips narrow the list', (tester) async {
      await _tallScreen(tester);
      final c = _controller(InMemoryStaffRepository(orders: orders));
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: StaffOrdersScreen(controller: c, onOpenOrder: (_) {}))));
      await tester.pumpAndSettle();
      expect(find.text('CF-001'), findsOneWidget);
      expect(find.text('CF-003'), findsOneWidget);
      await tester.ensureVisible(find.text('Ready (1)'));
      await tester.tap(find.text('Ready (1)'));
      await tester.pumpAndSettle();
      expect(find.text('CF-003'), findsOneWidget);
      expect(find.text('CF-001'), findsNothing);
    });

    testWidgets('WT-08 empty filter shows "No new orders available."', (tester) async {
      await _tallScreen(tester);
      final c = _controller(InMemoryStaffRepository(orders: [makeOrder(status: StaffOrderStatus.ready, items: [makeItem('A', ready: true)])]));
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: StaffOrdersScreen(controller: c, onOpenOrder: (_) {}))));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New (0)'));
      await tester.pumpAndSettle();
      expect(find.text('No new orders available.'), findsOneWidget);
    });
  });

  group('Order details (WT-09..WT-13)', () {
    Future<InMemoryStaffRepository> open(WidgetTester tester, StaffOrder order) async {
      await _tallScreen(tester);
      final repo = InMemoryStaffRepository(orders: [order]);
      await tester.pumpWidget(MaterialApp(home: StaffOrderDetailsScreen(repository: repo, orderId: order.id)));
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('WT-09 displays items, quantities and special requests', (tester) async {
      await open(tester, makeOrder());
      expect(find.text('Iced Latte × 2'), findsOneWidget);
      expect(find.text('Chicken Sandwich × 1'), findsOneWidget);
      expect(find.text('Special request: Less sugar'), findsOneWidget);
      expect(find.text('Special request: No onion'), findsOneWidget);
      expect(find.text('Table T05'), findsOneWidget);
    });

    testWidgets('WT-10 status button advances the order', (tester) async {
      final repo = await open(tester, makeOrder());
      await tester.tap(find.text('Receive order'));
      await tester.pumpAndSettle();
      final order = await tester.runAsync(() => repo.watchOrder('o1').first);
      expect(order!.status, StaffOrderStatus.received);
      expect(find.text('Start preparing'), findsOneWidget);
    });

    testWidgets('WT-11 items cannot be ticked until the order is In Progress', (tester) async {
      await open(tester, makeOrder());
      final tile = tester.widget<CheckboxListTile>(find.byKey(const ValueKey('item-0')));
      expect(tile.onChanged, isNull);
    });

    testWidgets('WT-12 ticking items makes the order Partly Ready, then Mark order ready is enabled', (tester) async {
      await open(tester, makeOrder(status: StaffOrderStatus.inProgress));
      FilledButton readyButton() => tester.widget<FilledButton>(find.ancestor(of: find.text('Mark order ready'), matching: find.byWidgetPredicate((w) => w is FilledButton)));
      expect(readyButton().onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('item-0')));
      await tester.pumpAndSettle();
      expect(find.text('Partly Ready'), findsWidgets);
      expect(readyButton().onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey('item-1')));
      await tester.pumpAndSettle();
      expect(readyButton().onPressed, isNotNull);
    });

    testWidgets('WT-13 collected orders show no action button', (tester) async {
      await open(tester, makeOrder(status: StaffOrderStatus.collected, items: [makeItem('A', ready: true)]));
      expect(find.byWidgetPredicate((w) => w is FilledButton), findsNothing);
      expect(find.textContaining('has been collected'), findsOneWidget);
    });
  });

  group('Navigation shell (WT-14)', () {
    testWidgets('WT-14 bottom navigation switches between staff tabs', (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(home: StaffShell(repository: InMemoryStaffRepository.demo(), session: _session)));
      await tester.pumpAndSettle();
      expect(find.text('DEMO MODE – sample data in memory only. Nothing is saved to Firebase.'), findsOneWidget);
      final bar = find.byType(NavigationBar);
      for (final label in ['Orders', 'Tasks', 'Availability', 'Profile', 'Dashboard']) {
        await tester.tap(find.descendant(of: bar, matching: find.text(label)));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.descendant(of: bar, matching: find.text('Availability')));
      await tester.pumpAndSettle();
      expect(find.text('Iced Latte'), findsOneWidget);
    });
  });
}

/// Never emits, so the controller stays in its loading state.
class _NeverLoadsRepository extends InMemoryStaffRepository {
  @override
  Stream<List<StaffOrder>> watchOrders(String cafeId) => StreamController<List<StaffOrder>>().stream;
}

/// Always fails, to test error handling.
class _FailingRepository extends InMemoryStaffRepository {
  @override
  Stream<List<StaffOrder>> watchOrders(String cafeId) => Stream<List<StaffOrder>>.error(const StaffException('You do not have permission.'));
}
