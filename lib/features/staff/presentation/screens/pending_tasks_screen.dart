import 'package:flutter/material.dart';

import 'package:cafe_ordering_app/features/staff/domain/staff_extra_models.dart';
import 'package:cafe_ordering_app/features/staff/presentation/utils/staff_format.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_models.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_repository.dart';
import 'package:cafe_ordering_app/features/staff/domain/staff_session.dart';
import 'package:cafe_ordering_app/features/staff/presentation/widgets/staff_widgets.dart';

/// Screen 6 – Pending tasks and handover notes.
class PendingTasksScreen extends StatefulWidget {
  const PendingTasksScreen({super.key, required this.repository, required this.session});

  final StaffRepository repository;
  final StaffSession session;

  @override
  State<PendingTasksScreen> createState() => _PendingTasksScreenState();
}

class _PendingTasksScreenState extends State<PendingTasksScreen> {
  late final Stream<List<StaffTask>> _stream = widget.repository.watchTasks(widget.session.cafeId);
  final Set<String> _busyIds = {};

  Future<void> _guarded(String busyId, Future<void> Function() action, String success) async {
    if (_busyIds.contains(busyId)) return;
    setState(() => _busyIds.add(busyId));
    try {
      await action();
      if (mounted) showStaffMessage(context, success);
    } on StaffException catch (error) {
      if (mounted) showStaffMessage(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showStaffMessage(context, 'Update failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _busyIds.remove(busyId));
    }
  }

  Future<void> _createTask() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const NoteDialog(
        title: 'New task',
        label: 'Task description',
        confirmLabel: 'Create',
        required: true,
      ),
    );
    if (text == null || !mounted) return;
    await _guarded(
      'new',
      () => widget.repository.createTask(cafeId: widget.session.cafeId, description: text, createdBy: widget.session.displayName),
      'Task created.',
    );
  }

  Future<void> _editNote(StaffTask task) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => NoteDialog(
        title: 'Handover note',
        label: 'Note for the next shift',
        confirmLabel: 'Save',
        initialText: task.handoverNote,
      ),
    );
    if (note == null || !mounted) return;
    await _guarded(task.id, () => widget.repository.setHandoverNote(task.id, note), 'Handover note saved.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTask,
        icon: const Icon(Icons.add_task),
        label: const Text('New task'),
      ),
      body: StreamBuilder<List<StaffTask>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: ErrorState(message: describeError(snapshot.error)));
          if (!snapshot.hasData) return const LoadingState();
          final tasks = snapshot.data!;
          final pending = tasks.where((t) => t.status == TaskStatus.pending).toList();
          final done = tasks.where((t) => t.status == TaskStatus.completed).toList();
          if (tasks.isEmpty) return const Center(child: EmptyState(message: 'No tasks yet. Tap "New task" to add one.', icon: Icons.checklist));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
            Text('Pending (${pending.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            if (pending.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nothing pending.')),
            for (final t in pending) _taskCard(t),
            const SizedBox(height: 16),
            Text('Completed (${done.length})', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            for (final t in done) _taskCard(t),
          ]);
        },
      ),
    );
  }

  Widget _taskCard(StaffTask task) {
    final isDone = task.status == TaskStatus.completed;
    final busy = _busyIds.contains(task.id);
    return Card(
      child: ListTile(
        leading: isDone
            ? const Icon(Icons.check_circle, color: Color(0xff14532d))
            : IconButton(
                tooltip: 'Mark complete',
                icon: const Icon(Icons.radio_button_unchecked),
                onPressed: busy ? null : () => _guarded(task.id, () => widget.repository.completeTask(task.id), 'Task completed.'),
              ),
        title: Text(task.description, style: isDone ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${task.status.label} · ${isDone ? 'done ${formatTime(task.completedAt)}' : 'created ${formatTime(task.createdAt)}'}'),
          if (task.handoverNote.isNotEmpty) Text('Handover: ${task.handoverNote}', style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
        trailing: IconButton(tooltip: 'Handover note', icon: const Icon(Icons.edit_note), onPressed: busy ? null : () => _editNote(task)),
        isThreeLine: task.handoverNote.isNotEmpty,
      ),
    );
  }
}
