import '../../../core/utils/dates.dart';
import '../../family/domain/family_member.dart';
import '../../tasks/domain/household_task.dart';
import '../../wallet/domain/health_entry.dart';
import '../../wallet/domain/household_document.dart';
import 'family_event.dart';
import 'waste_calendar.dart';

enum AgendaKind { birthday, waste, event, phone, deadline, health, task }

/// Rendez-vous lu dans un agenda du telephone (Google, Outlook...)
class PhoneEvent {
  final String id;
  final String title;
  final DateTime start;

  /// Fin incluse (dernier jour si [allDay])
  final DateTime end;
  final bool allDay;
  final String? place;
  final int? colorValue;

  const PhoneEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.allDay,
    this.place,
    this.colorValue,
  });
}

/// Une ligne de l'agenda pour un jour donne
class AgendaEntry {
  final AgendaKind kind;
  final String title;

  /// Heure de debut, null pour la journee entiere
  final DateTime? start;
  final DateTime? end;
  final String? detail;
  final List<String> memberIds;
  final int? colorValue;
  final FamilyEvent? event;
  final DateTime? occurrence;
  final HouseholdTask? task;

  const AgendaEntry({
    required this.kind,
    required this.title,
    this.start,
    this.end,
    this.detail,
    this.memberIds = const [],
    this.colorValue,
    this.event,
    this.occurrence,
    this.task,
  });

  String? get timeText {
    if (start == null) return null;
    if (end == null || end == start || !isSameDay(start!, end!)) {
      return hourText(start!);
    }
    return '${hourText(start!)} – ${hourText(end!)}';
  }
}

/// Tout ce qui alimente l'agenda, reuni pour repondre jour par jour
class AgendaSources {
  final List<FamilyEvent> events;
  final List<PhoneEvent> phoneEvents;
  final List<HouseholdTask> tasks;
  final List<HouseholdDocument> documents;
  final List<HealthEntry> healthEntries;
  final List<FamilyMember> members;
  final WasteSector? wasteSector;

  const AgendaSources({
    this.events = const [],
    this.phoneEvents = const [],
    this.tasks = const [],
    this.documents = const [],
    this.healthEntries = const [],
    this.members = const [],
    this.wasteSector,
  });

  List<AgendaEntry> on(DateTime day, {required DateTime now}) {
    final date = dayOf(day);
    final entries = <AgendaEntry>[];

    for (final m in members) {
      final birth = m.birthDate;
      if (birth == null || date.year < birth.year) continue;
      final age = date.year - birth.year;
      if (!isSameDay(addMonths(birth, 12 * age), date)) continue;
      entries.add(AgendaEntry(
        kind: AgendaKind.birthday,
        title: age == 0 ? 'Naissance de ${m.name}' : 'Anniversaire de ${m.name}',
        detail: age == 0 ? null : (age == 1 ? '1 an' : '$age ans'),
        memberIds: [m.id],
      ));
    }

    if (wasteSector != null) {
      for (final kind in wasteOn(date, wasteSector!)) {
        entries.add(AgendaEntry(
          kind: AgendaKind.waste,
          title: kind.label,
          detail: 'À sortir avant 7 h (${kind.container})',
        ));
      }
    }

    for (final event in events) {
      for (final start in event.occurrences(date, date)) {
        final end = event.endOf(start);
        final startsToday = isSameDay(start, date);
        entries.add(AgendaEntry(
          kind: AgendaKind.event,
          title: event.title,
          start: event.allDay || !startsToday ? null : start,
          end: event.allDay || !startsToday ? null : end,
          detail: event.place,
          memberIds: event.memberIds,
          event: event,
          occurrence: start,
        ));
      }
    }

    for (final event in phoneEvents) {
      if (dayOf(event.start).isAfter(date) || dayOf(event.end).isBefore(date)) {
        continue;
      }
      final timed = !event.allDay && isSameDay(event.start, date);
      entries.add(AgendaEntry(
        kind: AgendaKind.phone,
        title: event.title,
        start: timed ? event.start : null,
        end: timed ? event.end : null,
        detail: event.place,
        colorValue: event.colorValue,
      ));
    }

    for (final doc in documents) {
      final expiry = doc.expiryDate;
      if (expiry == null || !isSameDay(expiry, date)) continue;
      entries.add(AgendaEntry(
        kind: AgendaKind.deadline,
        title: 'Échéance : ${doc.title}',
        memberIds: [if (doc.memberId != null) doc.memberId!],
      ));
    }

    for (final entry in healthEntries) {
      final next = entry.nextDate;
      if (next == null || !isSameDay(next, date)) continue;
      entries.add(AgendaEntry(
        kind: AgendaKind.health,
        title: entry.title,
        detail: 'Santé, à prévoir',
        memberIds: [entry.memberId],
      ));
    }

    for (final task in tasks) {
      final due = task.dueDate;
      if (due == null || task.isDone) continue;
      // Une tache en retard reste visible aujourd'hui
      final late = isSameDay(date, now) && daysBetween(due, now) > 0;
      if (!late && !isSameDay(due, date)) continue;
      entries.add(AgendaEntry(
        kind: AgendaKind.task,
        title: task.title,
        detail: late ? 'En retard' : task.repeatText,
        memberIds: [if (task.memberId != null) task.memberId!],
        task: task,
      ));
    }

    // Journee entiere d'abord, puis par heure
    final indexed = entries.indexed.toList()
      ..sort((a, b) {
        final sa = a.$2.start, sb = b.$2.start;
        if (sa == null && sb == null) return a.$1.compareTo(b.$1);
        if (sa == null) return -1;
        if (sb == null) return 1;
        final byTime = sa.compareTo(sb);
        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });
    return [for (final (_, entry) in indexed) entry];
  }
}
