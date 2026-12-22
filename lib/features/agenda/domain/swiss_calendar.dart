import '../../../core/utils/dates.dart';

/// Jours feries et vacances scolaires du canton de Vaud.

/// Dimanche de Paques (algorithme de Meeus)
DateTime easter(int year) {
  final a = year % 19, b = year ~/ 100, c = year % 100;
  final d = b ~/ 4, e = b % 4, f = (b + 8) ~/ 25, g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4, k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final n = h + l - 7 * m + 114;
  return DateTime(year, n ~/ 31, n % 31 + 1);
}

/// Jours feries vaudois de l'annee
Map<DateTime, String> vaudHolidays(int year) {
  final sunday = easter(year);
  final september = DateTime(year, 9, 1);
  final thirdSunday = 1 + (7 - september.weekday) + 14;
  return {
    DateTime(year, 1, 1): 'Nouvel An',
    DateTime(year, 1, 2): '2 janvier',
    addDays(sunday, -2): 'Vendredi saint',
    addDays(sunday, 1): 'Lundi de Pâques',
    addDays(sunday, 39): 'Ascension',
    addDays(sunday, 50): 'Lundi de Pentecôte',
    DateTime(year, 8, 1): 'Fête nationale',
    DateTime(year, 9, thirdSunday + 1): 'Lundi du Jeûne fédéral',
    DateTime(year, 12, 25): 'Noël',
  };
}

String? holidayName(DateTime day) => vaudHolidays(day.year)[dayOf(day)];

class SchoolHoliday {
  final String name;
  final DateTime first;
  final DateTime last;

  const SchoolHoliday(this.name, this.first, this.last);

  bool contains(DateTime day) =>
      !dayOf(day).isBefore(first) && !dayOf(day).isAfter(last);
}

/// Source : canton de Vaud, « Vacances scolaires vaudoises 2023-2031 »
/// (vd.ch/vacances)
final schoolHolidays = [
  SchoolHoliday("Vacances d'automne", DateTime(2026, 10, 10), DateTime(2026, 10, 25)),
  SchoolHoliday("Vacances d'hiver", DateTime(2026, 12, 24), DateTime(2027, 1, 10)),
  SchoolHoliday('Relâches', DateTime(2027, 2, 6), DateTime(2027, 2, 14)),
  SchoolHoliday('Vacances de Pâques', DateTime(2027, 3, 26), DateTime(2027, 4, 11)),
  SchoolHoliday("Pont de l'Ascension", DateTime(2027, 5, 6), DateTime(2027, 5, 7)),
  SchoolHoliday("Vacances d'été", DateTime(2027, 7, 3), DateTime(2027, 8, 22)),
  SchoolHoliday("Vacances d'automne", DateTime(2027, 10, 9), DateTime(2027, 10, 24)),
  SchoolHoliday("Vacances d'hiver", DateTime(2027, 12, 24), DateTime(2028, 1, 9)),
  SchoolHoliday('Relâches', DateTime(2028, 2, 12), DateTime(2028, 2, 20)),
  SchoolHoliday('Vacances de Pâques', DateTime(2028, 4, 14), DateTime(2028, 4, 30)),
  SchoolHoliday("Pont de l'Ascension", DateTime(2028, 5, 25), DateTime(2028, 5, 26)),
  SchoolHoliday("Vacances d'été", DateTime(2028, 7, 1), DateTime(2028, 8, 20)),
  SchoolHoliday("Vacances d'automne", DateTime(2028, 10, 14), DateTime(2028, 10, 29)),
  SchoolHoliday("Vacances d'hiver", DateTime(2028, 12, 23), DateTime(2029, 1, 7)),
  SchoolHoliday('Relâches', DateTime(2029, 2, 10), DateTime(2029, 2, 18)),
  SchoolHoliday('Vacances de Pâques', DateTime(2029, 3, 30), DateTime(2029, 4, 15)),
  SchoolHoliday("Pont de l'Ascension", DateTime(2029, 5, 10), DateTime(2029, 5, 11)),
  SchoolHoliday("Vacances d'été", DateTime(2029, 6, 30), DateTime(2029, 8, 19)),
  SchoolHoliday("Vacances d'automne", DateTime(2029, 10, 13), DateTime(2029, 10, 28)),
  SchoolHoliday("Vacances d'hiver", DateTime(2029, 12, 22), DateTime(2030, 1, 6)),
  SchoolHoliday('Relâches', DateTime(2030, 2, 16), DateTime(2030, 2, 24)),
  SchoolHoliday('Vacances de Pâques', DateTime(2030, 4, 19), DateTime(2030, 5, 5)),
  SchoolHoliday("Pont de l'Ascension", DateTime(2030, 5, 30), DateTime(2030, 5, 31)),
  SchoolHoliday("Vacances d'été", DateTime(2030, 7, 6), DateTime(2030, 8, 25)),
  SchoolHoliday("Vacances d'automne", DateTime(2030, 10, 12), DateTime(2030, 10, 27)),
  SchoolHoliday("Vacances d'hiver", DateTime(2030, 12, 21), DateTime(2031, 1, 5)),
  SchoolHoliday('Relâches', DateTime(2031, 2, 15), DateTime(2031, 2, 23)),
  SchoolHoliday('Vacances de Pâques', DateTime(2031, 4, 11), DateTime(2031, 4, 27)),
  SchoolHoliday("Pont de l'Ascension", DateTime(2031, 5, 22), DateTime(2031, 5, 23)),
  SchoolHoliday("Vacances d'été", DateTime(2031, 7, 5), DateTime(2031, 8, 24)),
];

SchoolHoliday? schoolHolidayOn(DateTime day) {
  for (final holiday in schoolHolidays) {
    if (holiday.contains(day)) return holiday;
  }
  return null;
}
