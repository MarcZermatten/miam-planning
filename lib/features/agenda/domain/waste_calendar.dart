import '../../../core/utils/dates.dart';
import 'swiss_calendar.dart';

/// Ramassage des dechets porte-a-porte de la Ville de Gland.
///
/// Calcule d'apres le rythme du calendrier communal 2026 (ordures le lundi au
/// Nord et le mardi au Sud, organiques le mercredi, papier-carton un jeudi sur
/// deux) ; un ramassage qui tombe un jour ferie passe au
/// prochain jour ouvrable de la semaine. Un test
/// verifie que le calcul redonne le calendrier officiel 2026 complet.
enum WasteSector {
  north('Nord'),
  south('Sud');

  final String label;
  const WasteSector(this.label);

  static WasteSector? fromName(String? name) =>
      WasteSector.values.where((s) => s.name == name).firstOrNull;
}

enum WasteKind {
  household('Ordures ménagères', 'sac taxé'),
  organic('Déchets organiques', 'conteneur brun'),
  paper('Papier et carton', 'conteneur gris');

  final String label;
  final String container;
  const WasteKind(this.label, this.container);
}

/// Dernier jour couvert par le calendrier officiel publie. Au-dela, les dates
/// sont une projection, a signaler comme telle.
final wasteOfficialUntil = DateTime(2027, 1, 7);

/// Un jeudi de ramassage du papier, pour caler l'alternance
final _paperAnchor = {
  WasteSector.south: DateTime(2026, 1, 8),
  WasteSector.north: DateTime(2026, 1, 15),
};

/// Passages ajoutes par la commune hors du rythme habituel
final _extraPaper = {
  WasteSector.south: [DateTime(2026, 12, 31)],
};

/// Ramassages du jour pour un secteur
List<WasteKind> wasteOn(DateTime day, WasteSector sector) {
  final date = dayOf(day);
  // Pas de rattrapage le week-end : le papier du jeudi 1er janvier 2026 a
  // ete supprime, pas reporte au samedi 3
  if (date.weekday > DateTime.friday || holidayName(date) != null) {
    return const [];
  }

  // Le jour lui-meme, plus ceux reportes par les feries qui le precedent
  final result = <WasteKind>{...(_regular(date, sector))};
  var previous = addDays(date, -1);
  while (holidayName(previous) != null) {
    result.addAll(_regular(previous, sector));
    previous = addDays(previous, -1);
  }
  if (_extraPaper[sector]?.any((d) => isSameDay(d, date)) ?? false) {
    result.add(WasteKind.paper);
  }
  return result.toList()..sort((a, b) => a.index.compareTo(b.index));
}

List<WasteKind> _regular(DateTime day, WasteSector sector) {
  final householdDay =
      sector == WasteSector.north ? DateTime.monday : DateTime.tuesday;
  return [
    if (day.weekday == householdDay) WasteKind.household,
    if (day.weekday == DateTime.wednesday) WasteKind.organic,
    if (day.weekday == DateTime.thursday &&
        daysBetween(_paperAnchor[sector]!, day) % 14 == 0)
      WasteKind.paper,
  ];
}
