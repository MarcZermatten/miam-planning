import 'package:flutter_test/flutter_test.dart';
import 'package:popote/features/meal_plan/domain/meal_plan.dart';
import 'package:popote/features/pantry/domain/pantry_item.dart';
import 'package:popote/features/recipes/domain/recipe.dart';
import 'package:popote/features/shopping/domain/meal_shopping.dart';
import 'package:popote/features/shopping/domain/put_away.dart';
import 'package:popote/features/shopping/domain/shopping_item.dart';

final _now = DateTime.now();
final _today = DateTime(_now.year, _now.month, _now.day);

MealIngredient _ing(String name, [double? amount, String? unit, bool staple = false]) => (
      ingredient: Ingredient(name: name, amount: amount, unit: unit, isPantryStaple: staple),
      source: 'R',
    );

PantryItem _stock(String name, {double? qty, String? unit, int? days, bool staple = false}) =>
    PantryItem(
      id: name,
      name: name,
      quantity: qty,
      unit: unit,
      isStaple: staple,
      expiresAt: days == null ? null : MealPlan.addDays(_today, days),
      addedAt: _today,
    );

ShoppingItem _item(String name, {double? qty, String? unit, bool checked = false}) => ShoppingItem(
      id: name,
      name: name,
      category: ShoppingItem.detectCategory(name),
      quantity: qty,
      unit: unit,
      isChecked: checked,
      addedAt: _today,
    );

ShoppingNeed _need(List<MealIngredient> i,
        {List<PantryItem> stock = const [], List<ShoppingItem> list = const []}) =>
    computeNeeds(ingredients: i, pantry: stock, shopping: list).single;

