import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/utils/dates.dart';

enum TaskUnit {
  days('jour', 'jours'),
  weeks('semaine', 'semaines'),
  months('mois', 'mois');

  final String singular;
  final String plural;
  const TaskUnit(this.singular, this.plural);

  static TaskUnit fromName(String? name) =>
      TaskUnit.values.firstWhere((u) => u.name == name, orElse: () => TaskUnit.weeks);
}

/// Tache du foyer, ponctuelle ou qui revient
class HouseholdTask {
  final String id;
  final String title;

  /// Qui s'en charge ; null = le premier disponible
  final String? memberId;
  final DateTime? dueDate;
  final int? repeatEvery;
  final TaskUnit repeatUnit;
  final String? note;

  /// Derniere fois faite (pour une tache ponctuelle : terminee)
  final DateTime? doneAt;
  final String? doneBy;
  final DateTime createdAt;

  const HouseholdTask({
    required this.id,
    required this.title,
    this.memberId,
    this.dueDate,
    this.repeatEvery,
    this.repeatUnit = TaskUnit.weeks,
    this.note,
    this.doneAt,
    this.doneBy,
    required this.createdAt,
  });

  bool get isRepeating => repeatEvery != null;
  bool get isDone => !isRepeating && doneAt != null;

  String? get repeatText {
    final n = repeatEvery;
    if (n == null) return null;
    if (n == 1) {
      return switch (repeatUnit) {
        TaskUnit.days => 'Chaque jour',
        TaskUnit.weeks => 'Chaque semaine',
        TaskUnit.months => 'Chaque mois',
      };
    }
    return repeatUnit == TaskUnit.weeks
        ? 'Toutes les $n semaines'
        : 'Tous les $n ${repeatUnit.plural}';
  }

  /// Faite [today] : une tache qui revient repart de ce jour-la (un detartrage
  /// en retard d'un mois n'est pas a refaire le mois suivant)
  HouseholdTask complete(DateTime today, {String? by}) => HouseholdTask(
        id: id,
        title: title,
        memberId: memberId,
        dueDate: isRepeating
            ? switch (repeatUnit) {
                TaskUnit.days => addDays(today, repeatEvery!),
                TaskUnit.weeks => addDays(today, 7 * repeatEvery!),
                TaskUnit.months => addMonths(today, repeatEvery!),
              }
            : dueDate,
        repeatEvery: repeatEvery,
        repeatUnit: repeatUnit,
        note: note,
        doneAt: today,
        doneBy: by,
        createdAt: createdAt,
      );

  factory HouseholdTask.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    DateTime? date(String key) => (data[key] as Timestamp?)?.toDate();
    return HouseholdTask(
      id: doc.id,
      title: data['title'] ?? '',
      memberId: data['memberId'] as String?,
      dueDate: date('dueDate'),
      repeatEvery: data['repeatEvery'] as int?,
      repeatUnit: TaskUnit.fromName(data['repeatUnit'] as String?),
      note: data['note'] as String?,
      doneAt: date('doneAt'),
      doneBy: data['doneBy'] as String?,
      createdAt: date('createdAt') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    Timestamp? stamp(DateTime? d) => d == null ? null : Timestamp.fromDate(d);
    return {
      'title': title,
      'memberId': memberId,
      'dueDate': stamp(dueDate),
      'repeatEvery': repeatEvery,
      'repeatUnit': repeatUnit.name,
      'note': note,
      'doneAt': stamp(doneAt),
      'doneBy': doneBy,
      'createdAt': stamp(createdAt),
    };
  }
}

enum TaskGroup {
  late('En retard'),
  today("Aujourd'hui"),
  week('Dans les 7 jours'),
  later('Plus tard'),
  undated('Sans date'),
  done('Terminées');

  final String label;
  const TaskGroup(this.label);
}

TaskGroup groupOf(HouseholdTask task, DateTime now) {
  if (task.isDone) return TaskGroup.done;
  final due = task.dueDate;
  if (due == null) return TaskGroup.undated;
  final days = daysBetween(now, due);
  if (days < 0) return TaskGroup.late;
  if (days == 0) return TaskGroup.today;
  return days <= 7 ? TaskGroup.week : TaskGroup.later;
}

/// Taches par groupe, la plus urgente d'abord ; terminees : la plus recente
Map<TaskGroup, List<HouseholdTask>> groupTasks(
    List<HouseholdTask> tasks, DateTime now) {
  final result = <TaskGroup, List<HouseholdTask>>{};
  for (final group in TaskGroup.values) {
    final list = tasks.where((t) => groupOf(t, now) == group).toList()
      ..sort((a, b) {
        if (group == TaskGroup.done) return b.doneAt!.compareTo(a.doneAt!);
        final byDate = (a.dueDate ?? a.createdAt).compareTo(b.dueDate ?? b.createdAt);
        return byDate != 0 ? byDate : a.title.compareTo(b.title);
      });
    if (list.isNotEmpty) result[group] = list;
  }
  return result;
}
