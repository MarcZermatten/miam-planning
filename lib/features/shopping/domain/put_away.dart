import '../../../core/utils/ingredient_matcher.dart';
import '../../meal_plan/domain/meal_plan.dart';
import '../../pantry/domain/pantry_item.dart';
import 'meal_shopping.dart';
import 'shopping_item.dart';

/// Rangement des articles achetes dans le stock.

/// Duree de conservation habituelle en jours, du plus precis au plus general.
/// Simple estimation de depart : la date reste modifiable.
const _shelfLife = [
  (['hache', 'tartare'], 1),
  (['jambon', 'lardon', 'bacon', 'saucisson'], 7),
  (['pomme de terre', 'patate', 'oignon', 'ail', 'courge'], 30),
  (['carotte', 'pomme', 'citron', 'orange', 'chou', 'celeri'], 14),
  (['salade', 'laitue', 'epinard', 'champignon', 'fraise', 'framboise'], 3),
  (['beurre'], 45),
  (['yaourt', 'yogourt', 'oeuf', 'gruyere', 'parmesan', 'emmental'], 21),
  (['fromage', 'creme', 'mascarpone', 'feta'], 14),
];

const _shelfLifeByCategory = {
  ShoppingCategory.viandes: 3,
  ShoppingCategory.poissons: 2,
  ShoppingCategory.fruitsLegumes: 6,
  ShoppingCategory.produitsFrais: 7,
  ShoppingCategory.boulangerie: 3,
};

/// Date de peremption proposee, null pour ce qui se garde longtemps
DateTime? suggestExpiry(ShoppingItem item, DateTime today) {
  var days = _shelfLifeByCategory[item.category];
  if (days == null) return null;
  for (final (words, life) in _shelfLife) {
    if (words.any((w) => ShoppingItem.containsWord(item.name, w))) {
      days = life;
      break;
    }
  }
  return MealPlan.addDays(today, days!);
}

const _fruits = [
  'pomme', 'poire', 'banane', 'orange', 'citron', 'fraise', 'framboise',
  'melon', 'pasteque', 'raisin', 'peche', 'abricot', 'mangue', 'ananas',
  'kiwi', 'fruit', 'clementine', 'mandarine', 'cerise', 'prune', 'myrtille',
];
const _grains = ['pate', 'riz', 'farine', 'cereale', 'muesli', 'semoule', 'quinoa'];
const _condiments = [
  'sel', 'poivre', 'huile', 'vinaigre', 'sauce', 'moutarde', 'ketchup',
  'mayonnaise', 'epice', 'bouillon', 'cornichon',
];

PantryCategory pantryCategoryFor(ShoppingItem item) {
  bool has(List<String> words) =>
      words.any((w) => ShoppingItem.containsWord(item.name, w));
  return switch (item.category) {
    ShoppingCategory.fruitsLegumes =>
      has(_fruits) && !has(const ['pomme de terre'])
          ? PantryCategory.fruits
          : PantryCategory.vegetables,
    ShoppingCategory.viandes => PantryCategory.meat,
    ShoppingCategory.poissons => PantryCategory.fish,
    ShoppingCategory.produitsFrais => PantryCategory.dairy,
    ShoppingCategory.boulangerie => PantryCategory.grains,
    ShoppingCategory.surgeles => PantryCategory.frozen,
    ShoppingCategory.boissons => PantryCategory.beverages,
    ShoppingCategory.epicerie => has(_condiments)
        ? PantryCategory.condiments
        : has(_grains)
            ? PantryCategory.grains
            : has(const ['conserve'])
                ? PantryCategory.canned
                : PantryCategory.other,
    ShoppingCategory.hygiene || ShoppingCategory.autre => PantryCategory.other,
  };
}

/// Va au stock d'office ; le reste (savon, piles...) seulement si on le coche
bool isFood(ShoppingItem item) =>
    item.category != ShoppingCategory.hygiene &&
    item.category != ShoppingCategory.autre;

/// Produits du stock a enregistrer apres rangement. Un id vide signale un
/// nouveau produit ; sinon c'est un produit existant, complete.
///
/// Deux lots aux dates differentes restent separes, pour ne pas perdre la
/// date du plus ancien.
List<PantryItem> putAway({
  required Map<ShoppingItem, DateTime?> bought,
  required List<PantryItem> pantry,
  required DateTime now,
}) {
  final stock = List.of(pantry);
  final changed = <int>{};

  bought.forEach((item, expiresAt) {
    final key = IngredientMatcher.key(item.name);
    final index = stock.indexWhere((p) =>
        IngredientMatcher.key(p.name) == key &&
        _merge(p, item, expiresAt, now) != null);
    if (index >= 0) {
      stock[index] = _merge(stock[index], item, expiresAt, now)!;
      changed.add(index);
      return;
    }
    changed.add(stock.length);
    stock.add(PantryItem(
      id: '',
      name: item.name,
      category: pantryCategoryFor(item).name,
      quantity: item.quantity,
      unit: item.unit,
      expiresAt: expiresAt,
      addedAt: now,
    ));
  });
  return [for (final i in changed) stock[i]];
}

PantryItem? _merge(
  PantryItem existing,
  ShoppingItem item,
  DateTime? expiresAt,
  DateTime now,
) {
  final before = existing.quantity;
  final added = item.quantity;

  // Suivi sans quantite : racheter veut dire que l'ancien est fini
  if (before == null && added == null) {
    return PantryItem(
      id: existing.id,
      name: existing.name,
      category: existing.category,
      unit: existing.unit,
      isStaple: existing.isStaple,
      expiresAt: expiresAt,
      addedAt: now,
    );
  }
  if (before == null || added == null) return null;

  final old = existing.expiresAt;
  final sameDate = before == 0 ||
      old == expiresAt ||
      (old != null &&
          expiresAt != null &&
          old.year == expiresAt.year &&
          old.month == expiresAt.month &&
          old.day == expiresAt.day);
  if (!sameDate) return null;

  final sum = addQuantities(before, existing.unit, added, item.unit);
  if (sum == null) return null;
  return PantryItem(
    id: existing.id,
    name: existing.name,
    category: existing.category,
    quantity: sum,
    unit: existing.unit,
    isStaple: existing.isStaple,
    expiresAt: expiresAt,
    addedAt: now,
  );
}
