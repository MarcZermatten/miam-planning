import '../../../core/constants/app_constants.dart';
import '../../../core/utils/dates.dart';
import '../../meal_plan/domain/meal_plan.dart';

import 'family_member.dart';
import 'member_colors.dart';

/// Texte a partager avec la baby-sitter. Volontairement sans numero
/// d'assure ni groupe sanguin.
String buildSitterSheet({
  required List<FamilyMember> members,
  required String? info,
  required DayMeals? todayMeals,
  required DateTime now,
}) {
  String? filled(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
  final out = StringBuffer('Pour la baby-sitter, ${longDay(now).toLowerCase()}\n');

  if (filled(info) case final text?) out.write('\n$text\n');

  for (final kid in members.where((m) => m.isKid || m.role == FamilyRole.child)) {
    out.write('\n${kid.name.toUpperCase()}');
    if (kid.birthDate != null) out.write(', ${formatAge(kid.birthDate!, now: now)}');
    out.write('\n');
    out.writeln(kid.allergies.isEmpty
        ? 'Allergies : aucune notée'
        : 'ALLERGIES : ${kid.allergies.map((a) => a.replaceAll('_', ' ')).join(', ')}');
    if (kid.isPickyEater && kid.avoidIngredients.isNotEmpty) {
      out.writeln("N'aime pas : ${kid.avoidIngredients.join(', ')}");
    }
    if (filled(kid.sitterNote) case final note?) out.writeln(note);
    if (filled(kid.doctor) case final doctor?) out.writeln('Pédiatre : $doctor');
  }

  final meals = [
    for (final type in AppConstants.defaultMealTypes)
      if (todayMeals?.getMeal(type) case final meal? when meal.isNotEmpty)
        '${AppConstants.mealLabels[type]} : ${[
          ...meal.dishes.map((d) => d.dishName),
          if (filled(meal.accompaniment) != null) meal.accompaniment!,
        ].join(', ')}',
  ];
  if (meals.isNotEmpty) out.write('\nREPAS\n${meals.join('\n')}\n');

  out.write('\nURGENCES\n'
      'Ambulance : 144\n'
      'Intoxication : 145\n'
      'Police : 117\n'
      'Pompiers : 118\n'
      'Médecin de garde (Vaud) : 0848 133 133');
  return out.toString();
}
