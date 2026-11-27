// Shared Staff Module widgets: status badge, summary card, order card,
// empty / error states, demo banner, note dialog.
import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/presentation/utils/staff_format.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';

/// Existing CaféFlow brand colour (same seed as main.dart).
const Color kBrandColor = Color(0xffe9704a);
const Color kBrandTint = Color(0xfffff1ea);

String describeError(Object? error) =>
    error is StaffException ? error.message : 'Something went wrong. Please try again.';

void showStaffMessage(BuildContext context, String message, {bool isError = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(isError ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white),
        const SizedBox(width: 12),
        Expanded(child: Text(message)),
      ]),
      backgroundColor: isError ? const Color(0xffb3261e) : const Color(0xff2e5d3a),
      behavior: SnackBarBehavior.floating,
    ));
}

class _StatusStyle {
  const _StatusStyle(this.background, this.foreground, this.icon);
  final Color background, foreground;
  final IconData icon;
}

_StatusStyle _styleFor(DisplayStatus status) {
  switch (status) {
    case DisplayStatus.placed:
      return const _StatusStyle(Color(0xffeceff1), Color(0xff455a64), Icons.fiber_new);
    case DisplayStatus.received:
      return const _StatusStyle(Color(0xffe3f2fd), Color(0xff0d47a1), Icons.move_to_inbox);
    case DisplayStatus.inProgress:
      return const _StatusStyle(Color(0xffffe9dd), Color(0xff9c3a14), Icons.local_cafe);
    case DisplayStatus.partlyReady:
      return const _StatusStyle(Color(0xfffff3cd), Color(0xff6b4e00), Icons.timelapse);
    case DisplayStatus.ready:
      return const _StatusStyle(Color(0xffe0f5e6), Color(0xff14532d), Icons.check_circle);
    case DisplayStatus.collected:
      return const _StatusStyle(Color(0xffeeeeee), Color(0xff424242), Icons.done_all);
  }
}

/// Colour + icon + text label, so status never relies on colour alone.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final DisplayStatus status;

  @override
  Widget build(BuildContext context) {
    final style = _styleFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: style.background, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(style.icon, size: 16, color: style.foreground),
        const SizedBox(width: 6),
        Text(status.label, style: TextStyle(color: style.foreground, fontWeight: FontWeight.w600, fontSize: 13)),
      ]),
    );
  }
}

class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.label, required this.value, required this.icon, required this.color});
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color),
          const SizedBox(height: 8),
          Text('$value', key: ValueKey('summary-value-$label'), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ]),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: Colors.black54),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ]);
}

class _Pill extends StatelessWidget {
  const _Pill(this.icon, this.text, this.background, this.foreground);
  final IconData icon;
  final String text;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: foreground)),
        ]),
      );
}

/// Order summary card used by the Dashboard (compact) and Orders list (detailed).
class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.onTap, this.detailed = false});
  final StaffOrder order;
  final VoidCallback onTap;
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isNew = order.status == StaffOrderStatus.placed;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(order.orderNumber, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
              const SizedBox(width: 8),
              StatusBadge(order.displayStatus),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 16, runSpacing: 4, children: [
              _Meta(Icons.table_restaurant, order.locationLabel),
              _Meta(Icons.schedule, formatTime(order.createdAt)),
              _Meta(Icons.shopping_bag_outlined, '${order.itemCount} item${order.itemCount == 1 ? '' : 's'}'),
            ]),
            if (detailed) ...[
              const SizedBox(height: 8),
              Text('Order ID: ${order.id}', style: textTheme.bodySmall),
              if (order.customerId != null) Text('Customer: ${order.customerId}', style: textTheme.bodySmall),
              const SizedBox(height: 6),
              for (final item in order.items)
                Text('${item.quantity} × ${item.name}${item.hasSpecialRequest ? '  (${item.specialRequest})' : ''}', style: textTheme.bodyMedium),
              const SizedBox(height: 6),
              Text('Total: ${formatMoney(order.total)}', style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
            ],
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  if (isNew) const _Pill(Icons.notifications_active, 'NEW', Color(0xffe9704a), Colors.white),
                  if (order.hasSpecialRequests) const _Pill(Icons.edit_note, 'Special request', Color(0xfffff3cd), Color(0xff6b4e00)),
                ]),
              ),
              TextButton(onPressed: onTap, child: const Text('View Details')),
            ]),
          ]),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 56, color: Colors.black38),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ]),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off, size: 56, color: Colors.black38),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
          ],
        ]),
      );
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(48),
        child: Center(child: CircularProgressIndicator()),
      );
}

/// Shown whenever the module runs on in-memory data instead of Firebase.
class DemoBanner extends StatelessWidget {
  const DemoBanner({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: const Color(0xfffff3cd),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: const Row(children: [
          Icon(Icons.science_outlined, size: 18, color: Color(0xff6b4e00)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'DEMO MODE – sample data in memory only. Nothing is saved to Firebase.',
              style: TextStyle(color: Color(0xff6b4e00), fontWeight: FontWeight.w600, fontSize: 12),
            ),
          ),
        ]),
      );
}

/// Text-entry dialog (response notes, handover notes, new task description).
/// Returns the trimmed text, or null if cancelled.
class NoteDialog extends StatefulWidget {
  const NoteDialog({
    super.key,
    required this.title,
    required this.label,
    required this.confirmLabel,
    this.initialText = '',
    this.required = false,
  });

  final String title, label, confirmLabel, initialText;
  final bool required;

  @override
  State<NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<NoteDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialText);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (widget.required && text.isEmpty) {
      setState(() => _error = 'This field is required.');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: widget.label, errorText: _error, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: _submit, child: Text(widget.confirmLabel)),
        ],
      );
}
