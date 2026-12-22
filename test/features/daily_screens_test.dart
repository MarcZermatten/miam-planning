import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/providers/theme_provider.dart';
import 'package:popote/core/services/meal_reminder_service.dart';
import 'package:popote/core/theme/app_theme.dart';
import 'package:popote/features/agenda/data/agenda_reminder_service.dart';
import 'package:popote/features/agenda/data/agenda_repository.dart';
import 'package:popote/features/agenda/data/phone_calendar.dart';
import 'package:popote/features/agenda/domain/agenda_entry.dart';
import 'package:popote/features/agenda/domain/family_event.dart';
import 'package:popote/features/agenda/presentation/agenda_screen.dart';
import 'package:popote/features/auth/data/auth_repository.dart';
import 'package:popote/features/dishes/data/dish_repository.dart';
import 'package:popote/features/dishes/domain/dish.dart';
import 'package:popote/features/family/data/family_repository.dart';
import 'package:popote/features/family/domain/family.dart' as fam;
import 'package:popote/features/family/domain/family_member.dart';
import 'package:popote/features/family/presentation/screens/sitter_sheet_screen.dart';
import 'package:popote/features/meal_plan/data/meal_plan_repository.dart';
import 'package:popote/features/meal_plan/data/meal_statistics_provider.dart';
import 'package:popote/features/meal_plan/domain/meal_plan.dart';
import 'package:popote/features/meal_plan/domain/meal_statistics.dart';
import 'package:popote/features/meal_plan/presentation/screens/home_screen.dart';
import 'package:popote/features/meal_plan/presentation/screens/weekly_planner_screen.dart';
import 'package:popote/features/pantry/data/pantry_repository.dart';
import 'package:popote/features/pantry/domain/pantry_item.dart';
import 'package:popote/features/pantry/presentation/pantry_screen.dart';
import 'package:popote/features/recipes/data/recipe_repository.dart';
import 'package:popote/features/recipes/domain/recipe.dart';
import 'package:popote/features/recipes/presentation/screens/recipe_detail_screen.dart';
import 'package:popote/features/recipes/presentation/screens/recipes_screen.dart';
import 'package:popote/features/shopping/data/shopping_repository.dart';
import 'package:popote/features/shopping/domain/meal_shopping.dart';
import 'package:popote/features/shopping/domain/shopping_item.dart';
import 'package:popote/features/shopping/presentation/shopping_list_screen.dart';
import 'package:popote/features/meal_plan/presentation/screens/meal_ideas_screen.dart';
import 'package:popote/features/shopping/data/recurring_repository.dart';
import 'package:popote/features/shopping/domain/recurring_item.dart';
import 'package:popote/features/shopping/presentation/recurring_items_screen.dart';
import 'package:popote/features/tasks/data/task_repository.dart';
import 'package:popote/features/tasks/domain/household_task.dart';
import 'package:popote/features/tasks/presentation/tasks_screen.dart';
import 'package:popote/features/wallet/data/wallet_reminder_service.dart';
import 'package:popote/features/wallet/data/wallet_repository.dart';
import 'package:popote/features/wine/data/wine_repository.dart';
import 'package:popote/features/wine/domain/wine_bottle.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tests des ecrans du quotidien (stock, courses, recettes, accueil) avec des
/// donnees factices. POPOTE_CAPTURES=dossier enregistre chaque ecran en PNG.

final _rootKey = GlobalKey();

/// Repository factice : retient le nom des methodes appelees et leurs arguments
class _Recorder {
  final calls = <String, Invocation>{};
  Future<void> record(Invocation i) {
    calls[i.memberName.toString().split('"')[1]] = i;
    return Future<void>.value();
  }

  Object? positional(String method, int index) =>
      calls[method]!.positionalArguments[index];

  Object? named(String method, String argument) =>
      calls[method]!.namedArguments[Symbol(argument)];
}

class _FakePantry extends _Recorder implements PantryRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

class _FakeWine extends _Recorder implements WineRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

