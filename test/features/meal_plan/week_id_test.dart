import 'package:flutter_test/flutter_test.dart';
import 'package:popote/features/meal_plan/domain/meal_plan.dart';

void main() {
  group('MealPlan.getWeekStart', () {
    test('retourne toujours un lundi', () {
      for (var day = 8; day <= 14; day++) {
        final start = MealPlan.getWeekStart(DateTime(2026, 6, day));
        expect(start.weekday, DateTime.monday, reason: 'pour le $day juin');
      }
    });

    test('un lundi reste lui-meme', () {
      final monday = DateTime(2026, 6, 8);
      expect(MealPlan.getWeekStart(monday), DateTime(2026, 6, 8));
    });
  });

  group('MealPlan.getWeekId', () {
    test('format YYYY-Wnn', () {
      expect(MealPlan.getWeekId(DateTime(2026, 6, 10)),
          matches(RegExp(r'^\d{4}-W\d{2}$')));
    });

    test('stable sur les 7 jours de la semaine', () {
      final monday = DateTime(2026, 6, 8);
      final weekId = MealPlan.getWeekId(monday);
      for (var offset = 1; offset < 7; offset++) {
        expect(
          MealPlan.getWeekId(monday.add(Duration(days: offset))),
          weekId,
          reason: 'jour +$offset',
        );
      }
    });

    test('semaines consecutives differentes', () {
      final week1 = MealPlan.getWeekId(DateTime(2026, 6, 8));
      final week2 = MealPlan.getWeekId(DateTime(2026, 6, 15));
      expect(week1, isNot(week2));
    });
  });
}
