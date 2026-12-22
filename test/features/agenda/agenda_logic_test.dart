import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/utils/dates.dart';
import 'package:popote/features/agenda/data/agenda_reminder_service.dart';
import 'package:popote/features/agenda/data/phone_calendar.dart';
import 'package:popote/features/agenda/domain/agenda_entry.dart';
import 'package:popote/features/agenda/domain/family_event.dart';
import 'package:popote/features/agenda/domain/swiss_calendar.dart';
import 'package:popote/features/agenda/domain/waste_calendar.dart';
import 'package:popote/features/family/domain/family_member.dart';
import 'package:popote/features/tasks/domain/household_task.dart';

FamilyEvent _event(DateTime start,
        {DateTime? end, EventRepeat repeat = EventRepeat.none, DateTime? until,
        bool allDay = false, int? reminder, List<DateTime> skipped = const []}) =>
    FamilyEvent(
        id: 'e', title: 'Piscine', start: start, end: end ?? start, allDay: allDay,
        repeat: repeat, repeatUntil: until, reminderMinutes: reminder, skipped: skipped,
        createdAt: start);

HouseholdTask _task(String title, {DateTime? due, int? every, TaskUnit unit = TaskUnit.weeks, DateTime? done}) =>
    HouseholdTask(id: title, title: title, dueDate: due, repeatEvery: every, repeatUnit: unit,
        doneAt: done, createdAt: DateTime(2026));

