import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import '../../core/providers/launch_route_provider.dart';
import '../../core/services/notification_service.dart';
import '../agenda/data/agenda_repository.dart';
import '../meal_plan/data/meal_plan_repository.dart';
import '../shopping/data/shopping_repository.dart';
import 'widget_content.dart';

bool get _supported => !kIsWeb && Platform.isAndroid;

Future<void> _send(String widget, Map<String, String> data) async {
  try {
    for (final MapEntry(:key, :value) in data.entries) {
      await HomeWidget.saveWidgetData<String>(key, value);
    }
    await HomeWidget.updateWidget(androidName: widget);
  } catch (e) {
    debugPrint('Widget $widget : $e');
  }
}

/// Tient les widgets a jour tant que l'application est ouverte
final homeWidgetsBootstrapProvider = Provider<void>((ref) {
  if (!_supported) return;
  ref.watch(_todayWidgetProvider);
  ref.watch(_shoppingWidgetProvider);
});

final _todayWidgetProvider = Provider<void>((ref) {
  final plans = ref.watch(upcomingMealPlansProvider).value;
  final sources = ref.watch(agendaSourcesProvider);
  if (plans == null) return;
  // Les sources arrivent l'une apres l'autre : un seul envoi a la fin
  final timer = Timer(const Duration(milliseconds: 800), () {
    _send('TodayWidget', {
      'today': todayWidgetJson(sources: sources, plans: plans, now: DateTime.now()),
    });
  });
  ref.onDispose(timer.cancel);
});

final _shoppingWidgetProvider = Provider<void>((ref) {
  final items = ref.watch(shoppingItemsProvider).value;
  if (items == null) return;
  final text = shoppingWidgetText(items);
  _send('ShoppingWidget', {
    'shopping_title': text.title,
    'shopping_items': text.items,
  });
});

/// Ouvre le bon ecran quand on touche une notification ou un widget
final launchRouteBootstrapProvider = Provider<void>((ref) {
  void open(String? route) {
    if (route != null) ref.read(launchRouteProvider.notifier).state = route;
  }

  NotificationService.onRoute = open;
  ref.onDispose(() => NotificationService.onRoute = null);
  if (!_supported) return;

  // popote://open/agenda -> /agenda
  final clicks = HomeWidget.widgetClicked.listen((uri) => open(uri?.path));
  ref.onDispose(clicks.cancel);
  HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) => open(uri?.path));
  ref.read(notificationServiceProvider).launchRoute().then(open);
});
