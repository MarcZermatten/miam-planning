/// Outils de dates du calendrier. Ajouter des Duration de 24 h derape aux
/// changements d'heure : on passe toujours par le numero du jour.

const monthNames = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre',
];

const weekdayNames = [
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
];

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

/// Ajoute des mois sans deborder : le 31 janvier + 1 mois donne fin fevrier
DateTime addMonths(DateTime d, int months) {
  final last = DateTime(d.year, d.month + months + 1, 0).day;
  return DateTime(d.year, d.month + months, d.day > last ? last : d.day);
}

int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "mardi 22 décembre"
String longDay(DateTime d) =>
    '${weekdayNames[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]}';

/// "Aujourd'hui", "Demain", sinon "Mardi 22 décembre"
String relativeDay(DateTime d, DateTime now) {
  final days = daysBetween(now, d);
  if (days == 0) return "Aujourd'hui";
  if (days == 1) return 'Demain';
  if (days == -1) return 'Hier';
  final text = longDay(d);
  return text[0].toUpperCase() + text.substring(1);
}

/// "8:05"
String hourText(DateTime d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
