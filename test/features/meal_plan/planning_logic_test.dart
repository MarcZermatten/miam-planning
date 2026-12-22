import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/services/meal_reminder_service.dart';
import 'package:popote/features/family/domain/family.dart';
import 'package:popote/features/meal_plan/domain/meal_plan.dart';

MealAssignment _meal(String name, {bool frozen = false}) => MealAssignment(
    dishes: [DishAssignment(dishId: name, dishName: name, fromFreezer: frozen)]);

MealPlan _plan(DateTime monday) => MealPlan(
    id: MealPlan.getWeekId(monday),
    weekId: MealPlan.getWeekId(monday),
    weekStart: monday,
    createdAt: monday);

void main() {
  test('changement d\'heure : la semaine suivante commence bien un lundi', () {
    for (final monday in [DateTime(2026, 10, 19), DateTime(2027, 3, 22), DateTime(2027, 10, 25)]) {
      final next = MealPlan.addDays(monday, 7);
      expect(next.weekday, DateTime.monday);
      expect(next.hour, 0);
      expect(MealPlan.getWeekId(next), isNot(MealPlan.getWeekId(monday)));
    }
  });

  test('2027-2040 : jamais deux semaines avec le meme identifiant', () {
    final ids = <String>{};
    var monday = DateTime(2027, 1, 4);
    var count = 0;
    while (monday.year <= 2040) {
      ids.add(MealPlan.getWeekId(monday));
      count++;
      monday = MealPlan.addDays(monday, 7);
    }
    expect(ids.length, count);
  });

  test('copier la semaine : garde le deja prevu, ne prend rien au congelateur', () {
    final a = DateTime(2026, 10, 19);
    final b = MealPlan.addDays(a, 7);
    final source = _plan(a)
        .setMeal(a, 'lunch', _meal('Rösti'))
        .setMeal(MealPlan.addDays(a, 6), 'dinner', _meal('Lasagnes', frozen: true));
    final merged = _plan(b).setMeal(b, 'lunch', _meal('Fondue')).mergeWeekFrom(source);
    expect(merged.getMealsForDate(b).getMeal('lunch')!.recipeTitle, 'Fondue');
    final copied = merged.getMealsForDate(MealPlan.addDays(b, 6)).getMeal('dinner')!;
    expect(copied.recipeTitle, 'Lasagnes');
    expect(copied.dishes.single.fromFreezer, isFalse);
  });

  group('rappels de repas', () {
    final now = DateTime(2026, 12, 22, 10); // mardi
    final monday = MealPlan.getWeekStart(now);
    final on = FamilySettings(notificationsEnabled: true);

    test('seulement les repas vides', () {
      final plan = _plan(monday).setMeal(now, 'lunch', _meal('Soupe'));
      final list = planMealReminders(now: now, settings: on, plans: [plan], days: 1);
      expect(list.first.when, DateTime(2026, 12, 22, 18));
      expect(list.first.title, 'Souper à planifier');
      expect(list.any((r) => r.when == DateTime(2026, 12, 22, 11)), isFalse);
    });

    test('desactive ou creneau hors semaine type : rien', () {
      expect(planMealReminders(now: now, settings: FamilySettings(), plans: []), isEmpty);
      final noTuesday = on.toggleMealSlot(2, 'dinner').toggleMealSlot(2, 'lunch');
      final list = planMealReminders(now: now, settings: noTuesday, plans: [], days: 1);
      expect(list.any((r) => r.when.day == 22), isFalse);
    });

    test('rappel deux semaines avant', () {
      final early = on.copyWith(reminderMinutesBefore: 20160);
      final list = planMealReminders(now: now, settings: early, plans: [], days: 1);
      expect(list.first.when, DateTime(2026, 12, 22, 12));
      expect(list.first.body, 'Rien de prévu pour mardi 5.1.');
    });
  });
}
