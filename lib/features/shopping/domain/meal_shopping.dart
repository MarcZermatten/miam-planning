import '../../../core/utils/ingredient_matcher.dart';
import '../../../core/utils/quantity_utils.dart';
import '../../meal_plan/domain/meal_plan.dart';
import '../../pantry/domain/pantry_item.dart';
import '../../recipes/domain/recipe.dart';
import 'shopping_item.dart';

/// Du planning (ou d'une recette) a la liste de courses, en deduisant ce qui
/// est deja au stock ou sur la liste.

/// Ingredient demande par un repas
typedef MealIngredient = ({Ingredient ingredient, String source});

/// Ingredients a prevoir, et plats dont on ne connait pas les ingredients
class MealIngredients {
  final List<MealIngredient> ingredients;
  final List<String> withoutIngredients;

  const MealIngredients({
    required this.ingredients,
    this.withoutIngredients = const [],
  });

  /// [servings] : nombre de personnes, celui de la recette sinon
  factory MealIngredients.fromRecipe(Recipe recipe, {int? servings}) =>
      MealIngredients(
        ingredients: [
          for (final i in recipe.ingredientsFor(servings))
            (ingredient: i, source: recipe.title),
        ],
      );

  /// Repas de la semaine, sans les jours passes ni les plats du congelateur
  factory MealIngredients.fromPlan(
    MealPlan plan,
    List<Recipe> recipes, {
    required DateTime today,
    int? servings,
  }) {
    final byId = {for (final r in recipes) r.id: r};
    final firstDay = DateTime(today.year, today.month, today.day);
    final ingredients = <MealIngredient>[];
    final unknown = <String>{};

    for (var i = 0; i < 7; i++) {
      final day = MealPlan.addDays(plan.weekStart, i);
      if (day.isBefore(firstDay)) continue;
      for (final meal in plan.getMealsForDate(day).meals.values) {
        if (meal == null) continue;
        for (final dish in meal.dishes) {
          if (dish.fromFreezer) continue;
          final recipe = byId[dish.recipeId];
          if (recipe == null || recipe.ingredients.isEmpty) {
            unknown.add(dish.dishName);
            continue;
          }
          ingredients.addAll(
              MealIngredients.fromRecipe(recipe, servings: servings).ingredients);
        }
        // "Pâtes", "Riz + salade"
        for (final side in (meal.accompaniment ?? '').split(RegExp(r'[+,]'))) {
          if (side.trim().isEmpty) continue;
          ingredients.add((
            ingredient: Ingredient(name: side.trim()),
            source: 'Accompagnement',
          ));
        }
      }
    }
    return MealIngredients(
      ingredients: ingredients,
      withoutIngredients: unknown.toList(),
    );
  }
}

enum NeedStatus { missing, partial, inStock, onList, staple }

/// Une ligne proposee pour la liste de courses
class ShoppingNeed {
  final String key;
  final String name;

  /// Quantite a acheter (deduction faite du stock si elle est comparable)
  final double? quantity;
  final String? unit;
  final NeedStatus status;
  final List<String> sources;

  /// Produit du stock au nom proche, a verifier soi-meme ("oignon" / "oignon rouge")
  final String? similarInStock;

  /// Article deja sur la liste dont il suffit d'augmenter la quantite
  final ShoppingItem? listItem;

  const ShoppingNeed({
    required this.key,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.status,
    required this.sources,
    this.similarInStock,
    this.listItem,
  });

  /// Coche d'office
  bool get toBuy =>
      status == NeedStatus.missing || status == NeedStatus.partial;
}

/// Unite dans laquelle deux quantites s'additionnent : g pour les poids, ml
/// pour les volumes, sinon l'unite elle-meme (une gousse n'est pas une piece)
String _baseUnit(String? unit) {
  final normalized = QuantityUtils.normalizeUnit(unit);
  if (normalized == null || normalized == 'pc') return 'pc';
  final info = QuantityUtils.standardUnits[normalized];
  final convertible = info != null &&
      (info.category == UnitCategory.weight ||
          info.category == UnitCategory.volume);
  return convertible ? info.baseUnit : normalized;
}

double _inBase(double amount, String? unit) {
  final base = _baseUnit(unit);
  if (base != 'g' && base != 'ml') return amount;
  return QuantityUtils.convert(amount, unit!, base) ?? amount;
}

