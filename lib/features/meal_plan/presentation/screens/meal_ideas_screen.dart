import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../routing/app_router.dart';
import '../../../dishes/data/dish_repository.dart';
import '../../../family/data/family_repository.dart';
import '../../../pantry/data/pantry_repository.dart';
import '../../../recipes/data/recipe_repository.dart';
import '../../../recipes/domain/recipe.dart';
import '../../../shopping/domain/meal_shopping.dart';
import '../../../shopping/presentation/meal_shopping_sheet.dart';
import '../../../wallet/presentation/widgets/wallet_widgets.dart';
import '../../data/meal_plan_repository.dart';
import '../../domain/meal_ideas.dart';
import '../../domain/meal_plan.dart';

/// « Qu'est-ce qu'on mange ? » : les recettes classees selon le stock
class MealIdeasScreen extends ConsumerStatefulWidget {
  const MealIdeasScreen({super.key});

  @override
  ConsumerState<MealIdeasScreen> createState() => _MealIdeasScreenState();
}

class _MealIdeasScreenState extends ConsumerState<MealIdeasScreen> {
  bool _quickOnly = false;
  bool _readyOnly = false;

  Future<void> _plan(Recipe recipe) async {
    final slot = await showModalBottomSheet<(DateTime, String)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _SlotSheet(),
    );
    final familyId = ref.read(currentFamilyIdProvider);
    if (slot == null || familyId == null || !mounted) return;
    final (day, mealType) = slot;
    final messenger = ScaffoldMessenger.of(context);
    final servings = ref.read(currentFamilyProvider).value?.settings.servings;
    try {
      await ref.read(mealPlanRepositoryProvider).addDish(
            familyId: familyId,
            date: day,
            mealType: mealType,
            dish: DishAssignment(
              dishId: recipe.dishId ?? recipe.id,
              dishName: recipe.title,
              recipeId: recipe.id,
              recipeName: recipe.displayName,
              categories: const ['complete'],
            ),
          );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Planification impossible : $e')));
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text('${recipe.title} : ${relativeDay(day, DateTime.now()).toLowerCase()}, '
          '${AppConstants.mealLabels[mealType]!.toLowerCase()}'),
      action: SnackBarAction(
        label: 'Courses',
        onPressed: () {
          if (!mounted) return;
          showMealShoppingSheet(
            context,
            subtitle: '${recipe.title}, pour ${servings ?? recipe.servings} personnes',
            meals: MealIngredients.fromRecipe(recipe, servings: servings),
          );
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final recipes = ref.watch(familyRecipesProvider);
    final pantry = ref.watch(pantryItemsProvider);
    final plans = ref.watch(upcomingMealPlansProvider).value ?? const <MealPlan>[];
    final frozen = ref.watch(frozenDishesProvider).value ?? const [];
    final now = DateTime.now();

    if (recipes.isLoading || pantry.isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text("Qu'est-ce qu'on mange ?")),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final all = rankMealIdeas(
      recipes: recipes.value ?? const [],
      pantry: pantry.value ?? const [],
      members: ref.watch(familyMembersProvider).value ?? const [],
      now: now,
      plannedRecipeIds: {
        for (final plan in plans)
          for (var i = 0; i < 7; i++)
            if (daysBetween(now, addDays(plan.weekStart, i)) >= 0)
              for (final meal in plan.getMealsForDate(addDays(plan.weekStart, i)).meals.values)
                for (final dish in meal?.dishes ?? const <DishAssignment>[])
                  if (dish.recipeId != null) dish.recipeId!,
      },
    );
    final ideas = all
        .where((i) => (!_quickOnly || (i.recipe.isQuick && i.recipe.totalTime > 0)) &&
            (!_readyOnly || i.isReady))
        .take(20)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text("Qu'est-ce qu'on mange ?")),
      body: all.isEmpty && frozen.isEmpty
          ? WalletEmptyState(
              icon: Icons.menu_book_outlined,
              title: 'Pas encore d\'idée',
              message: 'Ajoutez des recettes avec leurs ingrédients : Popote les '
                  'classera selon ce que vous avez au stock.',
              actionLabel: 'Ajouter une recette',
              onAction: () => context.push(AppRoutes.addRecipe),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: const Text('20 min maximum'),
                      selected: _quickOnly,
                      onSelected: (v) => setState(() => _quickOnly = v),
                    ),
                    FilterChip(
                      label: const Text('Rien à acheter'),
                      selected: _readyOnly,
                      onSelected: (v) => setState(() => _readyOnly = v),
                    ),
                  ],
                ),
                if (frozen.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Prêt au congélateur : ${frozen.map((d) => '${d.name} (${d.frozenPortions})').join(', ')}',
                    style: TextStyle(color: context.colorTextSecondary),
                  ),
                ],
                const SizedBox(height: 12),
                if (ideas.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Text(
                      'Aucune recette avec ces critères.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.colorTextSecondary),
                    ),
                  ),
                for (final idea in ideas)
                  _IdeaCard(idea: idea, onPlan: () => _plan(idea.recipe)),
              ],
            ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  final MealIdea idea;
  final VoidCallback onPlan;

  const _IdeaCard({required this.idea, required this.onPlan});

  @override
  Widget build(BuildContext context) {
    final recipe = idea.recipe;
    final secondary = TextStyle(color: context.colorTextSecondary, fontSize: 13);
    final missing = idea.missing.take(4).join(', ');
    final more = idea.missing.length - 4;
    final facts = [
      if (recipe.totalTime > 0) '${recipe.totalTime} min',
      if (idea.daysSinceCooked != null)
        idea.daysSinceCooked == 0
            ? "cuisiné aujourd'hui"
            : 'cuisiné il y a ${idea.daysSinceCooked} j',
    ].join(' · ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/recipes/${recipe.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(recipe.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    if (facts.isNotEmpty) Text(facts, style: secondary),
                    Text(
                      idea.isReady
                          ? 'Tout est au stock'
                          : 'Manque : $missing${more > 0 ? ' et $more autre${more > 1 ? 's' : ''}' : ''}',
                      style: TextStyle(
                        fontSize: 13,
                        color: idea.isReady ? context.colorPrimaryDark : null,
                        fontWeight: idea.isReady ? FontWeight.w600 : null,
                      ),
                    ),
                    if (idea.usesSoon.isNotEmpty)
                      Text('À finir vite : ${idea.usesSoon.join(', ')}',
                          style: const TextStyle(fontSize: 13, color: AppColors.warning)),
                    if (idea.dislikes.isNotEmpty)
                      Text('N\'aime pas, ${idea.dislikes.join(', ')}', style: secondary),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_calendar_outlined),
                tooltip: 'Planifier',
                onPressed: onPlan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Choix du repas parmi les sept prochains jours
class _SlotSheet extends ConsumerWidget {
  const _SlotSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(currentFamilyProvider).value?.settings;
    final plans = ref.watch(upcomingMealPlansProvider).value ?? const <MealPlan>[];
    final now = DateTime.now();
    const types = AppConstants.primaryMealTypes;

    MealAssignment? planned(DateTime day, String type) {
      final weekStart = MealPlan.getWeekStart(day);
      for (final plan in plans) {
        if (isSameDay(plan.weekStart, weekStart)) {
          return plan.getMealsForDate(day).getMeal(type);
        }
      }
      return null;
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      children: [
        const Text('Pour quel repas ?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (var i = 0; i < 7; i++)
          for (final type in types)
            if (settings == null ||
                settings.isMealEnabled(addDays(now, i).weekday, type))
              Builder(builder: (context) {
                final day = addDays(now, i);
                final current = planned(day, type);
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${relativeDay(day, now)}, '
                      '${AppConstants.mealLabels[type]!.toLowerCase()}'),
                  subtitle: current == null || current.isEmpty
                      ? null
                      : Text('En plus de : ${current.dishes.map((d) => d.dishName).join(', ')}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, (day, type)),
                );
              }),
      ],
    );
  }
}
