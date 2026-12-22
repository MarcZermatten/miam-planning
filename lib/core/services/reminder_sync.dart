import 'package:flutter/foundation.dart';
import 'notification_service.dart';

/// Rappel a planifier sur le telephone
typedef Reminder = ({DateTime when, String title, String body});

/// Remplace d'un bloc les rappels d'une plage d'identifiants.
/// Les appels simultanes sont serialises : le dernier etat gagne.
class ReminderSync {
  final NotificationService _notifications;
  final int firstId;
  final int lastId;
  final String payload;
  bool _running = false;
  List<Reminder>? _next;

  ReminderSync(
    this._notifications, {
    required this.firstId,
    required this.lastId,
    required this.payload,
  });

  Future<void> replaceAll(List<Reminder> reminders) async {
    _next = reminders;
    if (_running) return;
    _running = true;
    try {
      await _notifications.initialize();
      while (_next != null) {
        final batch = _next!;
        _next = null;
        for (final p in await _notifications.getPendingNotifications()) {
          if (p.id >= firstId && p.id <= lastId) {
            await _notifications.cancelNotification(p.id);
          }
        }
        var id = firstId;
        for (final r in batch.take(lastId - firstId + 1)) {
          await _notifications.scheduleNotification(
            id: id++,
            title: r.title,
            body: r.body,
            scheduledTime: r.when,
            payload: payload,
            exact: false,
          );
        }
      }
    } catch (e) {
      debugPrint('ReminderSync $payload: $e');
    } finally {
      _running = false;
    }
  }
}
