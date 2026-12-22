import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../family/data/family_repository.dart';
import '../../family/domain/member_colors.dart';
import '../../wallet/presentation/widgets/wallet_widgets.dart';
import '../data/task_repository.dart';
import '../domain/household_task.dart';
import 'task_actions.dart';
import 'task_form_screen.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key});

  void _open(BuildContext context, [HouseholdTask? task]) =>
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TaskFormScreen(task: task)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(householdTasksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Tâches')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nouvelle tâche',
        onPressed: () => _open(context),
        child: const Icon(Icons.add),
      ),
      body: tasks.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (list) {
          if (list.isEmpty) {
            return WalletEmptyState(
              icon: Icons.checklist,
              title: 'Rien à faire',
              message: 'Notez ici ce qui revient et qu\'on oublie : filtre de la '
                  'hotte, détartrage, draps, pneus.',
              actionLabel: 'Ajouter une tâche',
              onAction: () => _open(context),
            );
          }
          final groups = groupTasks(list, DateTime.now());
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final MapEntry(key: group, value: items) in groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    group.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: group == TaskGroup.late
                          ? AppColors.error
                          : context.colorTextSecondary,
                    ),
                  ),
                ),
                for (final task in items.take(group == TaskGroup.done ? 10 : 999))
                  _TaskTile(task: task, onTap: () => _open(context, task)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TaskTile extends ConsumerWidget {
  final HouseholdTask task;
  final VoidCallback onTap;

  const _TaskTile({required this.task, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(familyMembersProvider).value ?? const [];
    final member = members.where((m) => m.id == task.memberId).firstOrNull;
    final due = task.dueDate;
    final details = [
      if (due != null && !task.isDone) relativeDay(due, DateTime.now()),
      if (task.repeatText != null) task.repeatText!,
      if (task.isDone) 'Fait ${longDay(task.doneAt!)}',
    ].join(' · ');

    return ListTile(
      leading: IconButton(
        icon: Icon(
          task.isDone ? Icons.check_circle : Icons.radio_button_unchecked,
          color: task.isDone ? AppColors.success : context.colorTextHint,
        ),
        tooltip: 'Marquer comme fait',
        onPressed: task.isDone ? null : () => completeTask(context, ref, task),
      ),
      title: Text(
        task.title,
        style: task.isDone
            ? TextStyle(
                color: context.colorTextHint,
                decoration: TextDecoration.lineThrough,
              )
            : null,
      ),
      subtitle: details.isEmpty ? null : Text(details),
      trailing: member == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MemberDot(color: MemberColors.of(member, members)),
                const SizedBox(width: 6),
                Text(member.name),
              ],
            ),
      onTap: onTap,
    );
  }
}