class _FakeAgenda extends _Recorder implements AgendaRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

class _FakePlans extends _Recorder implements MealPlanRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

class _FakeRecurring extends _Recorder implements RecurringRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

class _FakeTasks extends _Recorder implements TaskRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

class _FakeShopping extends _Recorder implements ShoppingRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => record(invocation);
}

final _today = DateTime.now();
DateTime _inDays(int days) => DateTime(_today.year, _today.month, _today.day + days);

PantryItem _item(String name, String? category,
        {double? qty, String? unit, int? expires, bool staple = false}) =>
    PantryItem(
      id: name,
      name: name,
      category: category,
      quantity: qty,
      unit: unit,
      isStaple: staple,
      expiresAt: expires == null ? null : _inDays(expires),
      addedAt: _inDays(-2),
    );

final _pantry = [
  _item('Yaourt nature', 'dairy', qty: 4, expires: 0),
  _item('Tomates', 'vegetables', qty: 6, expires: 2),
  _item('Épinards', 'vegetables', qty: 300, unit: 'g', expires: -60),
  _item('Farine', 'grains', qty: 1, unit: 'kg', staple: true),
  _item('Beurre', 'dairy', qty: 250, unit: 'g', expires: 20),
];

Dish _dish(String name, int portions, int days, [MealType? type]) => Dish(
      id: name,
      name: name,
      mealType: type,
      createdAt: _today,
      createdBy: 'u1',
      isFrozen: true,
      frozenPortions: portions,
      frozenAt: _today.subtract(Duration(days: days, minutes: 5)),
    );

final _dishes = [
  _dish('Soupe de courge', 2, 1, MealType.entree),
  _dish('Lasagnes', 4, 40, MealType.plat),
  _dish('Émincé zurichois', 3, 0),
];

final _wines = [
  WineBottle(id: 'w1', name: 'Yvorne', type: WineType.white, year: 2024, quantity: 3, addedAt: _inDays(-1)),
  WineBottle(
      id: 'w2',
      name: 'Dézaley',
      type: WineType.white,
      grape: 'Chasselas',
      year: 2022,
      addedAt: _inDays(-9),
      consumeBefore: _inDays(-40),
      rating: 4),
  WineBottle(id: 'w3', name: 'Cornalin', type: WineType.red, year: 2021, quantity: 2, addedAt: _inDays(-5)),
];

final _shopping = [
  ShoppingItem(id: 's1', name: 'Pâtes', category: ShoppingCategory.epicerie, quantity: 1.5, unit: 'kg', addedAt: _today),
  ShoppingItem(id: 's2', name: 'Lait', category: ShoppingCategory.produitsFrais, addedAt: _today),
];

final _members = [
  FamilyMember(id: 'p1', odauyX6H2Z: 'u1', name: 'Marc', role: FamilyRole.admin, joinedAt: DateTime(2025)),
  FamilyMember(
      id: 'k1',
      odauyX6H2Z: '',
      name: 'Zoé',
      role: FamilyRole.child,
      isKid: true,
      joinedAt: DateTime(2025, 1, 2),
      birthDate: DateTime(_today.year - 5, _today.month, _today.day + 3)),
];

final _events = [
  FamilyEvent(
    id: 'e1',
    title: 'Piscine',
    start: DateTime(_today.year, _today.month, _today.day, 16, 30),
    end: DateTime(_today.year, _today.month, _today.day, 17, 30),
    memberIds: const ['k1'],
    place: 'Piscine de Nyon',
    repeat: EventRepeat.weekly,
    createdAt: _today,
  ),
];

final _tasks = [
  HouseholdTask(id: 't1', title: 'Filtre de la hotte', dueDate: _inDays(-4), repeatEvery: 3, repeatUnit: TaskUnit.months, memberId: 'p1', createdAt: _today),
  HouseholdTask(id: 't2', title: 'Changer les draps', dueDate: _inDays(1), repeatEvery: 2, createdAt: _today),
  HouseholdTask(id: 't3', title: 'Appeler le garage', createdAt: _today),
  HouseholdTask(id: 't4', title: 'Déclaration cantine', doneAt: _inDays(-1), createdAt: _today),
];

