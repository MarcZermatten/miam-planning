import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/meal_reminder_service.dart';
import '../../../../routing/app_router.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../family/data/family_repository.dart';
import '../../../recipes/data/recipe_repository.dart';
import '../../data/meal_plan_repository.dart';
import '../../domain/meal_plan.dart';
import '../widgets/freezer_card.dart';
import '../widgets/meal_stats_card.dart';
import '../widgets/wines_alert_card.dart';
import '../../../agenda/data/agenda_reminder_service.dart';
import '../../../agenda/presentation/today_card.dart';
import '../../../shopping/data/recurring_repository.dart';
import '../../../wallet/data/wallet_reminder_service.dart';
import '../../../wallet/presentation/widgets/deadlines_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Replanifie les rappels de repas au demarrage (perdus apres reboot)
    ref.watch(reminderBootstrapProvider);
    // Rappels du portefeuille (echeances de documents, sante)
    ref.watch(walletReminderBootstrapProvider);
    // Agenda, poubelles et taches
    ref.watch(agendaReminderBootstrapProvider);
    // Articles recurrents arrives a echeance
    ref.watch(recurringBootstrapProvider);

    final today = DateTime.now();
    final dayName = AppConstants.weekDays[today.weekday - 1];
    final currentUser = ref.watch(currentUserProvider);
    final mealPlanAsync = ref.watch(weekMealPlanProvider(MealPlan.getWeekStart(today)));
    final family = ref.watch(currentFamilyProvider).value;
    final enabledMeals = [
      for (final meal in family?.settings.enabledMeals ?? ['lunch', 'dinner'])
        if (family?.settings.isMealEnabled(today.weekday, meal) ?? true) meal,
    ];
    final recipesAsync = ref.watch(familyRecipesProvider);

    // Get user's first name
    String greeting = 'Bonjour';
    if (currentUser != null && currentUser.displayName != null) {
      final firstName = currentUser.displayName!.split(' ').first;
      greeting = 'Bonjour $firstName';
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/popote_logo.png',
                height: 32,
                width: 32,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 8),
            const Text('Popote'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.family_restroom),
            tooltip: 'Ma famille',
            onPressed: () => context.push(AppRoutes.familySettings),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Greeting
            Text(
              '$greeting !',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(
              '$dayName ${today.day}/${today.month}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: context.colorTextSecondary,
                  ),
            ),
            const SizedBox(height: 24),

            // Agenda et taches d'aujourd'hui et de demain
            const TodayCard(),

            // Today's meals (from actual meal plan)
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Repas du jour',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => context.push(AppRoutes.mealIdeas),
                  icon: const Icon(Icons.lightbulb_outline, size: 20),
                  label: const Text('Des idées'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            mealPlanAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Erreur: $e'),
              data: (mealPlan) {
                final dayMeals = mealPlan?.getMealsForDate(today);
                if (enabledMeals.isEmpty) {
                  return Text(
                    'Aucun repas à planifier aujourd\'hui',
                    style: TextStyle(color: context.colorTextSecondary),
                  );
                }
                return Column(
                  children: enabledMeals.map((mealType) {
                    final assignment = dayMeals?.getMeal(mealType);
                    final label = AppConstants.mealLabels[mealType] ?? mealType;
                    final icon = _getMealIcon(mealType);
                    final color = _getMealColor(mealType);

                    // Format meal display with accompaniment
                    String mealDisplay = 'Non planifié';
                    if (assignment != null && assignment.isNotEmpty) {
                      mealDisplay = assignment.dishes.map((d) => d.dishName).join(' + ');
                      if (assignment.accompaniment != null &&
                          assignment.accompaniment!.isNotEmpty) {
                        mealDisplay += ' + ${assignment.accompaniment}';
                      }
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _buildMealCard(
                        context,
                        label,
                        mealDisplay,
                        icon,
                        color,
                        hasRecipe: assignment != null && assignment.isNotEmpty,
                        // Plat rapide ou congele : pas de recette a ouvrir
                        onTap: assignment?.firstDish?.recipeId != null
                            ? () => context.push(
                                '/recipes/${assignment!.firstDish!.recipeId}')
                            : () => context.go(AppRoutes.weeklyPlanner),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 24),

            // Echeances proches (documents, sante)
            const DeadlinesCard(),

            // Quick actions
            const Text(
              'Actions rapides',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildQuickAction(
                    context,
                    'Agenda',
                    Icons.event_outlined,
                    context.colorPrimaryDark,
                    () => context.push(AppRoutes.agenda),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildQuickAction(
                    context,
                    'Tâches',
                    Icons.checklist,
                    context.colorPrimaryDark,
                    () => context.push(AppRoutes.tasks),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildQuickAction(
                    context,
                    'Portefeuille',
                    Icons.wallet_outlined,
                    context.colorPrimaryDark,
                    () => context.push(AppRoutes.wallet),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Meal statistics
            const MealStatsCard(),
            const SizedBox(height: 24),

            // Freezer summary
            const FreezerCard(),
            const SizedBox(height: 24),

            // Wines to consume soon
            const WinesAlertCard(),
            const SizedBox(height: 24),

            // Popular recipes
            recipesAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (recipes) {
                final popular = recipes.where((r) => r.ratings.isNotEmpty).toList()
                  ..sort((a, b) => (b.averageRating ?? 0).compareTo(a.averageRating ?? 0));

                if (popular.isEmpty) return const SizedBox.shrink();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Recettes populaires',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go(AppRoutes.recipes),
                          child: const Text('Voir tout'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...popular.take(3).map((recipe) => Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: context.colorSurfaceVariant,
                          backgroundImage: recipe.imageUrl != null
                              ? NetworkImage(recipe.imageUrl!)
                              : null,
                          child: recipe.imageUrl == null
                              ? const Icon(Icons.restaurant)
                              : null,
                        ),
                        title: Text(recipe.title),
                        subtitle: Row(
                          children: [
                            const Icon(Icons.star, size: 16, color: AppColors.warning),
                            const SizedBox(width: 4),
                            Text('${recipe.averageRating?.toStringAsFixed(1) ?? "-"}'),
                            if (recipe.isKidApproved) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.child_care, size: 16, color: AppColors.fruits),
                            ],
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/recipes/${recipe.id}'),
                      ),
                    )),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  IconData _getMealIcon(String mealType) {
    return switch (mealType) {
      'breakfast' => Icons.free_breakfast_outlined,
      'lunch' => Icons.wb_sunny_outlined,
      'snack' => Icons.cookie_outlined,
      'dinner' => Icons.nightlight_outlined,
      _ => Icons.restaurant,
    };
  }

  Color _getMealColor(String mealType) {
    return switch (mealType) {
      'breakfast' => Colors.orange,
      'lunch' => Colors.amber,
      'snack' => AppColors.fruits,
      'dinner' => Colors.indigo,
      _ => AppColors.primary,
    };
  }

  Widget _buildMealCard(
    BuildContext context,
    String mealType,
    String recipeName,
    IconData icon,
    Color color, {
    bool hasRecipe = false,
    VoidCallback? onTap,
  }) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.2),
          child: Icon(icon, color: color),
        ),
        title: Text(mealType),
        subtitle: Text(
          recipeName,
          style: TextStyle(
            color: hasRecipe ? context.colorTextPrimary : context.colorTextHint,
            fontWeight: hasRecipe ? FontWeight.w500 : FontWeight.normal,
          ),
        ),
        trailing: Icon(
          hasRecipe ? Icons.chevron_right : Icons.add_circle_outline,
          color: hasRecipe ? null : context.colorTextHint,
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _buildQuickAction(
    BuildContext context,
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
