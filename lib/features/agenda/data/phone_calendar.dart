import 'dart:io';
import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/utils/dates.dart';
import '../domain/agenda_entry.dart';

/// Lecture seule des agendas du telephone. Rien n'est envoye ni partage :
/// ces rendez-vous restent sur l'appareil.
class PhoneCalendar {
  bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<bool> hasPermission() async =>
      isSupported &&
      await DeviceCalendar.instance.hasPermissions() ==
          CalendarPermissionStatus.granted;

  Future<bool> requestPermission() async =>
      isSupported &&
      await DeviceCalendar.instance.requestPermissions() ==
          CalendarPermissionStatus.granted;

  Future<List<({String id, String name, String? account})>> calendars() async {
    final list = await DeviceCalendar.instance.listCalendars();
    return [for (final c in list) (id: c.id, name: c.name, account: c.accountName)];
  }

  Future<List<PhoneEvent>> events(
      DateTime from, DateTime to, Set<String> calendarIds) async {
    if (calendarIds.isEmpty || !await hasPermission()) return const [];
    final events = await DeviceCalendar.instance
        .listEvents(from, to, calendarIds: calendarIds.toList());
    return [
      for (final e in events)
        if (e.status != EventStatus.canceled)
          PhoneEvent(
            id: e.instanceId,
            title: e.title.isEmpty ? '(sans titre)' : e.title,
            start: e.startDate,
            end: lastMoment(e.startDate, e.endDate),
            allDay: e.isAllDay,
            place: (e.location?.isEmpty ?? true) ? null : e.location,
            colorValue: e.color?.toARGB32(),
          ),
    ];
  }

  /// Une fin a minuit appartient au jour precedent
  @visibleForTesting
  static DateTime lastMoment(DateTime start, DateTime end) =>
      end.isAfter(start) && end.hour == 0 && end.minute == 0
          ? end.subtract(const Duration(minutes: 1))
          : end;
}

final phoneCalendarProvider = Provider<PhoneCalendar>((ref) => PhoneCalendar());

/// Agendas choisis sur ce telephone
class SelectedCalendars extends StateNotifier<Set<String>> {
  final SharedPreferences _prefs;
  static const _key = 'phone_calendars';

  SelectedCalendars(this._prefs)
      : super((_prefs.getStringList(_key) ?? const []).toSet());

  void toggle(String id, bool selected) {
    state = selected ? {...state, id} : ({...state}..remove(id));
    _prefs.setStringList(_key, state.toList());
  }
}

final selectedCalendarsProvider =
    StateNotifierProvider<SelectedCalendars, Set<String>>(
        (ref) => SelectedCalendars(ref.watch(sharedPreferencesProvider)));

/// Rendez-vous du telephone, du mois passe a dans un an
final phoneEventsProvider = FutureProvider<List<PhoneEvent>>((ref) async {
  final ids = ref.watch(selectedCalendarsProvider);
  if (ids.isEmpty) return const [];
  final today = dayOf(DateTime.now());
  return ref
      .watch(phoneCalendarProvider)
      .events(addDays(today, -40), addDays(today, 400), ids);
});