/// Retour du magasin
final _bought = [
  ShoppingItem(id: 'b1', name: 'Tomates', category: ShoppingCategory.fruitsLegumes, quantity: 4, isChecked: true, addedAt: _today),
  ShoppingItem(id: 'b2', name: 'Farine', category: ShoppingCategory.epicerie, quantity: 500, unit: 'g', isChecked: true, addedAt: _today),
  ShoppingItem(id: 'b3', name: 'Savon', category: ShoppingCategory.hygiene, isChecked: true, addedAt: _today),
];

final _gratin = Recipe(
  id: 'g1',
  title: 'Gratin de la semaine',
  createdAt: _today,
  createdBy: 'u1',
  ingredients: [
    Ingredient(name: 'Pommes de terre', amount: 1, unit: 'kg'),
    Ingredient(name: 'crème', amount: 2, unit: 'dl'),
    Ingredient(name: 'beurre', amount: 50, unit: 'g'),
    Ingredient(name: 'tomate cerise', amount: 12),
    Ingredient(name: 'sel', isPantryStaple: true),
  ],
);

Recipe _recipe(String id, String title, int minutes) => Recipe(
    id: id, title: title, prepTime: minutes, createdAt: _today, createdBy: 'u1');

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.view(File('$dir/$name').readAsBytesSync().buffer);
  if (!File('$dir/roboto-regular.ttf').existsSync()) return;
  final roboto = FontLoader('Roboto')
    ..addFont(read('roboto-regular.ttf'))
    ..addFont(read('roboto-medium.ttf'))
    ..addFont(read('roboto-bold.ttf'));
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf'));
  await icons.load();
}

Future<void> _capture(WidgetTester tester, String name) async {
  final dir = Platform.environment['POPOTE_CAPTURES'];
  if (dir == null || dir.isEmpty) return;
  // Ombres reelles le temps de la capture (desactivees par defaut en test)
  debugDisableShadows = false;
  tester.binding.reassembleApplication();
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_rootKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  debugDisableShadows = true;
  tester.binding.reassembleApplication();
  await tester.pump();
}


class _Fakes {
  final pantry = _FakePantry();
  final wine = _FakeWine();
  final shopping = _FakeShopping();
  final agenda = _FakeAgenda();
  final tasks = _FakeTasks();
  final recurring = _FakeRecurring();
  final plans = _FakePlans();
}

