import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/utils/dates.dart';
import 'package:popote/core/utils/ingredient_matcher.dart';
import 'package:popote/features/family/domain/family_member.dart';
import 'package:popote/features/meal_plan/domain/meal_ideas.dart';
import 'package:popote/features/pantry/data/product_lookup.dart';
import 'package:popote/features/pantry/domain/pantry_item.dart';
import 'package:popote/features/recipes/domain/recipe.dart';
import 'package:popote/features/shopping/domain/meal_shopping.dart';
import 'package:popote/features/shopping/domain/recurring_item.dart';

final _now = DateTime.now();

Recipe _recipe(String title, List<String> ingredients,
        {List<String> allergens = const [], DateTime? cooked}) =>
    Recipe(id: title, title: title, createdAt: _now, createdBy: 'u', allergens: allergens,
        lastCookedAt: cooked, ingredients: [for (final i in ingredients) Ingredient(name: i)]);

PantryItem _stock(String name, {int? days}) => PantryItem(
    id: name, name: name, addedAt: _now, expiresAt: days == null ? null : addDays(_now, days));

void main() {
  test('noms composes', () {
    expect(IngredientMatcher.isSame('Pommes', 'pomme de terre'), isFalse);
    expect(IngredientMatcher.isSame('Patates', 'pommes de terre'), isTrue);
    expect(IngredientMatcher.isSame('Patates douces', 'pommes de terre'), isFalse);
    expect(IngredientMatcher.isSame('pommes de terre nouvelles', 'Pomme de terre'), isTrue);
    expect(IngredientMatcher.isSame('petits pois', 'petit suisse'), isFalse);
    expect(IngredientMatcher.isSame('lait de coco', 'lait'), isFalse);
    expect(IngredientMatcher.isSame('lait entier', 'lait'), isTrue);
  });

  test('classement : stock, produits a finir, repas recents, allergies', () {
    final ideas = rankMealIdeas(
      recipes: [
        _recipe('Gratin', ['Pommes de terre', 'Crème']),
        _recipe('Omelette aux épinards', ['Oeufs', 'Épinards']),
        _recipe('Soupe', ['Carottes'], cooked: addDays(_now, -1)),
        _recipe('Satay', ['Oeufs'], allergens: ['arachides']),
        _recipe('Déjà prévu', ['Oeufs']),
        _recipe('Sans détail', []),
      ],
      pantry: [_stock('Pommes'), _stock('Crème', days: -1), _stock('Oeuf'), _stock('Épinards', days: 1), _stock('Carotte')],
      members: [
        FamilyMember(id: 'z', odauyX6H2Z: '', name: 'Zoé', role: FamilyRole.child, joinedAt: _now,
            allergies: ['arachides'], isPickyEater: true, avoidIngredients: ['Épinards']),
      ],
      now: _now,
      plannedRecipeIds: {'Déjà prévu'},
    );
    expect(ideas.map((i) => i.recipe.title), ['Omelette aux épinards', 'Soupe', 'Gratin']);
    expect(ideas.first.isReady, isTrue);
    expect(ideas.first.usesSoon, ['Épinards']);
    expect(ideas.first.dislikes, ['Zoé : épinards']);
    expect(ideas.last.missing, ['Pommes de terre', 'Crème']);
  });

  test('quantites selon le nombre de personnes', () {
    final recipe = Recipe(id: 'r', title: 'R', servings: 4, createdAt: _now, createdBy: 'u',
        ingredients: [Ingredient(name: 'Riz', amount: 300, unit: 'g'), Ingredient(name: 'Sel')]);
    expect(recipe.ingredientsFor(6).map((i) => i.amount), [450, null]);
    expect(recipe.ingredientsFor(null).first.amount, 300);
    expect(MealIngredients.fromRecipe(recipe, servings: 2).ingredients.first.ingredient.amount, 150);
  });

  test('article recurrent : meme jour de semaine, sans rattrapage en rafale', () {
    RecurringItem item(DateTime next, int weeks) =>
        RecurringItem(id: 'i', name: 'Lait', everyWeeks: weeks, nextDate: next);
    final now = DateTime(2026, 12, 22, 8);
    expect(item(DateTime(2026, 12, 22), 1).isDue(now), isTrue);
    expect(item(DateTime(2026, 12, 23), 1).isDue(now), isFalse);
    expect(item(DateTime(2026, 12, 22), 1).dateAfter(now), DateTime(2026, 12, 29));
    expect(item(DateTime(2026, 11, 3), 2).dateAfter(now), DateTime(2026, 12, 29));
  });

  test('Open Food Facts : reponse reelle, inconnu, unite inexploitable', () {
    final nutella = ScannedProduct.fromOpenFoodFacts(jsonDecode(
        '{"product":{"product_name":"Nutella","product_name_fr":"Nutella","product_quantity":400,"product_quantity_unit":"g"},"status":1}'));
    expect((nutella!.name, nutella.quantity, nutella.unit), ('Nutella', 400, 'g'));
    expect(ScannedProduct.fromOpenFoodFacts({'status': 0}), isNull);
    expect(ScannedProduct.fromOpenFoodFacts({'product': {'product_name': ' '}}), isNull);
    final odd = ScannedProduct.fromOpenFoodFacts({
      'product': {'product_name': 'oeufs', 'product_quantity': '6', 'product_quantity_unit': 'pc'},
    });
    expect((odd!.name, odd.quantity), ('Oeufs', null));
  });
}
