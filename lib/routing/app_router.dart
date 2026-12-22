import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import '../features/meal_plan/presentation/screens/home_screen.dart';
import '../features/recipes/presentation/screens/recipes_screen.dart';
import '../features/recipes/presentation/screens/recipe_detail_screen.dart';
import '../features/recipes/presentation/screens/add_recipe_screen.dart';
import '../features/recipes/presentation/screens/recipe_search_screen.dart';
import '../features/recipes/presentation/screens/edit_recipe_screen.dart';
import '../features/meal_plan/presentation/screens/weekly_planner_screen.dart';
import '../features/pantry/presentation/pantry_screen.dart';
import '../features/shopping/presentation/shopping_list_screen.dart';
import '../features/family/presentation/screens/family_settings_screen.dart';
import '../features/family/presentation/screens/family_setup_screen.dart';
import '../core/providers/launch_route_provider.dart';
import '../features/agenda/presentation/agenda_screen.dart';
import '../features/home_widgets/home_widgets_service.dart';
import '../features/meal_plan/presentation/screens/meal_ideas_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import '../features/wallet/presentation/screens/wallet_screen.dart';

/// Route names
class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const familySetup = '/family-setup';
  static const home = '/home';
  static const recipes = '/recipes';
  static const recipeDetail = '/recipes/:id';
  static const editRecipe = '/recipes/:id/edit';
  static const addRecipe = '/recipes/add';
  static const searchRecipes = '/recipes/search';
  static const weeklyPlanner = '/planner';
  static const pantry = '/pantry';
  static const shopping = '/shopping';
  static const familySettings = '/family';
  static const wallet = '/wallet';
  static const agenda = '/agenda';
  static const tasks = '/tasks';
  static const mealIdeas = '/ideas';
}

/// App router configuration
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: true,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.familySetup,
        builder: (context, state) => const FamilySetupScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: AppRoutes.recipes,
            builder: (context, state) => const RecipesScreen(),
          ),
          GoRoute(
            path: AppRoutes.weeklyPlanner,
            builder: (context, state) => const WeeklyPlannerScreen(),
          ),
          GoRoute(
            path: AppRoutes.pantry,
            builder: (context, state) => const PantryScreen(),
          ),
          GoRoute(
            path: AppRoutes.shopping,
            builder: (context, state) => const ShoppingListScreen(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.addRecipe,
        builder: (context, state) {
          final initialUrl = state.uri.queryParameters['url'];
          return AddRecipeScreen(initialUrl: initialUrl);
        },
      ),
      GoRoute(
        path: AppRoutes.searchRecipes,
        builder: (context, state) => const RecipeSearchScreen(),
      ),
      GoRoute(
        path: AppRoutes.recipeDetail,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return RecipeDetailScreen(recipeId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.editRecipe,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return EditRecipeScreen(recipeId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.familySettings,
        builder: (context, state) => const FamilySettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.agenda,
        builder: (context, state) => const AgendaScreen(),
      ),
      GoRoute(
        path: AppRoutes.mealIdeas,
        builder: (context, state) => const MealIdeasScreen(),
      ),
      GoRoute(
        path: AppRoutes.tasks,
        builder: (context, state) => const TasksScreen(),
      ),
      GoRoute(
        path: AppRoutes.wallet,
        builder: (context, state) {
          final tab = int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return WalletScreen(initialTab: tab);
        },
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Page non trouvée: ${state.uri}'),
      ),
    ),
  );
});

/// Main shell with bottom navigation and swipe support
class MainShell extends ConsumerStatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late PageController _pageController;
  int _currentIndex = 0;

  static const _routes = [
    AppRoutes.home,
    AppRoutes.recipes,
    AppRoutes.weeklyPlanner,
    AppRoutes.pantry,
    AppRoutes.shopping,
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newIndex = _calculateSelectedIndex(context);
    if (newIndex != _currentIndex) {
      _currentIndex = newIndex;
      // Sync page controller with navigation
      if (_pageController.hasClients && _pageController.page?.round() != newIndex) {
        _pageController.jumpToPage(newIndex);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(homeWidgetsBootstrapProvider);
    ref.watch(launchRouteBootstrapProvider);
    final requested = ref.watch(launchRouteProvider);
    if (requested != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(launchRouteProvider) == null) return;
        ref.read(launchRouteProvider.notifier).state = null;
        if (_routes.contains(requested)) {
          context.go(requested);
        } else {
          context.push(requested);
        }
      });
    }

    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          if (index != _currentIndex) {
            setState(() => _currentIndex = index);
            context.go(_routes[index]);
          }
        },
        children: const [
          HomeScreen(),
          RecipesScreen(),
          WeeklyPlannerScreen(),
          PantryScreen(),
          ShoppingListScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          _pageController.animateToPage(
            index,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
          context.go(_routes[index]);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Recettes',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Planning',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'Stock',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Courses',
          ),
        ],
      ),
    );
  }

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.toString();
    if (location.startsWith(AppRoutes.home)) return 0;
    if (location.startsWith(AppRoutes.recipes)) return 1;
    if (location.startsWith(AppRoutes.weeklyPlanner)) return 2;
    if (location.startsWith(AppRoutes.pantry)) return 3;
    if (location.startsWith(AppRoutes.shopping)) return 4;
    return 0;
  }
}