void main() {
  group('besoins', () {
    test('additionne les recettes, unites converties', () {
      final n = _need([_ing('Farine', 800, 'g'), _ing('farine', 0.5, 'kg')]);
      expect((n.quantity, n.unit), (1.3, 'kg'));
      final spoons = _need([_ing('Huile', 1, 'cs'), _ing('Huile', 2, 'cs')]);
      expect((spoons.quantity, spoons.unit), (3.0, 'cs'));
    });

    test('deduit le stock, sauf perime ou vide', () {
      final i = [_ing('Farine', 500, 'g')];
      expect(_need(i, stock: [_stock('Farine', qty: 1, unit: 'kg')]).status, NeedStatus.inStock);
      final partial = _need(i, stock: [_stock('Farine', qty: 200, unit: 'g')]);
      expect((partial.status, partial.quantity, partial.unit), (NeedStatus.partial, 300.0, 'g'));
      expect(_need(i, stock: [_stock('Farine', days: -1)]).status, NeedStatus.missing);
      expect(_need(i, stock: [_stock('Farine', qty: 0)]).status, NeedStatus.missing);
      expect(_need(i, stock: [_stock('Farine')]).status, NeedStatus.inStock);
      expect(_need(i, stock: [_stock('Farine', staple: true)]).status, NeedStatus.staple);
    });

    test('un nom proche ne masque jamais un achat', () {
      final potato = _need([_ing('Pommes de terre', 1, 'kg')], stock: [_stock('Pomme')]);
      expect(potato.toBuy, isTrue);
      final onion = _need([_ing('Oignon')], stock: [_stock('Oignons rouges')]);
      expect(onion.toBuy, isTrue);
      expect(onion.similarInStock, 'Oignons rouges');
      final fish = _need([_ing('Filet de saumon')], stock: [_stock('Filet de poulet')]);
      expect((fish.toBuy, fish.similarInStock), (true, null));
    });

    test('deja sur la liste : complete la ligne, ignore les coches', () {
      final i = [_ing('Lait', 1, 'l')];
      expect(_need(i, list: [_item('Lait')]).status, NeedStatus.onList);
      final more = _need(i, list: [_item('Lait', qty: 4, unit: 'dl')]);
      expect((more.status, more.quantity, more.listItem?.id), (NeedStatus.partial, 0.6, 'Lait'));
      expect(_need(i, list: [_item('Lait', checked: true)]).status, NeedStatus.missing);
      expect(addQuantities(4, 'dl', 0.6, 'l'), closeTo(10, 1e-9));
      expect(addQuantities(2, null, 300, 'g'), isNull);
    });

    test('planning : ni jours passes, ni congelateur', () {
      final monday = DateTime(2026, 12, 21);
      Recipe recipe(String id) => Recipe(
          id: id, title: id, createdAt: monday, createdBy: 'u', ingredients: [Ingredient(name: 'I$id')]);
      MealAssignment meal(String id, {bool frozen = false, String? side}) => MealAssignment(
          dishes: [DishAssignment(dishId: id, dishName: id, recipeId: id, fromFreezer: frozen)],
          accompaniment: side);
      final plan = MealPlan(id: 'p', weekId: 'w', weekStart: monday, createdAt: monday)
          .setMeal(monday, 'lunch', meal('hier'))
          .setMeal(DateTime(2026, 12, 22), 'dinner', meal('soir', side: 'Riz + salade'))
          .setMeal(DateTime(2026, 12, 27), 'lunch', meal('gele', frozen: true))
          .setMeal(DateTime(2026, 12, 27), 'dinner', meal('inconnu'));
      final result = MealIngredients.fromPlan(
          plan, [recipe('hier'), recipe('soir'), recipe('gele')],
          today: DateTime(2026, 12, 22, 20));
      expect(result.ingredients.map((i) => i.ingredient.name), ['Isoir', 'Riz', 'salade']);
      expect(result.withoutIngredients, ['inconnu']);
    });
  });

  group('rangement', () {
    List<PantryItem> store(ShoppingItem item, List<PantryItem> stock, {int? days}) => putAway(
        bought: {item: days == null ? null : MealPlan.addDays(_today, days)},
        pantry: stock,
        now: _now);

    test('dates proposees', () {
      DateTime? expiry(String name) => suggestExpiry(_item(name), _today);
      expect(expiry('Bœuf haché'), MealPlan.addDays(_today, 1));
      expect(expiry('Salade'), MealPlan.addDays(_today, 3));
      expect(expiry('Pommes de terre'), MealPlan.addDays(_today, 30));
      expect(expiry('Riz'), isNull);
    });

    test('categories du stock', () {
      expect(pantryCategoryFor(_item('Pommes')), PantryCategory.fruits);
      expect(pantryCategoryFor(_item('Pommes de terre')), PantryCategory.vegetables);
      expect(pantryCategoryFor(_item('Sauce tomate')), PantryCategory.condiments);
      expect(pantryCategoryFor(_item('Pâtes')), PantryCategory.grains);
    });

    test('meme date : additionne ; autre date : lot separe', () {
      final same = store(_item('Lait', qty: 5, unit: 'dl'),
          [_stock('lait', qty: 1, unit: 'l', days: 7)], days: 7).single;
      expect((same.id, same.quantity, same.unit), ('lait', 1.5, 'l'));
      final other = store(_item('Lait', qty: 1, unit: 'l'),
          [_stock('lait', qty: 1, unit: 'l', days: 2)], days: 7).single;
      expect((other.id, other.quantity), ('', 1.0));
    });

    test('sans quantite : date renouvelee, pas de doublon', () {
      final milk = store(_item('Lait'), [_stock('Lait', days: -3)], days: 7).single;
      expect(milk.id, 'Lait');
      expect(milk.isExpired, isFalse);
    });

    test('unites incomparables : nouveau produit', () {
      final t = store(_item('Tomates', qty: 500, unit: 'g'), [_stock('Tomates', qty: 3)]).single;
      expect((t.id, t.quantity), ('', 500.0));
    });

    test('deux articles identiques dans le panier fusionnent', () {
      final result = putAway(bought: {
        _item('Riz', qty: 1, unit: 'kg'): null,
        ShoppingItem(id: 'x', name: 'riz', category: ShoppingCategory.epicerie, quantity: 500, unit: 'g', addedAt: _today): null,
      }, pantry: [], now: _now);
      expect(result.single.quantity, 1.5);
    });
  });
}