void main() {
  group('dechets de Gland', () {
    final official = jsonDecode(File('test/fixtures/gland2026.json').readAsStringSync()) as Map;
    const keys = {WasteKind.household: 'om', WasteKind.organic: 'org', WasteKind.paper: 'pap'};

    for (final sector in WasteSector.values) {
      test('le calcul redonne tout le calendrier officiel 2026, secteur ${sector.label}', () {
        keys.forEach((kind, key) {
          final expected = (official[sector.name][key] as String).split(' ').map(DateTime.parse).toList();
          final computed = <DateTime>[];
          for (var d = DateTime(2026, 1, 1); !d.isAfter(DateTime(2027, 1, 7)); d = addDays(d, 1)) {
            if (wasteOn(d, sector).contains(kind)) computed.add(d);
          }
          expect(computed, expected, reason: kind.label);
        });
      });
    }

    test('2027 : reports de feries', () {
      // Lundi de Paques 29.3.2027 -> mardi ; Ascension jeudi 6.5 -> vendredi
      expect(wasteOn(DateTime(2027, 3, 29), WasteSector.north), isEmpty);
      expect(wasteOn(DateTime(2027, 3, 30), WasteSector.north), [WasteKind.household]);
      expect(wasteOn(DateTime(2027, 5, 7), WasteSector.north), [WasteKind.paper]);
    });
  });

  test('feries vaudois', () {
    expect(easter(2027), DateTime(2027, 3, 28));
    expect(easter(2030), DateTime(2030, 4, 21));
    expect(holidayName(DateTime(2026, 9, 21)), 'Lundi du Jeûne fédéral');
    expect(holidayName(DateTime(2027, 9, 20)), 'Lundi du Jeûne fédéral');
    expect(holidayName(DateTime(2028, 9, 18)), 'Lundi du Jeûne fédéral');
    expect(holidayName(DateTime(2027, 5, 17)), 'Lundi de Pentecôte');
  });

  test('vacances scolaires coherentes : ordre, Paques et Ascension', () {
    for (var i = 1; i < schoolHolidays.length; i++) {
      expect(schoolHolidays[i].first.isAfter(schoolHolidays[i - 1].last), isTrue);
    }
    for (var year = 2027; year <= 2031; year++) {
      expect(schoolHolidayOn(easter(year))?.name, 'Vacances de Pâques');
      expect(schoolHolidayOn(addDays(easter(year), 39))?.name, "Pont de l'Ascension");
    }
  });

  group('repetitions', () {
    test('chaque semaine, a la meme heure apres le changement d heure', () {
      final e = _event(DateTime(2026, 10, 21, 16, 30), repeat: EventRepeat.weekly);
      expect(e.occurrences(DateTime(2026, 10, 26), DateTime(2026, 11, 8)),
          [DateTime(2026, 10, 28, 16, 30), DateTime(2026, 11, 4, 16, 30)]);
    });
    test('chaque mois le 31 : dernier jour des mois courts', () {
      final e = _event(DateTime(2027, 1, 31), repeat: EventRepeat.monthly);
      expect(e.occurrences(DateTime(2027, 2, 1), DateTime(2027, 4, 30)),
          [DateTime(2027, 2, 28), DateTime(2027, 3, 31), DateTime(2027, 4, 30)]);
    });
    test('longue serie : aucun oubli loin du debut', () {
      for (final repeat in EventRepeat.values.skip(1)) {
        final e = _event(DateTime(2020, 2, 29, 8), repeat: repeat);
        final all = e.occurrences(DateTime(2020), DateTime(2027, 12, 31));
        final late = e.occurrences(DateTime(2027), DateTime(2027, 12, 31));
        expect(late, all.where((d) => d.year == 2027), reason: repeat.label);
        expect(late, isNotEmpty);
      }
    });
    test('fin de serie, jour retire, evenement sur plusieurs jours', () {
      final e = _event(DateTime(2027, 1, 4), repeat: EventRepeat.weekly,
          until: DateTime(2027, 1, 18), skipped: [DateTime(2027, 1, 11)]);
      expect(e.occurrences(DateTime(2027), DateTime(2027, 3)), [DateTime(2027, 1, 4), DateTime(2027, 1, 18)]);
      final trip = _event(DateTime(2027, 2, 6), end: DateTime(2027, 2, 13), allDay: true);
      expect(trip.occurrences(DateTime(2027, 2, 13), DateTime(2027, 2, 13)), hasLength(1));
      expect(trip.occurrences(DateTime(2027, 2, 14), DateTime(2027, 2, 14)), isEmpty);
    });
  });

  test('un jour de l agenda : ordre et contenu', () {
    final now = DateTime(2026, 12, 23, 10); // mercredi
    final sources = AgendaSources(
      wasteSector: WasteSector.south,
      events: [_event(DateTime(2026, 12, 23, 16), end: DateTime(2026, 12, 23, 17))],
      phoneEvents: [
        PhoneEvent(id: 'p', title: 'Dentiste', start: DateTime(2026, 12, 23, 8, 15), end: DateTime(2026, 12, 23, 9), allDay: false),
      ],
      tasks: [_task('Hotte', due: DateTime(2026, 12, 20)), _task('Fini', due: now, done: now)],
      members: [
        FamilyMember(id: 'k', odauyX6H2Z: '', name: 'Zoé', role: FamilyRole.child, joinedAt: now, birthDate: DateTime(2024, 12, 23)),
      ],
    );
    final entries = sources.on(now, now: now);
    expect(entries.map((e) => e.title),
        ['Anniversaire de Zoé', 'Déchets organiques', 'Hotte', 'Dentiste', 'Piscine']);
    expect(entries.first.detail, '2 ans');
    expect(entries.last.timeText, '16:00 – 17:00');
    expect(sources.on(DateTime(2026, 12, 20), now: now).map((e) => e.title), ['Hotte']);
  });

  test('agenda du telephone : une fin a minuit appartient a la veille', () {
    expect(dayOf(PhoneCalendar.lastMoment(DateTime(2027, 1, 15), DateTime(2027, 1, 16))), DateTime(2027, 1, 15));
    final point = DateTime(2027, 1, 15);
    expect(PhoneCalendar.lastMoment(point, point), point);
  });

  group('taches', () {
    test('une tache qui revient repart du jour ou elle est faite', () {
      final done = _task('Hotte', due: DateTime(2026, 11, 1), every: 3, unit: TaskUnit.months)
          .complete(DateTime(2026, 12, 22), by: 'u');
      expect(done.dueDate, DateTime(2027, 3, 22));
      expect(done.isDone, isFalse);
      expect(_task('Impôts', due: DateTime(2027, 3, 15)).complete(DateTime(2027, 3, 1)).isDone, isTrue);
    });
    test('groupes', () {
      final now = DateTime(2026, 12, 22, 23);
      final groups = groupTasks([
        _task('a', due: DateTime(2026, 12, 21)), _task('b', due: DateTime(2026, 12, 22)),
        _task('c', due: DateTime(2026, 12, 29)), _task('d', due: DateTime(2026, 12, 30)), _task('e'),
      ], now);
      expect(groups.map((k, v) => MapEntry(k, v.single.title)), {
        TaskGroup.late: 'a', TaskGroup.today: 'b', TaskGroup.week: 'c', TaskGroup.later: 'd', TaskGroup.undated: 'e',
      });
    });
  });

  test('rappels : veille des poubelles a 19 h, evenement, tache', () {
    final now = DateTime(2026, 12, 21, 12); // lundi
    final list = planAgendaReminders(
      now: now,
      events: [_event(DateTime(2026, 12, 24, 15), reminder: 60), _event(DateTime(2026, 12, 21, 12, 30), reminder: 60)],
      tasks: [_task('Hotte', due: DateTime(2026, 12, 23)), _task('Vieux', due: DateTime(2026, 12, 1))],
      wasteSector: WasteSector.south,
    );
    expect(list.first.when, DateTime(2026, 12, 21, 19));
    expect(list.first.title, 'Demain matin : ordures ménagères');
    expect(list.where((r) => r.title == 'Piscine').single.when, DateTime(2026, 12, 24, 14));
    expect(list.where((r) => r.title == 'Piscine').single.body, "Aujourd'hui à 15:00");
    expect(list.where((r) => r.title.startsWith('À faire')).single.when, DateTime(2026, 12, 23, 9));
  });
}
