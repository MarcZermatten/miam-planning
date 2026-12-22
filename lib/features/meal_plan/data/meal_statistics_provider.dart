import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Family;
import '../../family/data/family_repository.dart';
import '../../family/domain/family.dart';
import '../domain/meal_plan.dart';
import '../domain/meal_statistics.dart';

/// Stream provider for real-time statistics updates
final mealStatisticsStreamProvider = StreamProvider<MealStatistics>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value(MealStatistics());

  final family = ref.watch(currentFamilyProvider).value;
  final settings = family?.settings ?? FamilySettings();
  // Repas a planifier selon la semaine type
  var totalMeals = 0;
  for (var day = 1; day <= 7; day++) {
    totalMeals +=
        settings.enabledMeals.where((m) => settings.isMealEnabled(day, m)).length;
  }

  final firestore = FirebaseFirestore.instance;
  final now = DateTime.now();
  final eightWeeksAgo = now.subtract(const Duration(days: 56));
  final currentWeekStart = MealPlan.getWeekStart(now);

  return firestore
      .collection('families')
      .doc(familyId)
      .collection('mealPlans')
      .where('weekStart', isGreaterThanOrEqualTo: Timestamp.fromDate(eightWeeksAgo))
      .snapshots()
      .map((snapshot) {
    final mealPlans = snapshot.docs
        .map((doc) => MealPlan.fromFirestore(doc))
        .toList();

    return MealStatisticsCalculator.calculate(
      mealPlans: mealPlans,
      currentWeekStart: currentWeekStart,
      totalMealsThisWeek: totalMeals,
    );
  });
});
