import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/background_write.dart';
import '../../../core/utils/dates.dart';
import '../../auth/data/auth_repository.dart';
import '../../family/data/family_repository.dart';
import '../data/task_repository.dart';
import '../domain/household_task.dart';

/// Marque une tache comme faite, avec annulation possible
void completeTask(BuildContext context, WidgetRef ref, HouseholdTask task) {
  final familyId = ref.read(currentFamilyIdProvider);
  if (familyId == null) return;
  final repository = ref.read(taskRepositoryProvider);
  final now = DateTime.now();
  final done = task.complete(now, by: ref.read(currentUserProvider)?.uid);
  writeInBackground(context, repository.save(familyId, done));

  final next = done.dueDate;
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(SnackBar(
    content: Text(task.isRepeating && next != null
        ? '${task.title} : fait, à refaire ${longDay(next)}'
        : '${task.title} : fait'),
    action: SnackBarAction(
      label: 'Annuler',
      onPressed: () => repository.save(familyId, task),
    ),
  ));
}
