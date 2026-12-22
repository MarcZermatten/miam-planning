import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/reminder_sync.dart';
import '../../../core/utils/dates.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/household_task.dart';
import '../domain/family_event.dart';
import '../domain/waste_calendar.dart';
import 'agenda_repository.dart';

/// Rappels a venir : evenements (60 jours), poubelles la veille au soir
/// (4 semaines) et taches a leur date.
List<Reminder> planAgendaReminders({
  required DateTime now,
  required List<FamilyEvent> events,
  required List<HouseholdTask> tasks,
  required WasteSector? wasteSector,
}) {
  final reminders = <Reminder>[];
  void add(DateTime when, String title, String body) {
    if (when.isAfter(now)) reminders.add((when: when, title: title, body: body));
  }

  for (final event in events) {
    if (event.reminderMinutes == null) continue;
    for (final start in event.occurrences(now, addDays(now, 60))) {
      final time = event.allDay ? '' : ' à ${hourText(start)}';
      add(
        event.reminderFor(start)!,
        event.title,
        [
          '${relativeDay(start, event.reminderFor(start)!)}$time',
          if (event.place != null) event.place!,
        ].join(' · '),
      );
    }
  }

  if (wasteSector != null) {
    for (var i = 1; i <= 28; i++) {
      final day = addDays(now, i);
      final kinds = wasteOn(day, wasteSector);
      if (kinds.isEmpty) continue;
      add(
        DateTime(day.year, day.month, day.day - 1, 19),
        'Demain matin : ${kinds.map((k) => k.label.toLowerCase()).join(' et ')}',
        'À sortir demain avant 7 h, pas ce soir '
            '(${kinds.map((k) => k.container).join(', ')}).',
      );
    }
  }

  for (final task in tasks) {
    final due = task.dueDate;
    if (due == null || task.isDone) continue;
    add(DateTime(due.year, due.month, due.day, 9), 'À faire : ${task.title}',
        task.repeatText ?? "Prévu pour aujourd'hui");
  }

  reminders.sort((a, b) => a.when.compareTo(b.when));
  return reminders;
}

/// Rappel des poubelles, au choix de chacun sur son telephone
final wasteReminderProvider = StateNotifierProvider<WasteReminder, bool>(
    (ref) => WasteReminder(ref));

class WasteReminder extends StateNotifier<bool> {
  final Ref _ref;
  static const _key = 'waste_reminder';

  WasteReminder(this._ref)
      : super(_ref.read(sharedPreferencesProvider).getBool(_key) ?? true);

  void set(bool enabled) {
    state = enabled;
    _ref.read(sharedPreferencesProvider).setBool(_key, enabled);
  }
}

/// Replanifie les rappels au demarrage et a chaque changement
final agendaReminderBootstrapProvider = Provider<void>((ref) {
  final sync = ReminderSync(
    ref.watch(notificationServiceProvider),
    firstId: NotificationIds.agendaFirst,
    lastId: NotificationIds.agendaLast,
    payload: 'agenda',
  );
  final events = ref.watch(familyEventsProvider).value;
  final tasks = ref.watch(householdTasksProvider).value;
  final sector = ref.watch(wasteSectorProvider);
  final wasteOn = ref.watch(wasteReminderProvider);
  if (events == null || tasks == null) return;
  sync.replaceAll(planAgendaReminders(
    now: DateTime.now(),
    events: events,
    tasks: tasks,
    wasteSector: wasteOn ? sector : null,
  ));
});
