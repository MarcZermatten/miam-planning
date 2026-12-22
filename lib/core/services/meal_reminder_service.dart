import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/family/data/family_repository.dart';
import '../../features/family/domain/family.dart';
import '../../features/meal_plan/data/meal_plan_repository.dart';
import '../../features/meal_plan/domain/meal_plan.dart';
import '../constants/app_constants.dart';
import 'notification_service.dart';

/// Heure habituelle de chaque repas
const _mealHours = {'breakfast': 7, 'lunch': 12, 'snack': 16, 'dinner': 19};

/// Rappel d'un repas encore vide
class MealReminder {
  final DateTime when;
  final String title;
  final String body;

  const MealReminder({
    required this.when,
    required this.title,
    required this.body,
  });
}

/// Calcule les rappels des [days] prochains jours, uniquement pour les repas
/// a planifier (semaine type) qui sont encore vides.
List<MealReminder> planMealReminders({
  required DateTime now,
  required FamilySettings settings,
  required List<MealPlan> plans,
  int days = 14,
}) {
  if (!settings.notificationsEnabled) return const [];

  bool isPlanned(DateTime day, String mealType) => plans.any(
      (p) => p.getMealsForDate(day).getMeal(mealType)?.isNotEmpty ?? false);

  final end = MealPlan.addDays(now, days);
  final lead = settings.reminderMinutesBefore;
  final reminders = <MealReminder>[];

  // Un rappel "2 semaines avant" concerne un repas au-dela de la periode
  for (var i = 0; i <= days + lead ~/ (24 * 60) + 1; i++) {
    final day = MealPlan.addDays(now, i);
    for (final MapEntry(key: mealType, value: hour) in _mealHours.entries) {
      if (!settings.isMealEnabled(day.weekday, mealType)) continue;
      final when = DateTime(day.year, day.month, day.day, hour, -lead);
      if (!when.isAfter(now) || when.isAfter(end)) continue;
      if (isPlanned(day, mealType)) continue;

      final label = AppConstants.mealLabels[mealType] ?? mealType;
      final dayName = AppConstants.weekDays[day.weekday - 1].toLowerCase();
      reminders.add(MealReminder(
        when: when,
        title: '$label à planifier',
        body: 'Rien de prévu pour $dayName ${day.day}.${day.month}.',
      ));
    }
  }

  reminders.sort((a, b) => a.when.compareTo(b.when));
  return reminders;
}

/// Provider for meal reminder service
final mealReminderServiceProvider = Provider<MealReminderService>((ref) {
  return MealReminderService(ref);
});

/// Replanifie les rappels au demarrage et a chaque changement du planning ou
/// des reglages : un repas planifie ne declenche plus de rappel.
final reminderBootstrapProvider = Provider<void>((ref) {
  void resync() => ref.read(mealReminderServiceProvider).scheduleReminders();

  ref.listen(currentFamilyProvider, (_, next) {
    if (next.hasValue) resync();
  });
  ref.listen(upcomingMealPlansProvider, (_, next) {
    if (next.hasValue) resync();
  });
});

/// Service for scheduling meal planning reminders
class MealReminderService {
  final Ref _ref;
  bool _running = false;
  bool _again = false;

  MealReminderService(this._ref);

  /// Annule puis replanifie tous les rappels de repas
  Future<void> scheduleReminders() async {
    // Famille et planning peuvent changer en meme temps : on serialise
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _scheduleOnce();
      } while (_again);
    } catch (e) {
      debugPrint('MealReminderService: $e');
    } finally {
      _running = false;
    }
  }

  Future<void> _scheduleOnce() async {
    final family = _ref.read(currentFamilyProvider).value;
    final plans = _ref.read(upcomingMealPlansProvider).value;
    if (family == null || plans == null) return;

    final notifications = _ref.read(notificationServiceProvider);
    await notifications.initialize();
    await cancelReminders();

    final planned = planMealReminders(
      now: DateTime.now(),
      settings: family.settings,
      plans: plans,
    );
    var id = NotificationIds.mealFirst;
    for (final reminder in planned) {
      if (id > NotificationIds.mealLast) break;
      await notifications.scheduleNotification(
        id: id++,
        title: reminder.title,
        body: reminder.body,
        scheduledTime: reminder.when,
        payload: 'meal',
        exact: false,
      );
    }
  }

  /// Annule les rappels de repas, sans toucher a ceux du portefeuille
  Future<void> cancelReminders() async {
    final notifications = _ref.read(notificationServiceProvider);
    for (final p in await notifications.getPendingNotifications()) {
      final isLegacy = p.id >= NotificationIds.breakfastReminder &&
          p.id <= NotificationIds.dinnerReminder;
      final isMeal =
          p.id >= NotificationIds.mealFirst && p.id <= NotificationIds.mealLast;
      if (isLegacy || isMeal) await notifications.cancelNotification(p.id);
    }
  }
}
