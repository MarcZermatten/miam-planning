import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/services/notification_service.dart';
import 'package:popote/features/agenda/domain/agenda_entry.dart';
import 'package:popote/features/agenda/domain/family_event.dart';
import 'package:popote/features/agenda/domain/waste_calendar.dart';
import 'package:popote/features/family/domain/family_member.dart';
import 'package:popote/features/family/domain/sitter_sheet.dart';
import 'package:popote/features/home_widgets/widget_content.dart';
import 'package:popote/features/meal_plan/domain/meal_plan.dart';
import 'package:popote/features/shopping/domain/shopping_item.dart';

final _day = DateTime(2026, 12, 24, 10);
final _supper = MealAssignment(
    dishes: [DishAssignment(dishId: 'f', dishName: 'Fondue')], accompaniment: 'Pain');

void main() {
  test('widget Aujourd hui : 8 jours prets, agenda, poubelles et repas', () {
    final start = MealPlan.getWeekStart(_day);
    final plan = MealPlan(id: 'p', weekId: MealPlan.getWeekId(start), weekStart: start, createdAt: _day)
        .setMeal(_day, 'dinner', _supper);
    final json = jsonDecode(todayWidgetJson(
      sources: AgendaSources(wasteSector: WasteSector.south, events: [
        FamilyEvent(id: 'e', title: 'Crèche', start: DateTime(2026, 12, 24, 16), end: DateTime(2026, 12, 24, 17), createdAt: _day),
      ]),
      plans: [plan],
      now: _day,
    )) as Map<String, dynamic>;
    expect(json, hasLength(8));
    final today = json['2026-12-24'];
    expect(today['title'], contains('24 décembre'));
    expect(today['today'], 'Papier et carton (avant 7 h)\n16:00  Crèche\nSouper : Fondue');
    expect(today['tomorrow'], startsWith('Noël'));
    expect(json['2026-12-31'], isNotNull);
  });

  test('widget Courses : restants seulement, par rayon', () {
    ShoppingItem item(String name, {double? q, String? unit, bool checked = false}) => ShoppingItem(
        id: name, name: name, category: ShoppingItem.detectCategory(name), quantity: q, unit: unit,
        isChecked: checked, addedAt: _day);
    final text = shoppingWidgetText([item('Lait', q: 2, unit: 'l'), item('Pommes'), item('Pain', checked: true)]);
    expect((text.title, text.items), ('Courses (2)', 'Pommes\nLait, 2 l'));
    expect(shoppingWidgetText(const []).items, 'Rien à acheter');
  });

  test('fiche baby-sitter : enfants seulement, jamais le numero d assure', () {
    final text = buildSitterSheet(
      members: [
        FamilyMember(id: 'p', odauyX6H2Z: 'u', name: 'Marc', role: FamilyRole.admin, joinedAt: _day),
        FamilyMember(id: 'k', odauyX6H2Z: '', name: 'Zoé', role: FamilyRole.child, isKid: true, joinedAt: _day,
            birthDate: DateTime(2021, 3, 1), allergies: ['fruits_a_coque'], insuranceNumber: '80756000',
            bloodType: 'A+', sitterNote: 'Coucher à 20 h'),
      ],
      info: 'Retour vers 23 h',
      todayMeals: DayMeals(meals: {'dinner': _supper}),
      now: _day,
    );
    expect(text, contains('ZOÉ, 5 ans'));
    expect(text, contains('ALLERGIES : fruits a coque'));
    expect(text, contains('Souper : Fondue, Pain'));
    expect(text, contains('Coucher à 20 h'));
    for (final hidden in ['80756000', 'A+', 'MARC']) {
      expect(text, isNot(contains(hidden)));
    }
  });

  test('notifications et widgets ouvrent des ecrans qui existent', () {
    final router = File('lib/routing/app_router.dart').readAsStringSync();
    final kotlin = File('android/app/src/main/kotlin/ch/zemax/miam_planning/PopoteWidgets.kt').readAsStringSync();
    final routes = [
      for (final p in ['meal', 'agenda', 'wallet']) NotificationService.routeFor(p)!.split('?').first,
      for (final m in RegExp(r'views\.opens\(context, "(\w+)"\)').allMatches(kotlin)) '/${m[1]}',
    ];
    expect(routes, hasLength(5));
    for (final route in routes) {
      expect(router, contains("= '$route';"));
    }
    expect(NotificationService.routeFor(null), isNull);
  });
}
