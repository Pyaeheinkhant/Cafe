import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/presentation/screens/item_availability_screen.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/order_amendments_screen.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/pending_tasks_screen.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_dashboard.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_order_details.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_orders.dart';
import 'package:cafe_ordering_app/features/staff/presentation/controllers/staff_orders_controller.dart';
import 'package:cafe_ordering_app/features/staff/presentation/screens/staff_profile_screen.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_session.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Staff navigation shell: Dashboard, Orders, Tasks, Availability, Profile.
/// Uses a bottom NavigationBar on phones and a NavigationRail on wide screens.
/// The repository and controller are passed through constructors so pushed
/// routes (order details, amendments) do not depend on an ancestor Provider.
class StaffShell extends StatefulWidget {
  const StaffShell({super.key, required this.repository, required this.session, this.onSignOut});

  final StaffRepository repository;
  final StaffSession session;
  final Future<void> Function()? onSignOut;

  @override
  State<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends State<StaffShell> {
  static const _titles = ['Staff Dashboard', 'Orders', 'Pending Tasks', 'Item Availability', 'Profile'];
  static const _destinations = [
    (Icons.dashboard_outlined, Icons.dashboard, 'Dashboard'),
    (Icons.receipt_long_outlined, Icons.receipt_long, 'Orders'),
    (Icons.checklist_outlined, Icons.checklist, 'Tasks'),
    (Icons.inventory_2_outlined, Icons.inventory_2, 'Availability'),
    (Icons.person_outline, Icons.person, 'Profile'),
  ];

  late final StaffOrdersController _orders;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _orders = StaffOrdersController(repository: widget.repository, cafeId: widget.session.cafeId)..start();
  }

  @override
  void dispose() {
    _orders.dispose();
    super.dispose();
  }

  void _openOrder(StaffOrder order) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => StaffOrderDetailsScreen(repository: widget.repository, orderId: order.id),
    ));
  }

  void _openAmendments() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => OrderAmendmentsScreen(
        repository: widget.repository,
        cafeId: widget.session.cafeId,
        staffName: widget.session.displayName,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      StaffDashboard(
        controller: _orders,
        session: widget.session,
        onOpenOrder: _openOrder,
        onViewAllOrders: () => setState(() => _index = 1),
        onOpenAmendments: _openAmendments,
      ),
      StaffOrdersScreen(controller: _orders, onOpenOrder: _openOrder),
      PendingTasksScreen(repository: widget.repository, session: widget.session),
      ItemAvailabilityScreen(repository: widget.repository, cafeId: widget.session.cafeId),
      StaffProfileScreen(
        session: widget.session,
        onExit: () => Navigator.of(context).maybePop(),
        onSignOut: widget.onSignOut,
      ),
    ];
    final body = Column(children: [
      if (widget.repository.isDemo) const DemoBanner(),
      Expanded(child: IndexedStack(index: _index, children: pages)),
    ]);

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 840;
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Exit staff module',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(_titles[_index]),
        ),
        body: wide
            ? Row(children: [
                NavigationRail(
                  selectedIndex: _index,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  destinations: [
                    for (final d in _destinations)
                      NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ])
            : body,
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: [
                  for (final d in _destinations) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
                ],
              ),
      );
    });
  }
}