Future<_Fakes> _pump(WidgetTester tester, Widget home,
    {bool dark = false,
    Map<String, Object> prefs = const {},
    List<ShoppingItem>? shopping}) async {
  tester.view.physicalSize = const Size(412 * 2, 880 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({'current_family_id': 'f1', ...prefs});
  final fakes = _Fakes();
  final sharedPreferences = await SharedPreferences.getInstance();
  final monday = MealPlan.getWeekStart(_today);
  final plan = MealPlan(id: 'p', weekId: 'x', weekStart: monday, createdAt: monday).setMeal(
    _today,
    'dinner',
    MealAssignment(dishes: [
      DishAssignment(dishId: 'quick_1', dishName: 'Omelette'),
      DishAssignment(dishId: 'quick_2', dishName: 'Salade verte'),
    ], accompaniment: 'Pain'),
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        currentUserProvider.overrideWithValue(null),
        pantryRepositoryProvider.overrideWithValue(fakes.pantry),
        wineRepositoryProvider.overrideWithValue(fakes.wine),
        shoppingRepositoryProvider.overrideWithValue(fakes.shopping),
        pantryItemsProvider.overrideWith((ref) => Stream.value(_pantry)),
        frozenDishesProvider.overrideWith((ref) => Stream.value(_dishes)),
        wineBottlesProvider.overrideWith((ref) => Stream.value(_wines)),
        shoppingItemsProvider.overrideWith((ref) => Stream.value(shopping ?? _shopping)),
        shoppingHistoryProvider
            .overrideWith((ref) => Stream.value(['Café', 'Pâtes', 'Décafeiné'])),
        currentFamilyProvider.overrideWith((ref) => Stream.value(fam.Family(
              id: 'f1',
              name: 'Famille',
              createdBy: 'u1',
              createdAt: _today,
              settings: fam.FamilySettings(wasteSector: 'south'),
            ))),
        familyMembersProvider.overrideWith((ref) => Stream.value(_members)),
        agendaRepositoryProvider.overrideWithValue(fakes.agenda),
        taskRepositoryProvider.overrideWithValue(fakes.tasks),
        familyEventsProvider.overrideWith((ref) => Stream.value(_events)),
        householdTasksProvider.overrideWith((ref) => Stream.value(_tasks)),
        phoneEventsProvider.overrideWith((ref) async => [
              PhoneEvent(
                id: 'g1',
                title: 'Dentiste',
                start: DateTime(_today.year, _today.month, _today.day + 1, 8, 15),
                end: DateTime(_today.year, _today.month, _today.day + 1, 9),
                allDay: false,
              ),
            ]),
        agendaReminderBootstrapProvider.overrideWith((ref) {}),
        recurringBootstrapProvider.overrideWith((ref) {}),
        mealPlanRepositoryProvider.overrideWithValue(fakes.plans),
        upcomingMealPlansProvider.overrideWith((ref) => Stream.value(const [])),
        recurringRepositoryProvider.overrideWithValue(fakes.recurring),
        recurringItemsProvider.overrideWith((ref) => Stream.value([
              RecurringItem(id: 'r1', name: 'Lait', quantity: 2, unit: 'l', everyWeeks: 1, nextDate: _inDays(3)),
            ])),
        familyRecipesProvider.overrideWith((ref) => Stream.value(
            [_recipe('r1', 'Croûte au fromage', 15), _recipe('r2', 'Papet vaudois', 90), _gratin])),
        reminderBootstrapProvider.overrideWith((ref) {}),
        walletReminderBootstrapProvider.overrideWith((ref) {}),
        householdDocumentsProvider.overrideWith((ref) => Stream.value(const [])),
        healthEntriesProvider.overrideWith((ref) => Stream.value(const [])),
        weekMealPlanProvider.overrideWith((ref, week) => Stream.value(plan)),
        currentMealPlanProvider.overrideWith((ref) => Stream.value(plan.setMeal(
              _today,
              'lunch',
              MealAssignment(dishes: [
                DishAssignment(dishId: 'g1', dishName: 'Gratin', recipeId: 'g1'),
              ]),
            ))),
        recipeProvider.overrideWith((ref, id) => Stream.value(_gratin)),
        mealStatisticsStreamProvider.overrideWith((ref) => Stream.value(MealStatistics(
              topDishes: [DishUsage(dishId: 'a', dishName: 'Omelette', usageCount: 5)],
              daysSinceLastCooked: const {'zzz': 33},
              dishNames: const {'zzz': 'Papet vaudois'},
              mealsPlannedThisWeek: 9,
            ))),
      ],
      child: RepaintBoundary(
        key: _rootKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          locale: const Locale('fr', 'CH'),
          supportedLocales: const [Locale('fr', 'CH'), Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: home,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fakes;
}

/// Verifie l'ordre vertical des textes a l'ecran
void _expectOrder(WidgetTester tester, List<String> names) {
  final tops = [for (final n in names) tester.getTopLeft(find.text(n)).dy];
  expect(tops, [...tops]..sort(), reason: 'ordre attendu : $names');
}

Future<void> _sortBy(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Trier'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('frigo : alphabetique par defaut, puis autre tri memorise', (tester) async {
    await _pump(tester, const PantryScreen());
    _expectOrder(tester, ['Beurre', 'Épinards', 'Farine', 'Tomates']);
    await _capture(tester, '20-frigo-alpha');

    await tester.tap(find.byTooltip('Trier'));
    await tester.pumpAndSettle();
    await _capture(tester, '21-frigo-menu-tri');
    await tester.tap(find.text('Péremption proche'));
    await tester.pumpAndSettle();
    _expectOrder(tester, ['Épinards', 'Yaourt nature', 'Tomates', 'Beurre']);
    expect(find.text("Expire aujourd'hui"), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('sort_pantry'), 'expiry');

    await _sortBy(tester, 'Par catégorie');
    expect(find.textContaining('Légumes'), findsOneWidget);
    await _capture(tester, '22-frigo-categories');
  });

  testWidgets('frigo : le tri memorise est repris', (tester) async {
    await _pump(tester, const PantryScreen(), prefs: {'sort_pantry': 'expiry'});
    _expectOrder(tester, ['Épinards', 'Yaourt nature', 'Tomates', 'Beurre']);
  });

  testWidgets('frigo : recherche sans accent, suppression annulable', (tester) async {
    final fakes = await _pump(tester, const PantryScreen());
    await tester.enterText(find.byType(TextField).first, 'epin');
    await tester.pumpAndSettle();
    expect(find.text('Épinards'), findsOneWidget);
    expect(find.text('Tomates'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.drag(find.text('Beurre'), const Offset(-500, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(fakes.pantry.calls.keys, contains('removeItem'));
    expect(find.text('Beurre supprimé'), findsOneWidget);
    tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
    expect(fakes.pantry.calls.keys, contains('restoreItem'));
    // La liste factice ne change pas : on demonte avant le prochain rendu
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('frigo : calendrier ouvrable sur un produit perime depuis 60 jours', (tester) async {
    await _pump(tester, const PantryScreen());
    await tester.tap(find.text('Épinards'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Périme le'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });

  testWidgets('congelateur : tris', (tester) async {
    await _pump(tester, const PantryScreen());
    await tester.tap(find.textContaining('Congélo'));
    await tester.pumpAndSettle();
    _expectOrder(tester, ['Émincé zurichois', 'Lasagnes', 'Soupe de courge']);
    await _capture(tester, '23-congelo');
    await _sortBy(tester, 'Congelé depuis longtemps');
    _expectOrder(tester, ['Lasagnes', 'Soupe de courge', 'Émincé zurichois']);
    await _sortBy(tester, 'Nombre de portions');
    _expectOrder(tester, ['Lasagnes', 'Émincé zurichois', 'Soupe de courge']);
  });

  testWidgets('vins : tri, modification, derniere bouteille confirmee', (tester) async {
    final fakes = await _pump(tester, const PantryScreen());
    await tester.tap(find.textContaining('Vin ('));
    await tester.pumpAndSettle();
    _expectOrder(tester, ['Cornalin', 'Dézaley', 'Yvorne']);
    await tester.tap(find.text('Rouge').first);
    await tester.pumpAndSettle();
    expect(find.text('Yvorne'), findsNothing);
    await _capture(tester, '24-vins-rouge');
    await tester.tap(find.text('Tous'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.remove_circle_outline).at(1));
    await tester.pumpAndSettle();
    expect(find.text('Dernière bouteille'), findsOneWidget);
    expect(fakes.wine.calls, isEmpty);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dézaley'));
    await tester.pumpAndSettle();
    expect(find.text('Modifier la bouteille'), findsOneWidget);
    await _capture(tester, '25-vin-edition');
    await tester.enterText(find.widgetWithText(TextField, 'Dézaley'), 'Dézaley Grand Cru');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(fakes.wine.named('updateWineBottle', 'name'), 'Dézaley Grand Cru');
    expect(fakes.wine.named('updateWineBottle', 'rating'), 4);
  });

  testWidgets('courses : renommer enregistre nom, rayon et virgule', (tester) async {
    final fakes = await _pump(tester, const ShoppingListScreen());
    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pumpAndSettle();
    _expectOrder(tester, ['Café', 'Décafeiné']);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await tester.drag(find.text('Pâtes (1.5 kg)'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    await _capture(tester, '26-courses-modifier');
    await tester.enterText(find.widgetWithText(TextField, 'Pâtes'), 'Thé noir');
    await tester.enterText(find.widgetWithText(TextField, '1.5'), '2,5');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(fakes.shopping.named('updateItem', 'name'), 'Thé noir');
    expect(fakes.shopping.named('updateItem', 'category'), ShoppingCategory.boissons);
    expect(fakes.shopping.named('updateItem', 'quantity'), 2.5);
  });

  testWidgets('recettes : le filtre Rapide se desactive', (tester) async {
    await _pump(tester, const RecipesScreen());
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Rapide (<'));
    await tester.pumpAndSettle();
    expect(find.text('Papet vaudois'), findsNothing);
    await tester.tap(find.textContaining('Rapide (<'));
    await tester.pumpAndSettle();
    expect(find.text('Papet vaudois'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sushi');
    await tester.pumpAndSettle();
    expect(find.text('Aucune recette avec ces filtres'), findsOneWidget);
  });

  testWidgets('planning vers courses : seulement ce qui manque', (tester) async {
    final fakes = await _pump(tester, const WeeklyPlannerScreen());
    await tester.tap(find.byTooltip('Ajouter aux courses'));
    await tester.pumpAndSettle();
    expect(find.text('Sans liste d\'ingrédients : Omelette, Salade verte.'), findsOneWidget);
    await _capture(tester, '30-planning-courses');
    await tester.tap(find.text('Ajouter 4 articles'));
    await tester.pumpAndSettle();
    final needs = fakes.shopping.named('addNeeds', 'needs') as List<ShoppingNeed>;
    expect(needs.map((n) => n.name), ['Crème', 'Pain', 'Pommes de terre', 'Tomate cerise']);
    expect(find.text('4 articles ajoutés aux courses'), findsOneWidget);
  });

  testWidgets('recette vers courses, en sombre', (tester) async {
    await _pump(tester, const RecipeDetailScreen(recipeId: 'g1'), dark: true);
    await tester.ensureVisible(find.text('Ajouter aux courses'));
    await _capture(tester, '31-recette');
    await tester.tap(find.text('Ajouter aux courses'));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter 3 articles'), findsOneWidget);
    await _capture(tester, '32-recette-courses-sombre');
  });

  testWidgets('ranger les achats au stock', (tester) async {
    final fakes = await _pump(tester, const ShoppingListScreen(), shopping: _bought);
    await _capture(tester, '33-courses-cochees');
    await tester.tap(find.text('Ranger les achats au stock'));
    await tester.pumpAndSettle();
    await _capture(tester, '34-ranger');
    await tester.tap(find.text('Mettre 2 articles au stock'));
    await tester.pumpAndSettle();
    final stored = fakes.shopping.named('moveToPantry', 'pantryItems') as List<PantryItem>;
    expect(stored.map((p) => p.name), ['Tomates', 'Farine']);
    expect(stored.last.id, 'Farine', reason: 'complete le produit existant');
    expect(stored.last.quantity, 1.5);
    expect(fakes.shopping.named('moveToPantry', 'removedIds'), ['b1', 'b2', 'b3']);
  });

  testWidgets('courses sans article coche : pas de bouton Ranger', (tester) async {
    await _pump(tester, const ShoppingListScreen());
    expect(find.text('Ranger les achats au stock'), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('agenda ${dark ? 'sombre' : 'clair'}', (tester) async {
      await _pump(tester, const AgendaScreen(), dark: dark);
      expect(find.text('Piscine'), findsWidgets);
      expect(find.text('Dentiste'), findsOneWidget);
      await _capture(tester, dark ? '41-agenda-sombre' : '40-agenda');
    });
  }

  testWidgets('agenda : creer un evenement, retirer un jour d une serie', (tester) async {
    final fakes = await _pump(tester, const AgendaScreen());
    await tester.tap(find.byTooltip('Nouvel événement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Titre'), 'Pédiatre');
    await tester.tap(find.text('Zoé'));
    await tester.pumpAndSettle();
    await _capture(tester, '42-evenement');
    await tester.scrollUntilVisible(find.text('Enregistrer'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final saved = fakes.agenda.positional('save', 1) as FamilyEvent;
    expect((saved.title, saved.memberIds.join(), saved.reminderMinutes), ('Pédiatre', 'k1', 60));

    await tester.tap(find.text('Piscine').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Seulement'));
    await tester.pumpAndSettle();
    expect((fakes.agenda.positional('save', 1) as FamilyEvent).skipped, [_inDays(0)]);
  });

  for (final dark in [false, true]) {
    testWidgets('idees de repas ${dark ? 'sombre' : 'clair'}', (tester) async {
      final fakes = await _pump(tester, const MealIdeasScreen(), dark: dark);
      await _capture(tester, dark ? '47-idees-sombre' : '46-idees');
      await tester.tap(find.byTooltip('Planifier').first);
      await tester.pumpAndSettle();
      if (!dark) await _capture(tester, '48-idees-repas');
      await tester.tap(find.textContaining('Demain, souper'));
      await tester.pumpAndSettle();
      expect(fakes.plans.named('addDish', 'mealType'), 'dinner');
      expect(fakes.plans.named('addDish', 'date'), _inDays(1));
      await tester.tap(find.text('Courses'));
      await tester.pumpAndSettle();
      expect(find.text('Ajouter aux courses'), findsOneWidget);
    });
  }

  testWidgets('fiche baby-sitter', (tester) async {
    await _pump(tester, const SitterSheetScreen());
    await tester.enterText(find.byType(TextField), 'Marc : 079 000 00 00');
    await tester.pumpAndSettle();
    expect(find.textContaining('ZOÉ, '), findsOneWidget);
    await _capture(tester, '50-babysitter');
  });

  testWidgets('articles recurrents', (tester) async {
    final fakes = await _pump(tester, const RecurringItemsScreen());
    await tester.tap(find.text('Lait (2 l)'));
    await tester.pumpAndSettle();
    await _capture(tester, '49-recurrent');
    await tester.enterText(find.widgetWithText(TextField, 'Quantité'), '1,5');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect((fakes.recurring.positional('save', 1) as RecurringItem).quantity, 1.5);
  });

  testWidgets('agenda : reglages', (tester) async {
    await _pump(tester, const AgendaScreen());
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await _capture(tester, '43-agenda-reglages');
    expect(find.text('Choisir mes agendas'), findsOneWidget);
  });

  testWidgets('taches : groupes, faire, annuler, creer', (tester) async {
    final fakes = await _pump(tester, const TasksScreen());
    _expectOrder(tester, ['En retard', 'Filtre de la hotte', 'Dans les 7 jours', 'Sans date', 'Terminées']);
    await _capture(tester, '44-taches');
    await tester.tap(find.byTooltip('Marquer comme fait').first);
    await tester.pumpAndSettle();
    final done = fakes.tasks.positional('save', 1) as HouseholdTask;
    expect(done.dueDate!.isAfter(_inDays(80)), isTrue);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect((fakes.tasks.positional('save', 1) as HouseholdTask).dueDate, _inDays(-4));

    await tester.tap(find.byTooltip('Nouvelle tâche'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Tâche'), 'Pneus');
    await tester.tap(find.text('Revient régulièrement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Tous les'), '6');
    await _capture(tester, '45-tache');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect((fakes.tasks.positional('save', 1) as HouseholdTask).repeatEvery, 6);
  });

  for (final dark in [false, true]) {
    testWidgets('accueil ${dark ? 'sombre' : 'clair'} : repas complet du jour', (tester) async {
      await _pump(tester, const HomeScreen(), dark: dark);
      expect(find.text('Omelette + Salade verte + Pain'), findsOneWidget);
      expect(find.text('Ça fait 33 jours sans Papet vaudois'), findsOneWidget);
      await _capture(tester, dark ? '28-accueil-sombre' : '27-accueil');
    });
  }
}
