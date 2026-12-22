import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/utils/dates.dart';

enum EventRepeat {
  none('Jamais'),
  daily('Chaque jour'),
  weekly('Chaque semaine'),
  biweekly('Toutes les 2 semaines'),
  monthly('Chaque mois'),
  yearly('Chaque année');

  final String label;
  const EventRepeat(this.label);

  static EventRepeat fromName(String? name) => EventRepeat.values
      .firstWhere((r) => r.name == name, orElse: () => EventRepeat.none);
}

/// Evenement de l'agenda partage. Sans heure, il dure des jours entiers.
class FamilyEvent {
  final String id;
  final String title;
  final DateTime start;

  /// Fin incluse : heure de fin, ou dernier jour si [allDay]
  final DateTime end;
  final bool allDay;

  /// Membres concernes ; vide = toute la famille
  final List<String> memberIds;
  final String? place;
  final String? note;
  final EventRepeat repeat;
  final DateTime? repeatUntil;

  /// Jours retires d'une serie
  final List<DateTime> skipped;

  /// Rappel en minutes avant le debut (jour entier : avant 8 h) ; null = aucun
  final int? reminderMinutes;
  final DateTime createdAt;

  const FamilyEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    this.allDay = false,
    this.memberIds = const [],
    this.place,
    this.note,
    this.repeat = EventRepeat.none,
    this.repeatUntil,
    this.skipped = const [],
    this.reminderMinutes,
    required this.createdAt,
  });

  /// Debuts des occurrences qui touchent la periode [from, to] (jours inclus)
  List<DateTime> occurrences(DateTime from, DateTime to) {
    final first = dayOf(from), last = dayOf(to);
    final span = daysBetween(start, end);
    final result = <DateTime>[];

    // Demarre pres de la periode plutot qu'au debut d'une longue serie
    var n = 0;
    final gap = daysBetween(start, first) - span;
    if (gap > 0) {
      n = switch (repeat) {
        EventRepeat.none => 0,
        EventRepeat.daily => gap,
        EventRepeat.weekly => gap ~/ 7,
        EventRepeat.biweekly => gap ~/ 14,
        EventRepeat.monthly => gap ~/ 31,
        EventRepeat.yearly => gap ~/ 366,
      };
    }
    for (;; n++) {
      final day = switch (repeat) {
        EventRepeat.none => dayOf(start),
        EventRepeat.daily => addDays(start, n),
        EventRepeat.weekly => addDays(start, 7 * n),
        EventRepeat.biweekly => addDays(start, 14 * n),
        EventRepeat.monthly => addMonths(start, n),
        EventRepeat.yearly => addMonths(start, 12 * n),
      };
      if (day.isAfter(last)) break;
      if (repeatUntil != null && day.isAfter(dayOf(repeatUntil!))) break;
      final touches = !addDays(day, span).isBefore(first);
      if (touches && !skipped.any((s) => isSameDay(s, day))) {
        result.add(DateTime(day.year, day.month, day.day, start.hour, start.minute));
      }
      if (repeat == EventRepeat.none) break;
    }
    return result;
  }

  /// Fin de l'occurrence qui commence a [occurrence]
  DateTime endOf(DateTime occurrence) {
    final day = addDays(occurrence, daysBetween(start, end));
    return DateTime(day.year, day.month, day.day, end.hour, end.minute);
  }

  DateTime? reminderFor(DateTime occurrence) {
    final minutes = reminderMinutes;
    if (minutes == null) return null;
    return DateTime(occurrence.year, occurrence.month, occurrence.day,
        allDay ? 8 : occurrence.hour, (allDay ? 0 : occurrence.minute) - minutes);
  }

  FamilyEvent skip(DateTime day) => FamilyEvent(
        id: id,
        title: title,
        start: start,
        end: end,
        allDay: allDay,
        memberIds: memberIds,
        place: place,
        note: note,
        repeat: repeat,
        repeatUntil: repeatUntil,
        skipped: [...skipped, dayOf(day)],
        reminderMinutes: reminderMinutes,
        createdAt: createdAt,
      );

  factory FamilyEvent.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    DateTime? date(String key) => (data[key] as Timestamp?)?.toDate();
    final start = date('start') ?? DateTime.now();
    return FamilyEvent(
      id: doc.id,
      title: data['title'] ?? '',
      start: start,
      end: date('end') ?? start,
      allDay: data['allDay'] ?? false,
      memberIds: List<String>.from(data['memberIds'] ?? []),
      place: data['place'] as String?,
      note: data['note'] as String?,
      repeat: EventRepeat.fromName(data['repeat'] as String?),
      repeatUntil: date('repeatUntil'),
      skipped: [
        for (final t in (data['skipped'] as List? ?? [])) (t as Timestamp).toDate(),
      ],
      reminderMinutes: data['reminderMinutes'] as int?,
      createdAt: date('createdAt') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'title': title,
        'start': Timestamp.fromDate(start),
        'end': Timestamp.fromDate(end),
        'allDay': allDay,
        'memberIds': memberIds,
        'place': place,
        'note': note,
        'repeat': repeat.name,
        'repeatUntil':
            repeatUntil == null ? null : Timestamp.fromDate(repeatUntil!),
        'skipped': skipped.map(Timestamp.fromDate).toList(),
        'reminderMinutes': reminderMinutes,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}
