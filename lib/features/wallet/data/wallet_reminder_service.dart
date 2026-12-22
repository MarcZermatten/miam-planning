import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/notification_service.dart';
import '../../family/data/family_repository.dart';
import '../../family/domain/family_member.dart';
import '../domain/health_entry.dart';
import '../domain/household_document.dart';
import 'wallet_repository.dart';

/// Rappel a planifier sur le telephone.
class PlannedReminder {
  final DateTime when;
  final String title;
  final String body;

  const PlannedReminder({
    required this.when,
    required this.title,
    required this.body,
  });
}

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Calcule les rappels a venir pour les documents et le carnet de sante.
///
/// Chaque echeance donne au plus deux rappels : le rappel anticipe
/// (X jours avant) et un dernier rappel la veille. Seuls ceux encore a
/// venir sont retournes, ce qui rend le calcul rejouable a volonte sans
/// jamais notifier deux fois la meme chose.
List<PlannedReminder> planWalletReminders({
  required DateTime now,
  required List<HouseholdDocument> documents,
  required List<HealthEntry> healthEntries,
  required List<FamilyMember> members,
  int max = 200,
}) {
  String prefix(String? memberId) {
    if (memberId == null) return '';
    for (final m in members) {
      if (m.id == memberId) return '${m.name} · ';
    }
    return '';
  }

  final reminders = <PlannedReminder>[];

  void add(DateTime early, DateTime deadline, String title, String body) {
    final eve = DateTime(deadline.year, deadline.month, deadline.day - 1, 9);
    final moments = <DateTime>{early, eve};
    for (final when in moments) {
      if (when.isAfter(now)) {
        reminders.add(PlannedReminder(when: when, title: title, body: body));
      }
    }
  }

  for (final doc in documents) {
    final expiry = doc.expiryDate;
    final reminder = doc.reminderDate;
    if (expiry == null || reminder == null) continue;
    add(
      reminder,
      expiry,
      'Échéance : ${doc.title}',
      '${prefix(doc.memberId)}expire le ${_date(expiry)}',
    );
  }

  for (final entry in healthEntries) {
    final next = entry.nextDate;
    final reminder = entry.reminderDate;
    if (next == null || reminder == null) continue;
    add(
      reminder,
      next,
      'Santé : ${entry.title}',
      '${prefix(entry.memberId)}à prévoir pour le ${_date(next)}',
    );
  }

  reminders.sort((a, b) => a.when.compareTo(b.when));
  return reminders.take(max).toList();
}

final walletReminderServiceProvider = Provider<WalletReminderService>((ref) {
  return WalletReminderService(ref);
});

/// Replanifie les rappels du portefeuille a chaque changement des donnees
/// (y compris au demarrage, les alarmes etant perdues apres un reboot).
final walletReminderBootstrapProvider = Provider<void>((ref) {
  void resync() {
    ref.read(walletReminderServiceProvider).sync();
  }

  ref.listen(householdDocumentsProvider, (_, next) {
    if (next.hasValue) resync();
  });
  ref.listen(healthEntriesProvider, (_, next) {
    if (next.hasValue) resync();
  });
});

class WalletReminderService {
  final Ref _ref;
  bool _running = false;
  bool _again = false;

  WalletReminderService(this._ref);

  /// Annule puis replanifie tous les rappels du portefeuille.
  Future<void> sync() async {
    // Les deux flux peuvent se declencher en meme temps : on serialise.
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
    } catch (e) {
      debugPrint('WalletReminderService: $e');
    } finally {
      _running = false;
    }
  }

  Future<void> _syncOnce() async {
    final documents = _ref.read(householdDocumentsProvider).value;
    final entries = _ref.read(healthEntriesProvider).value;
    if (documents == null || entries == null) return;
    final members = _ref.read(familyMembersProvider).value ?? [];

    final notifications = _ref.read(notificationServiceProvider);
    await notifications.initialize();

    final pending = await notifications.getPendingNotifications();
    for (final p in pending) {
      if (p.id >= NotificationIds.walletFirst && p.id <= NotificationIds.walletLast) {
        await notifications.cancelNotification(p.id);
      }
    }

    final planned = planWalletReminders(
      now: DateTime.now(),
      documents: documents,
      healthEntries: entries,
      members: members,
      max: NotificationIds.walletLast - NotificationIds.walletFirst + 1,
    );

    var id = NotificationIds.walletFirst;
    for (final reminder in planned) {
      await notifications.scheduleNotification(
        id: id++,
        title: reminder.title,
        body: reminder.body,
        scheduledTime: reminder.when,
        payload: 'wallet',
        exact: false,
      );
    }
    debugPrint('WalletReminderService: ${planned.length} rappel(s) planifiÃ©(s)');
  }
}
