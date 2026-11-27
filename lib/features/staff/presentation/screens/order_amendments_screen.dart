import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/utils/staff_format.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Screen 5 – Order Amendments. Staff accept/reject requests and add a note.
/// The original order is never modified; history stays in `orderAmendments`.
/// NOTE: accepting records the decision only. Staff apply the change by hand
/// (automatic order editing is not implemented).
class OrderAmendmentsScreen extends StatefulWidget {
  const OrderAmendmentsScreen({super.key, required this.repository, required this.cafeId, required this.staffName});

  final StaffRepository repository;
  final String cafeId;
  final String staffName;

  @override
  State<OrderAmendmentsScreen> createState() => _OrderAmendmentsScreenState();
}

class _OrderAmendmentsScreenState extends State<OrderAmendmentsScreen> {
  late final Stream<List<StaffAmendment>> _stream = widget.repository.watchAmendments(widget.cafeId);
  final Set<String> _busyIds = {};

  Future<void> _respond(StaffAmendment amendment, bool accept) async {
    if (_busyIds.contains(amendment.id)) return;
    final note = await showDialog<String>(
      context: context,
      builder: (_) => NoteDialog(
        title: accept ? 'Accept amendment' : 'Reject amendment',
        label: 'Response note (optional)',
        confirmLabel: accept ? 'Accept' : 'Reject',
      ),
    );
    if (note == null || !mounted) return;
    setState(() => _busyIds.add(amendment.id));
    try {
      await widget.repository.respondToAmendment(
        amendmentId: amendment.id,
        accept: accept,
        staffName: widget.staffName,
        note: note,
      );
      if (mounted) showStaffMessage(context, 'Amendment ${accept ? 'accepted' : 'rejected'}.');
    } on StaffException catch (error) {
      if (mounted) showStaffMessage(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showStaffMessage(context, 'Could not save your response. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(amendment.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Order Amendments'),
          bottom: const TabBar(tabs: [Tab(text: 'Pending'), Tab(text: 'History')]),
        ),
        body: StreamBuilder<List<StaffAmendment>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: ErrorState(message: describeError(snapshot.error)));
            if (!snapshot.hasData) return const LoadingState();
            final all = snapshot.data!;
            final pending = all.where((a) => a.status == AmendmentStatus.pending).toList();
            final history = all.where((a) => a.status != AmendmentStatus.pending).toList();
            return TabBarView(children: [
              _list(pending, 'No pending amendment requests.'),
              _list(history, 'No amendment history yet.'),
            ]);
          },
        ),
      ),
    );
  }

  Widget _list(List<StaffAmendment> items, String emptyMessage) {
    if (items.isEmpty) return Center(child: EmptyState(message: emptyMessage));
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final a in items) _AmendmentCard(amendment: a, repository: widget.repository, busy: _busyIds.contains(a.id), onRespond: _respond),
    ]);
  }
}

class _AmendmentCard extends StatelessWidget {
  const _AmendmentCard({required this.amendment, required this.repository, required this.busy, required this.onRespond});

  final StaffAmendment amendment;
  final StaffRepository repository;
  final bool busy;
  final Future<void> Function(StaffAmendment amendment, bool accept) onRespond;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isPending = amendment.status == AmendmentStatus.pending;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Order ${amendment.orderNumber}', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
            Chip(label: Text(amendment.status.label)),
          ]),
          Text('Requested ${formatDateTime(amendment.createdAt)}', style: textTheme.bodySmall),
          const SizedBox(height: 12),
          Text('Requested change', style: textTheme.labelLarge),
          Text(amendment.requestedChanges.isEmpty ? '(no details provided)' : amendment.requestedChanges),
          const SizedBox(height: 12),
          Text('Original order', style: textTheme.labelLarge),
          StreamBuilder<StaffOrder?>(
            stream: repository.watchOrder(amendment.orderId),
            builder: (context, snapshot) {
              final order = snapshot.data;
              if (order == null) return const Text('Original order not available.');
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${order.locationLabel} · ${order.displayStatus.label}'),
                for (final item in order.items)
                  Text('• ${item.quantity} × ${item.name}${item.hasSpecialRequest ? ' (${item.specialRequest})' : ''}'),
              ]);
            },
          ),
          if (!isPending) ...[
            const SizedBox(height: 12),
            Text('Response by ${amendment.respondedBy ?? 'staff'} · ${formatDateTime(amendment.respondedAt)}', style: textTheme.bodySmall),
            if (amendment.responseNote.isNotEmpty) Text('Note: ${amendment.responseNote}'),
          ],
          if (isPending) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(onPressed: busy ? null : () => onRespond(amendment, false), child: const Text('Reject')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(onPressed: busy ? null : () => onRespond(amendment, true), child: const Text('Accept')),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
