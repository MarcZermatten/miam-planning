import '../../../core/utils/dates.dart';
import '../../../core/utils/ingredient_matcher.dart';
import '../../dishes/domain/dish.dart';
import '../../family/domain/family_member.dart';
import '../../pantry/domain/pantry_item.dart';
import '../../recipes/domain/recipe.dart';

/// Une recette proposee selon ce qu'il y a au stock
class MealIdea {
  final Recipe recipe;
  final List<String> missing;

  /// Produits du stock bientot perimes que la recette permet de finir
  final List<String> usesSoon;

  /// Membres difficiles et ce qu'ils refusent ("Zoé : épinards")
  final List<String> dislikes;
  final int? daysSinceCooked;
  final double score;

  const MealIdea({
    required this.recipe,
    required this.missing,
    required this.usesSoon,
    required this.dislikes,
    required this.daysSinceCooked,
    required this.score,
  });

  bool get isReady => missing.isEmpty;
}

/// Classe les recettes : d'abord ce qui se cuisine avec le stock et evite de
/// jeter, en laissant de cote ce qui vient d'etre mange ou est deja planifie.
List<MealIdea> rankMealIdeas({
  required List<Recipe> recipes,
  required List<PantryItem> pantry,
  required List<FamilyMember> members,
  required DateTime now,
  Set<String> plannedRecipeIds = const {},
}) {
  final allergies = {for (final m in members) ...m.allergies};
  final stock = pantry.where((p) => !p.isExpired && p.quantity != 0).toList();
  final ideas = <MealIdea>[];

  for (final recipe in recipes) {
    if (recipe.ingredients.isEmpty || plannedRecipeIds.contains(recipe.id)) continue;
    if (recipe.mealType != null && recipe.mealType != MealType.plat) continue;
    if (recipe.allergens.any(allergies.contains)) continue;

    final missing = <String>[];
    final usesSoon = <String>{};
    var counted = 0;
    for (final ingredient in recipe.ingredients) {
      final name = ingredient.name.trim();
      if (name.isEmpty) continue;
      final found = stock.where((p) => IngredientMatcher.isSame(p.name, name));
      usesSoon.addAll(found.where((p) => p.expiresSoon).map((p) => p.name));
      if (ingredient.isPantryStaple) continue;
      counted++;
      if (found.isEmpty) missing.add(name);
    }

    final dislikes = [
      for (final m in members)
        if (m.isPickyEater)
          for (final avoid in m.avoidIngredients)
            if (recipe.ingredients.any((i) => IngredientMatcher.isSame(i.name, avoid)))
              '${m.name} : ${avoid.toLowerCase()}',
    ];

    final days = recipe.lastCookedAt == null
        ? null
        : daysBetween(recipe.lastCookedAt!, now);
    final score = (counted == 0 ? 1 : (counted - missing.length) / counted) * 10 -
        missing.length * 0.5 +
        usesSoon.length * 3 +
        ((recipe.averageRating ?? 3) - 3) -
        dislikes.length * 2 -
        (days != null && days < 10 ? (10 - days) * 0.6 : 0);

    ideas.add(MealIdea(
      recipe: recipe,
      missing: missing,
      usesSoon: usesSoon.toList(),
      dislikes: dislikes,
      daysSinceCooked: days,
      score: score,
    ));
  }

  ideas.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.recipe.title.compareTo(b.recipe.title);
  });
  return ideas;
}