/// Additionne deux quantites dans l'unite de la premiere ; null si elles ne
/// se comparent pas ("2 pièces" et "300 g")
double? addQuantities(double a, String? unitA, double b, String? unitB) {
  final base = _baseUnit(unitA);
  if (base != _baseUnit(unitB)) return null;
  if (base != 'g' && base != 'ml') return a + b;
  return QuantityUtils.convert(_inBase(a, unitA) + _inBase(b, unitB), base, unitA!);
}

class _Total {
  final String name;
  final sources = <String>{};

  /// Total par unite de base, null tant qu'aucune quantite n'est connue
  final amounts = <String, double>{};

  /// Unite d'origine si elle est la meme partout ("3 cs" plutot que "45 ml")
  final units = <String, Set<String?>>{};
  bool isStaple = false;

  _Total(this.name);
}

List<ShoppingNeed> computeNeeds({
  required List<MealIngredient> ingredients,
  required List<PantryItem> pantry,
  required List<ShoppingItem> shopping,
}) {
  final totals = <String, _Total>{};
  for (final (:ingredient, :source) in ingredients) {
    if (ingredient.name.trim().isEmpty) continue;
    final total = totals.putIfAbsent(
      IngredientMatcher.key(ingredient.name),
      () => _Total(_capitalize(ingredient.name.trim())),
    );
    total.sources.add(source);
    total.isStaple |= ingredient.isPantryStaple;
    final amount = ingredient.amount;
    if (amount == null) continue;
    final base = _baseUnit(ingredient.unit);
    total.amounts[base] =
        (total.amounts[base] ?? 0) + _inBase(amount, ingredient.unit);
    total.units.putIfAbsent(base, () => {}).add(ingredient.unit);
  }

  // Un produit perime ou vide ne compte pas comme disponible
  final available = pantry.where((p) => !p.isExpired && p.quantity != 0).toList();
  final pending = shopping.where((s) => !s.isChecked).toList();

  final needs = <ShoppingNeed>[];
  totals.forEach((key, total) {
    final stock =
        available.where((p) => IngredientMatcher.key(p.name) == key).toList();
    final listed =
        pending.where((s) => IngredientMatcher.key(s.name) == key).toList();
    final similar = stock.isEmpty
        ? available
            .where((p) => IngredientMatcher.isVariant(p.name, total.name))
            .firstOrNull
            ?.name
        : null;

    final bases =
        total.amounts.isEmpty ? <String?>[null] : <String?>[...total.amounts.keys];
    for (final base in bases) {
      final needed = base == null ? null : total.amounts[base]!;

      ShoppingNeed need(NeedStatus status, double? amount, [ShoppingItem? item]) {
        final (quantity, unit) = _display(amount, base, total.units[base]);
        return ShoppingNeed(
          key: '$key|$base',
          name: total.name,
          quantity: quantity,
          unit: unit,
          status: status,
          sources: total.sources.toList(),
          similarInStock: similar,
          listItem: item,
        );
      }

      // Sans quantite comparable, en avoir suffit
      double? remaining = needed;
      bool covers(double? quantity, String? unit) {
        final left = remaining;
        if (left == null || quantity == null || _baseUnit(unit) != base) {
          return true;
        }
        final rest = left - _inBase(quantity, unit);
        remaining = rest;
        return rest <= 0.001;
      }

      if (total.isStaple || stock.any((p) => p.isStaple)) {
        needs.add(need(NeedStatus.staple, needed));
      } else if (stock.any((p) => covers(p.quantity, p.unit))) {
        needs.add(need(NeedStatus.inStock, needed));
      } else if (listed.any((s) => covers(s.quantity, s.unit))) {
        needs.add(need(NeedStatus.onList, needed));
      } else if (stock.isEmpty && listed.isEmpty) {
        needs.add(need(NeedStatus.missing, needed));
      } else {
        needs.add(need(NeedStatus.partial, remaining, listed.firstOrNull));
      }
    }
  });

  needs.sort((a, b) => IngredientMatcher.normalize(a.name)
      .compareTo(IngredientMatcher.normalize(b.name)));
  return needs;
}

(double?, String?) _display(double? amount, String? base, Set<String?>? units) {
  if (amount == null || base == null) return (null, null);
  if (units != null && units.length == 1) {
    final unit = units.first;
    if (base != 'g' && base != 'ml') return (amount, unit);
    return (QuantityUtils.convert(amount, base, unit!), unit);
  }
  if (base == 'pc') return (amount, null);
  final best = QuantityUtils.optimizeDisplay(amount, base);
  return (best.amount, best.unit);
}

String _capitalize(String s) => s[0].toUpperCase() + s.substring(1);
