import 'dart:convert';
import '../../core/constants/app_constants.dart';
import '../../core/utils/dates.dart';
import '../../core/utils/quantity_utils.dart';
import '../agenda/domain/agenda_entry.dart';
import '../agenda/domain/swiss_calendar.dart';
import '../meal_plan/domain/meal_plan.dart';
import '../shopping/domain/shopping_item.dart';

/// Textes des widgets de l'ecran d'accueil Android.

/// Huit jours prepares d'avance, par date : le widget change de jour tout
/// seul, meme sans ouvrir l'application.
String todayWidgetJson({
  required AgendaSources sources,
  required List<MealPlan> plans,
  required DateTime now,
}) {
  String linesFor(DateTime day) => [
        if (holidayName(day) case final name?) name,
        for (final e in sources.on(day, now: now)) _entryLine(e),
        ..._mealLines(day, plans),
      ].join('\n');

  return jsonEncode({
    for (var i = 0; i < 8; i++)
      _dateKey(addDays(now, i)): {
        'title': _capitalized(longDay(addDays(now, i))),
        'today': linesFor(addDays(now, i)),
        'tomorrow': linesFor(addDays(now, i + 1)),
      },
  });
}

String _capitalized(String s) => s[0].toUpperCase() + s.substring(1);

String _dateKey(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

String _entryLine(AgendaEntry e) => switch (e.kind) {
      AgendaKind.waste => '${e.title} (avant 7 h)',
      AgendaKind.task => 'À faire : ${e.title}',
      _ => e.start == null ? e.title : '${hourText(e.start!)}  ${e.title}',
    };

Iterable<String> _mealLines(DateTime day, List<MealPlan> plans) sync* {
  final weekStart = MealPlan.getWeekStart(day);
  for (final plan in plans) {
    if (!isSameDay(plan.weekStart, weekStart)) continue;
    final meals = plan.getMealsForDate(day);
    for (final type in AppConstants.primaryMealTypes) {
      final meal = meals.getMeal(type);
      if (meal == null || meal.isEmpty) continue;
      yield '${AppConstants.mealLabels[type]} : '
          '${meal.dishes.map((d) => d.dishName).join(', ')}';
    }
  }
}

/// Articles restants, dans l'ordre des rayons
({String title, String items}) shoppingWidgetText(List<ShoppingItem> items) {
  final pending = items.where((i) => !i.isChecked).toList()
    ..sort((a, b) {
      final byAisle = a.category.sortOrder.compareTo(b.category.sortOrder);
      return byAisle != 0 ? byAisle : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return (
    title: pending.isEmpty ? 'Courses' : 'Courses (${pending.length})',
    items: pending.isEmpty
        ? 'Rien à acheter'
        : pending
            .map((i) => i.quantity == null
                ? i.name
                : '${i.name}, ${QuantityUtils.formatQuantity(i.quantity, i.unit)}')
            .join('\n'),
  );
}
