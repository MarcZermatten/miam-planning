import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/ingredient_matcher.dart';
import '../../../core/utils/quantity_utils.dart';
import '../../auth/data/auth_repository.dart';
import '../../family/data/family_repository.dart';
import '../../dishes/data/dish_repository.dart';
import '../../dishes/domain/dish.dart';
import '../../recipes/data/recipe_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../../shopping/data/shopping_repository.dart';
import '../../wine/data/wine_repository.dart';
import '../../wine/domain/wine_bottle.dart';
import '../data/pantry_repository.dart';
import '../data/stock_sort_provider.dart';
import '../../../core/utils/background_write.dart';
import '../../shopping/domain/put_away.dart';
import '../../shopping/domain/shopping_item.dart';
import '../../wallet/presentation/screens/barcode_scanner_screen.dart';
import '../data/product_lookup.dart';
import '../domain/pantry_item.dart';
import '../domain/stock_sort.dart';

class PantryScreen extends ConsumerStatefulWidget {
  const PantryScreen({super.key});

  @override
  ConsumerState<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends ConsumerState<PantryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  MealType? _freezerMealTypeFilter;
  final _frigoSearchController = TextEditingController();
  String _frigoSearch = '';
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(_onTabChanged);
  }

  /// Le bouton de tri et le menu dependent de l'onglet affiche
  void _onTabChanged() {
    if (_tabController.index != _tabIndex) {
      setState(() => _tabIndex = _tabController.index);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _frigoSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pantryItems = ref.watch(pantryItemsProvider);
    final wineBottles = ref.watch(wineBottlesProvider);
    final frozenDishes = ref.watch(frozenDishesProvider);
    final frozenCount = frozenDishes.when(
      data: (dishes) => dishes.fold<int>(0, (sum, d) => sum + d.frozenPortions),
      loading: () => 0,
      error: (_, __) => 0,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            const Tab(
              icon: Icon(Icons.kitchen),
              text: 'Frigo',
            ),
            Tab(
              icon: const Icon(Icons.ac_unit),
              text: 'Congélo${frozenCount > 0 ? ' ($frozenCount)' : ''}',
            ),
            Tab(
              icon: const Icon(Icons.wine_bar),
              text: wineBottles.when(
                data: (wines) => wines.isEmpty ? 'Vin' : 'Vin (${wines.fold<int>(0, (sum, w) => sum + w.quantity)})',
                loading: () => 'Vin',
                error: (_, __) => 'Vin',
              ),
            ),
          ],
        ),
        actions: [
          _buildSortButton(),
          if (_tabIndex == 0)
            PopupMenuButton<String>(
              onSelected: (_) => _confirmClear(),
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'clear',
                  child: ListTile(
                    leading: Icon(Icons.delete_sweep, color: AppColors.error),
                    title: Text('Vider le frigo',
                        style: TextStyle(color: AppColors.error)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Tab 1: Ingredients list
          pantryItems.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Erreur: $e')),
            data: (items) => items.isEmpty
                ? _buildEmptyState()
                : _buildIngredientsList(items),
          ),
          // Tab 2: Freezer (Congelo)
          frozenDishes.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Erreur: $e')),
            data: (dishes) => dishes.isEmpty
                ? _buildEmptyFreezerState()
                : _buildFreezerList(dishes),
          ),
          // Tab 3: Wine cellar
          wineBottles.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Erreur: $e')),
            data: (wines) => wines.isEmpty
                ? _buildEmptyWineState()
                : _buildWineList(wines),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          switch (_tabController.index) {
            case 0:
              _showAddDialog();
            case 1:
              _showAddFreezerDialog();
            case 2:
              _showAddWineDialog();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildSortButton() {
    return switch (_tabIndex) {
      0 => _sortMenu(PantrySort.values, ref.watch(pantrySortProvider),
          (s) => s.label, ref.read(pantrySortProvider.notifier).select),
      1 => _sortMenu(FreezerSort.values, ref.watch(freezerSortProvider),
          (s) => s.label, ref.read(freezerSortProvider.notifier).select),
      _ => _sortMenu(WineSort.values, ref.watch(wineSortProvider),
          (s) => s.label, ref.read(wineSortProvider.notifier).select),
    };
  }

  Widget _sortMenu<T>(
    List<T> values,
    T selected,
    String Function(T) labelOf,
    ValueChanged<T> onSelected,
  ) {
    return PopupMenuButton<T>(
      icon: const Icon(Icons.sort),
      tooltip: 'Trier',
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final value in values)
          CheckedPopupMenuItem<T>(
            value: value,
            checked: value == selected,
            child: Text(labelOf(value)),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.kitchen,
            size: 64,
            color: context.colorTextHint,
          ),
          const SizedBox(height: 16),
          Text(
            'Frigo vide',
            style: TextStyle(
              fontSize: 18,
              color: context.colorTextSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ajoutez les ingrédients que vous avez',
            style: TextStyle(color: context.colorTextHint),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showQuickAddDialog,
            icon: const Icon(Icons.flash_on),
            label: const Text('Ajout rapide'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _scanProduct,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scanner un produit'),
          ),
        ],
      ),
    );
  }

  Widget _buildIngredientsList(List<PantryItem> items) {
    final query = IngredientMatcher.normalize(_frigoSearch);
    final sort = ref.watch(pantrySortProvider);
    final filtered = sortPantry(
      items.where((i) => IngredientMatcher.normalize(i.name).contains(query)),
      sort,
    );

    // Titres de section seulement pour le tri par categorie
    final rows = <Widget>[];
    if (sort == PantrySort.category) {
      final regular = filtered.where((i) => !i.isStaple).toList();
      final staples = filtered.where((i) => i.isStaple).toList();
      PantryCategory? current;
      for (final item in regular) {
        final category = item.categoryEnum ?? PantryCategory.other;
        if (category != current) {
          current = category;
          rows.add(_buildSectionHeader(
            '${category.icon} ${category.label}',
            regular
                .where((i) =>
                    (i.categoryEnum ?? PantryCategory.other) == category)
                .length,
          ));
        }
        rows.add(_buildItemCard(item));
      }
      if (staples.isNotEmpty) {
        rows.add(_buildSectionHeader('⭐ Ingrédients de base', staples.length));
        rows.addAll(staples.map(_buildItemCard));
      }
    } else {
      rows.addAll(filtered.map(_buildItemCard));
    }

    final expiringCount =
        items.where((i) => i.isExpired || i.expiresSoon).length;

    return Column(
      children: [
        // Recherche
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _frigoSearchController,
            decoration: InputDecoration(
              hintText: 'Rechercher un ingrédient...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _frigoSearch.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _frigoSearchController.clear();
                        setState(() => _frigoSearch = '');
                      },
                    )
                  : null,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onChanged: (value) => setState(() => _frigoSearch = value),
          ),
        ),
        // Bandeau peremption
        if (expiringCount > 0)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule, color: AppColors.warning, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$expiringCount ingrédient${expiringCount > 1 ? 's' : ''} à consommer rapidement',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        // Bouton ajout rapide toujours visible
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _showQuickAddDialog,
                    icon: const Icon(Icons.flash_on),
                    label: const Text('Ajout rapide'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _scanProduct,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scanner'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'Aucun ingrédient trouvé',
                    style: TextStyle(color: context.colorTextHint),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(top: 8, bottom: 80),
                  children: rows,
                ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: context.colorTextSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemCard(PantryItem item) {
    final category = item.categoryEnum ?? PantryCategory.other;
    final days = item.daysUntilExpiry;

    return Dismissible(
      key: Key(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => _removeItem(item),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: InkWell(
          onTap: () => _showEditDialog(item),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Icon
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: item.isStaple
                            ? AppColors.cream
                            : AppColors.secondary.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: item.isStaple
                            ? const Icon(Icons.star,
                                color: AppColors.warning, size: 22)
                            : Text(
                                category.icon,
                                style: const TextStyle(fontSize: 22),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Name and expiry
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          if (item.isExpired)
                            const Text(
                              'Expiré !',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else if (item.expiresSoon)
                            Text(
                              days == 0
                                  ? 'Expire aujourd\'hui'
                                  : 'Expire dans $days jour${days! > 1 ? 's' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else if (days != null)
                            Text(
                              'Expire dans $days jours',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.colorTextHint,
                              ),
                            ),
                        ],
                      ),
                    ),
                    // Quantity badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: item.quantity != null && item.quantity! > 0
                            ? AppColors.primaryMedium
                            : context.colorSurfaceVariant,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        item.quantity != null
                            ? QuantityUtils.formatQuantity(
                                item.quantity, item.unit)
                            : '—',
                        style: TextStyle(
                          color: item.quantity != null && item.quantity! > 0
                              ? Colors.white
                              : context.colorTextSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
                // Actions row
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        item.isStaple ? Icons.star : Icons.star_border,
                        color: item.isStaple
                            ? AppColors.warning
                            : context.colorTextHint,
                        size: 20,
                      ),
                      onPressed: () => _toggleStaple(item),
                      tooltip: item.isStaple
                          ? 'Retirer des basiques'
                          : 'Marquer comme basique',
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _decrementQuantity(item),
                      icon: const Icon(Icons.remove_circle_outline, size: 18),
                      label: const Text('Utiliser'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _incrementQuantity(item),
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('Ajouter'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.success,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Pas d'increment selon l'unite (50g, 1dl, 1 piece...)
  double _stepForUnit(String? unit) {
    switch (QuantityUtils.normalizeUnit(unit)) {
      case 'g':
        return 50;
      case 'kg':
        return 0.5;
      case 'ml':
        return 100;
      case 'cl':
        return 10;
      case 'dl':
        return 1;
      case 'l':
        return 0.5;
      default:
        return 1;
    }
  }

  Future<void> _incrementQuantity(PantryItem item) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    final newQuantity = (item.quantity ?? 0) + _stepForUnit(item.unit);
    await ref
        .read(pantryRepositoryProvider)
        .updateQuantity(familyId, item.id, newQuantity);
  }

  Future<void> _decrementQuantity(PantryItem item) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    // Sans quantite suivie, "Utiliser" = ingredient consomme
    if (item.quantity == null || item.quantity! <= 0) {
      _onItemExhausted(item);
      return;
    }

    final newQuantity = item.quantity! - _stepForUnit(item.unit);
    if (newQuantity <= 0) {
      await ref
          .read(pantryRepositoryProvider)
          .updateQuantity(familyId, item.id, 0);
      if (mounted) _onItemExhausted(item);
    } else {
      await ref
          .read(pantryRepositoryProvider)
          .updateQuantity(familyId, item.id, newQuantity);
    }
  }

  void _onItemExhausted(PantryItem item) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${item.name} épuisé'),
        content: const Text('Que voulez-vous faire ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Garder'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _removeItem(item);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Supprimer'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _moveToShoppingList(item);
            },
            icon: const Icon(Icons.shopping_cart, size: 18),
            label: const Text('Aux courses'),
          ),
        ],
      ),
    );
  }

  Future<void> _moveToShoppingList(PantryItem item) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    await ref.read(shoppingRepositoryProvider).addItem(
          familyId: familyId,
          name: item.name,
        );
    await ref.read(pantryRepositoryProvider).removeItem(familyId, item.id);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${item.name} ajouté à la liste de courses'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Widget _buildEmptyWineState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wine_bar,
            size: 64,
            color: context.colorTextHint,
          ),
          const SizedBox(height: 16),
          Text(
            'Cave vide',
            style: TextStyle(
              fontSize: 18,
              color: context.colorTextSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ajoutez vos bouteilles de vin',
            style: TextStyle(color: context.colorTextHint),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showAddWineDialog,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une bouteille'),
          ),
        ],
      ),
    );
  }

  // ===== FREEZER TAB =====

  Widget _buildEmptyFreezerState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.ac_unit,
            size: 64,
            color: context.colorTextHint,
          ),
          const SizedBox(height: 16),
          Text(
            'Congélateur vide',
            style: TextStyle(
              fontSize: 18,
              color: context.colorTextSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ajoutez des plats préparés que vous avez congelés',
            style: TextStyle(color: context.colorTextHint),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _showAddFreezerDialog,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter un plat'),
          ),
        ],
      ),
    );
  }

  Widget _buildFreezerList(List<Dish> dishes) {
    // Filter by MealType if selected
    final filteredDishes = sortFreezer(
      dishes.where((d) =>
          _freezerMealTypeFilter == null || d.mealType == _freezerMealTypeFilter),
      ref.watch(freezerSortProvider),
    );

    return Column(
      children: [
        // MealType filter chips
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Tous'),
                  selected: _freezerMealTypeFilter == null,
                  onSelected: (_) => setState(() => _freezerMealTypeFilter = null),
                ),
                const SizedBox(width: 8),
                ...MealType.values.map((type) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text('${type.icon} ${type.label}'),
                    selected: _freezerMealTypeFilter == type,
                    onSelected: (_) => setState(() {
                      _freezerMealTypeFilter = _freezerMealTypeFilter == type ? null : type;
                    }),
                  ),
                )),
              ],
            ),
          ),
        ),
        // Dish list
        Expanded(
          child: filteredDishes.isEmpty
              ? Center(
                  child: Text(
                    _freezerMealTypeFilter != null
                        ? 'Aucun plat "${_freezerMealTypeFilter!.label}" congelé'
                        : 'Aucun plat congelé',
                    style: TextStyle(color: context.colorTextHint),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filteredDishes.length + 1, // +1 for add button
                  itemBuilder: (context, index) {
                    if (index == filteredDishes.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton.icon(
                          onPressed: _showAddFreezerDialog,
                          icon: const Icon(Icons.add),
                          label: const Text('Ajouter un plat'),
                        ),
                      );
                    }
                    return _buildFreezerDishCard(filteredDishes[index]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFreezerDishCard(Dish dish) {
    final daysInFreezer = dish.frozenAt != null
        ? DateTime.now().difference(dish.frozenAt!).inDays
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Icon/Image
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: dish.imageUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            dish.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.ac_unit,
                              color: AppColors.info,
                            ),
                          ),
                        )
                      : const Icon(Icons.ac_unit, color: AppColors.info),
                ),
                const SizedBox(width: 12),
                // Name and category
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dish.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      Row(
                        children: [
                          if (dish.mealType != null) ...[
                            Text(
                              dish.mealType!.icon,
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              dish.mealType != null
                                  ? '${dish.mealType!.label} - ${dish.categoriesDisplay}'
                                  : dish.categoriesDisplay,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.colorTextSecondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Portions badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primaryMedium,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.restaurant, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '${dish.frozenPortions}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Actions row
            Row(
              children: [
                // Days in freezer
                if (daysInFreezer != null)
                  Text(
                    switch (daysInFreezer) {
                      0 => 'Congelé aujourd\'hui',
                      1 => 'Congelé hier',
                      _ => 'Congelé il y a $daysInFreezer jours',
                    },
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colorTextHint,
                    ),
                  ),
                const Spacer(),
                // Remove portion button
                TextButton.icon(
                  onPressed: () => _useFreezerPortion(dish),
                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                  label: const Text('Utiliser'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
                // Add portion button
                TextButton.icon(
                  onPressed: () => _addFreezerPortion(dish),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('Ajouter'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.success,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddFreezerDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) {
          return _AddFreezerSheet(
            scrollController: scrollController,
            onAddManual: (name, categories, mealType, portions) async {
              Navigator.pop(sheetContext);
              final familyId = ref.read(currentFamilyIdProvider);
              if (familyId == null) return;

              final userId = ref.read(currentUserProvider)?.uid ?? '';

              await ref.read(dishRepositoryProvider).createDish(
                    familyId: familyId,
                    name: name,
                    createdBy: userId,
                    categories: categories.isNotEmpty ? categories : [DishCategory.complete],
                    mealType: mealType,
                    isFrozen: true,
                    frozenPortions: portions,
                  );

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('$portions portion(s) ajoutée(s) au congélateur'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            onAddFromRecipe: (recipe, portions) async {
              Navigator.pop(sheetContext);
              final familyId = ref.read(currentFamilyIdProvider);
              if (familyId == null) return;

              final userId = ref.read(currentUserProvider)?.uid ?? '';

              await ref.read(dishRepositoryProvider).freezeRecipe(
                    familyId: familyId,
                    recipeId: recipe.id,
                    dishId: recipe.dishId,
                    title: recipe.title,
                    mealType: recipe.mealType,
                    imageUrl: recipe.imageUrl,
                    createdBy: userId,
                    portions: portions,
                  );

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${recipe.title}: $portions portion(s) ajoutée(s)'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
          );
        },
      ),
    );
  }

  Future<void> _useFreezerPortion(Dish dish) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    await ref.read(dishRepositoryProvider).useFromFreezer(
          familyId: familyId,
          dishId: dish.id,
          portions: 1,
        );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('1 portion de ${dish.name} utilisée'),
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () => _addFreezerPortion(dish),
          ),
        ),
      );
    }
  }

  Future<void> _addFreezerPortion(Dish dish) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    await ref.read(dishRepositoryProvider).addToFreezer(
          familyId: familyId,
          dishId: dish.id,
          portions: 1,
        );
  }

  // ===== WINE TAB =====

  String? _filterType;
  String _searchQuery = '';

  Widget _buildWineList(List<WineBottle> wines) {
    final query = IngredientMatcher.normalize(_searchQuery);
    final filteredWines = sortWines(
      wines.where((wine) {
        if (_filterType != null && wine.type.name != _filterType) return false;
        return IngredientMatcher.normalize('${wine.name} ${wine.grape ?? ''}')
            .contains(query);
      }),
      ref.watch(wineSortProvider),
    );

    return Column(
      children: [
        // Search and filter bar
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              TextField(
                decoration: InputDecoration(
                  hintText: 'Rechercher...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                onChanged: (value) => setState(() => _searchQuery = value),
              ),
              const SizedBox(height: 8),
              // Type filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (type, label, color) in [
                      (null, 'Tous', null),
                      ('red', 'Rouge', Colors.red.shade100),
                      ('white', 'Blanc', Colors.amber.shade100),
                      ('rose', 'Rosé', Colors.pink.shade100),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(label),
                          selected: _filterType == type,
                          selectedColor: color,
                          // Texte fonce lisible sur la couleur claire
                          labelStyle: _filterType == type && color != null
                              ? const TextStyle(color: AppColors.textPrimary)
                              : null,
                          checkmarkColor:
                              color != null ? AppColors.textPrimary : null,
                          onSelected: (_) => setState(() =>
                              _filterType = _filterType == type ? null : type),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Wine list
        Expanded(
          child: filteredWines.isEmpty
              ? Center(
                  child: Text(
                    'Aucun vin trouvé',
                    style: TextStyle(color: context.colorTextHint),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: filteredWines.length,
                  itemBuilder: (context, index) {
                    return _buildWineCard(filteredWines[index]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildWineCard(WineBottle wine) {
    final typeColor = switch (wine.type) {
      WineType.red => Colors.red.shade700,
      WineType.white => Colors.amber.shade700,
      WineType.rose => Colors.pink.shade400,
    };

    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return const SizedBox.shrink();

    return Dismissible(
      key: Key(wine.id),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        color: Colors.green,
        child: const Icon(Icons.remove, color: Colors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          // Decrease quantity
          await _removeBottle(familyId, wine);
          return false;
        } else {
          // Delete confirmation
          return await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Supprimer'),
              content: Text('Supprimer "${wine.name}" ?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Annuler'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Supprimer', style: TextStyle(color: AppColors.error)),
                ),
              ],
            ),
          ) ?? false;
        }
      },
      onDismissed: (_) {
        ref.read(wineRepositoryProvider).deleteWineBottle(familyId, wine.id);
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showWineDialog(wine),
          child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Wine icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.wine_bar, color: typeColor),
                  ),
                  const SizedBox(width: 12),
                  // Name and details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          wine.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [
                            wine.typeLabel,
                            if (wine.grape != null) wine.grape,
                            if (wine.year != null) wine.year.toString(),
                          ].join(' - '),
                          style: TextStyle(color: context.colorTextSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  // Quantity controls
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                    onPressed: () => _removeBottle(familyId, wine),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: typeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${wine.quantity}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: typeColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    onPressed: () {
                      ref.read(wineRepositoryProvider).updateQuantity(
                        familyId,
                        wine.id,
                        wine.quantity + 1,
                      );
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              // Rating and consume before row
              if (wine.rating != null || wine.consumeBefore != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Rating stars
                    if (wine.rating != null) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(5, (index) {
                          return Icon(
                            index < wine.rating! ? Icons.star : Icons.star_border,
                            size: 16,
                            color: index < wine.rating! ? AppColors.warning : context.colorTextHint,
                          );
                        }),
                      ),
                      const SizedBox(width: 16),
                    ],
                    // Consume before date
                    if (wine.consumeBefore != null) ...[
                      Icon(
                        wine.isExpired ? Icons.error_outline :
                        wine.shouldConsumeSoon ? Icons.schedule : Icons.event,
                        size: 14,
                        color: wine.isExpired ? AppColors.error :
                               wine.shouldConsumeSoon ? AppColors.warning : context.colorTextHint,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Avant le ${wine.consumeBefore!.day}/${wine.consumeBefore!.month}/${wine.consumeBefore!.year}',
                        style: TextStyle(
                          fontSize: 12,
                          color: wine.isExpired ? AppColors.error :
                                 wine.shouldConsumeSoon ? AppColors.warning : context.colorTextHint,
                          fontWeight: wine.shouldConsumeSoon || wine.isExpired ? FontWeight.w500 : null,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }

  /// Retire une bouteille ; la derniere supprime la fiche (note, cepage...),
  /// donc on demande confirmation
  Future<void> _removeBottle(String familyId, WineBottle wine) async {
    if (wine.quantity <= 1) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Dernière bouteille'),
          content: Text('« ${wine.name} » sera retiré de la cave.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Retirer'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await ref
        .read(wineRepositoryProvider)
        .updateQuantity(familyId, wine.id, wine.quantity - 1);
  }

  void _showAddWineDialog() => _showWineDialog(null);

  /// Ajout ([wine] null) ou modification d'une bouteille
  void _showWineDialog(WineBottle? wine) {
    final nameController = TextEditingController(text: wine?.name ?? '');
    final grapeController = TextEditingController(text: wine?.grape ?? '');
    final yearController =
        TextEditingController(text: wine?.year?.toString() ?? '');
    WineType selectedType = wine?.type ?? WineType.red;
    int quantity = wine?.quantity ?? 1;
    DateTime? consumeBefore = wine?.consumeBefore;
    int? rating = wine?.rating;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 16,
            right: 16,
            top: 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  wine == null ? 'Ajouter une bouteille' : 'Modifier la bouteille',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom du vin *',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  autofocus: wine == null,
                ),
                const SizedBox(height: 12),
                // Wine type selector
                SegmentedButton<WineType>(
                  segments: const [
                    ButtonSegment(
                      value: WineType.red,
                      label: Text('Rouge'),
                      icon: Icon(Icons.wine_bar),
                    ),
                    ButtonSegment(
                      value: WineType.white,
                      label: Text('Blanc'),
                      icon: Icon(Icons.wine_bar),
                    ),
                    ButtonSegment(
                      value: WineType.rose,
                      label: Text('Rosé'),
                      icon: Icon(Icons.wine_bar),
                    ),
                  ],
                  selected: {selectedType},
                  onSelectionChanged: (types) {
                    setSheetState(() => selectedType = types.first);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: grapeController,
                        decoration: const InputDecoration(
                          labelText: 'Cépage',
                          border: OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.sentences,
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 100,
                      child: TextField(
                        controller: yearController,
                        decoration: const InputDecoration(
                          labelText: 'Année',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Consume before date picker
                InkWell(
                  onTap: () async {
                    // Une date deja depassee doit rester ouvrable
                    final now = DateTime.now();
                    final current = consumeBefore;
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: current ?? now.add(const Duration(days: 365)),
                      firstDate: current != null && current.isBefore(now) ? current : now,
                      lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
                      helpText: 'À consommer avant',
                    );
                    if (picked != null) {
                      setSheetState(() => consumeBefore = picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'À consommer avant',
                      border: const OutlineInputBorder(),
                      suffixIcon: consumeBefore != null
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () => setSheetState(() => consumeBefore = null),
                            )
                          : const Icon(Icons.calendar_today),
                    ),
                    child: Text(
                      consumeBefore != null
                          ? '${consumeBefore!.day}/${consumeBefore!.month}/${consumeBefore!.year}'
                          : 'Optionnel',
                      style: TextStyle(
                        color: consumeBefore != null ? null : context.colorTextHint,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Rating selector
                Row(
                  children: [
                    const Text('Note : '),
                    const SizedBox(width: 8),
                    ...List.generate(5, (index) {
                      final starIndex = index + 1;
                      return IconButton(
                        icon: Icon(
                          rating != null && starIndex <= rating! ? Icons.star : Icons.star_border,
                          color: rating != null && starIndex <= rating! ? AppColors.warning : null,
                        ),
                        onPressed: () {
                          setSheetState(() {
                            rating = rating == starIndex ? null : starIndex;
                          });
                        },
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      );
                    }),
                    if (rating != null) ...[
                      const SizedBox(width: 8),
                      Text('$rating/5', style: const TextStyle(fontWeight: FontWeight.w500)),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                // Quantity selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Quantité : '),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: quantity > 1
                          ? () => setSheetState(() => quantity--)
                          : null,
                    ),
                    Text(
                      '$quantity',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => setSheetState(() => quantity++),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    if (nameController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Le nom est requis')),
                      );
                      return;
                    }
                    final familyId = ref.read(currentFamilyIdProvider);
                    if (familyId == null) return;

                    Navigator.pop(context);
                    final repository = ref.read(wineRepositoryProvider);
                    final name = nameController.text.trim();
                    final grape = grapeController.text.trim();
                    final year = int.tryParse(yearController.text.trim());
                    if (wine == null) {
                      await repository.addWineBottle(
                        familyId: familyId,
                        name: name,
                        type: selectedType,
                        grape: grape.isEmpty ? null : grape,
                        year: year,
                        quantity: quantity,
                        consumeBefore: consumeBefore,
                        rating: rating,
                      );
                    } else {
                      await repository.updateWineBottle(
                        familyId: familyId,
                        wineId: wine.id,
                        name: name,
                        type: selectedType,
                        grape: grape.isEmpty ? null : grape,
                        year: year,
                        quantity: quantity,
                        consumeBefore: consumeBefore,
                        rating: rating,
                      );
                    }
                  },
                  child: Text(wine == null ? 'Ajouter' : 'Enregistrer'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  /// Champs communs aux dialogues d'ajout/edition (categorie + peremption)
  List<Widget> _buildCategoryAndExpiryFields({
    required PantryCategory? selectedCategory,
    required DateTime? expiresAt,
    required ValueChanged<PantryCategory?> onCategoryChanged,
    required ValueChanged<DateTime?> onExpiryChanged,
  }) {
    return [
      const SizedBox(height: 16),
      DropdownButtonFormField<PantryCategory?>(
        initialValue: selectedCategory,
        decoration: const InputDecoration(labelText: 'Catégorie'),
        items: [
          const DropdownMenuItem<PantryCategory?>(
            value: null,
            child: Text('Sans catégorie'),
          ),
          ...PantryCategory.values.map(
            (c) => DropdownMenuItem<PantryCategory?>(
              value: c,
              child: Text('${c.icon} ${c.label}'),
            ),
          ),
        ],
        onChanged: onCategoryChanged,
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate:
                      expiresAt ?? now.add(const Duration(days: 3)),
                  // Bornes larges : une date hors bornes fait planter le
                  // calendrier (vieux produit, conserve a longue duree)
                  firstDate: DateTime(now.year - 10),
                  lastDate: DateTime(now.year + 15),
                );
                if (picked != null) onExpiryChanged(picked);
              },
              icon: const Icon(Icons.event, size: 18),
              label: Text(
                expiresAt != null
                    ? 'Périme le ${_formatDate(expiresAt)}'
                    : 'Date de péremption',
              ),
            ),
          ),
          if (expiresAt != null)
            IconButton(
              icon: const Icon(Icons.clear, size: 20),
              onPressed: () => onExpiryChanged(null),
              tooltip: 'Effacer la date',
            ),
        ],
      ),
    ];
  }

  /// Scanne un produit, le reconnait si possible et propose de l'ajouter
  Future<void> _scanProduct() async {
    final scan = await Navigator.of(context).push<ScannedCode>(
      MaterialPageRoute(
        builder: (_) => const BarcodeScannerScreen(productOnly: true),
      ),
    );
    final familyId = ref.read(currentFamilyIdProvider);
    if (scan == null || familyId == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Recherche du produit…')));
    ScannedProduct? product;
    String? message;
    try {
      product = await ref.read(productLookupProvider).find(familyId, scan.code);
      if (product == null) {
        message = 'Produit inconnu : donnez-lui un nom, Popote le retiendra.';
      }
    } catch (_) {
      message = 'Recherche impossible sans réseau : donnez-lui un nom.';
    }
    messenger.clearSnackBars();
    if (mounted) _showAddDialog(barcode: scan.code, product: product, message: message);
  }

  void _showAddDialog({String? barcode, ScannedProduct? product, String? message}) {
    final nameController = TextEditingController(text: product?.name);
    final quantityController = TextEditingController(
        text: QuantityUtils.formatQuantity(product?.quantity, null));
    final unitController = TextEditingController(text: product?.unit);
    bool isStaple = false;
    // Rayon et date proposes d'apres le nom, comme au retour des courses
    final guess = product == null
        ? null
        : ShoppingItem(
            id: '',
            name: product.name,
            category: ShoppingItem.detectCategory(product.name),
            addedAt: DateTime.now(),
          );
    PantryCategory? selectedCategory =
        PantryCategory.fromString(product?.category) ??
            (guess == null ? null : pantryCategoryFor(guess));
    DateTime? expiresAt =
        guess == null ? null : suggestExpiry(guess, DateTime.now());

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(barcode == null ? 'Ajouter un ingrédient' : 'Produit scanné'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message != null) ...[
                  Text(message),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: nameController,
                  autofocus: product == null,
                  decoration: const InputDecoration(
                    labelText: 'Ingrédient *',
                    hintText: 'Ex: Tomates',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: quantityController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Quantité',
                          hintText: '500',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: unitController,
                        decoration: const InputDecoration(
                          labelText: 'Unité',
                          hintText: 'g',
                        ),
                      ),
                    ),
                  ],
                ),
                ..._buildCategoryAndExpiryFields(
                  selectedCategory: selectedCategory,
                  expiresAt: expiresAt,
                  onCategoryChanged: (v) =>
                      setDialogState(() => selectedCategory = v),
                  onExpiryChanged: (v) =>
                      setDialogState(() => expiresAt = v),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: isStaple,
                  onChanged: (v) => setDialogState(() => isStaple = v ?? false),
                  title: const Text('Ingrédient de base'),
                  subtitle: const Text('Sel, huile, farine...'),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.trim().isEmpty) return;
                Navigator.pop(context);

                final familyId = ref.read(currentFamilyIdProvider);
                if (familyId == null) return;

                final added = ScannedProduct(
                  name: nameController.text.trim(),
                  quantity: double.tryParse(
                      quantityController.text.replaceAll(',', '.')),
                  unit: unitController.text.trim().isEmpty
                      ? null
                      : unitController.text.trim(),
                  category: selectedCategory?.name,
                );
                writeInBackground(
                  this.context,
                  ref.read(pantryRepositoryProvider).addItem(
                        familyId: familyId,
                        name: added.name,
                        category: added.category,
                        quantity: added.quantity,
                        unit: added.unit,
                        isStaple: isStaple,
                        expiresAt: expiresAt,
                      ),
                );
                if (barcode == null) return;
                writeInBackground(
                  this.context,
                  ref.read(productLookupProvider).remember(familyId, barcode, added),
                );
                ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(
                  content: Text('${added.name} ajouté au stock'),
                  action: SnackBarAction(label: 'Suivant', onPressed: _scanProduct),
                ));
              },
              child: const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );
  }

  void _showQuickAddDialog() {
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ajout rapide'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Entrez plusieurs ingrédients (un par ligne ou séparés par des virgules)',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: textController,
              autofocus: true,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Tomates\nOignons\nAil\nHuile d\'olive',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (textController.text.trim().isEmpty) return;
              Navigator.pop(context);

              final familyId = ref.read(currentFamilyIdProvider);
              if (familyId == null) return;

              final items = await ref.read(pantryRepositoryProvider).addItemsFromText(
                    familyId: familyId,
                    text: textController.text,
                  );

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${items.length} ingrédient${items.length > 1 ? 's ajoutés' : ' ajouté'}'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(PantryItem item) {
    final nameController = TextEditingController(text: item.name);
    final quantityController = TextEditingController(
      text: item.quantity != null
          ? QuantityUtils.formatQuantity(item.quantity, null)
          : '',
    );
    final unitController = TextEditingController(text: item.unit ?? '');
    PantryCategory? selectedCategory = item.categoryEnum;
    DateTime? expiresAt = item.expiresAt;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Modifier'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Ingrédient'),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: quantityController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Quantité'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: unitController,
                        decoration: const InputDecoration(labelText: 'Unité'),
                      ),
                    ),
                  ],
                ),
                ..._buildCategoryAndExpiryFields(
                  selectedCategory: selectedCategory,
                  expiresAt: expiresAt,
                  onCategoryChanged: (v) =>
                      setDialogState(() => selectedCategory = v),
                  onExpiryChanged: (v) =>
                      setDialogState(() => expiresAt = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.trim().isEmpty) return;
                Navigator.pop(context);

                final familyId = ref.read(currentFamilyIdProvider);
                if (familyId == null) return;

                // Construit directement (et non copyWith) pour permettre
                // d'effacer quantite, unite, categorie ou date
                final updated = PantryItem(
                  id: item.id,
                  name: nameController.text.trim(),
                  category: selectedCategory?.name,
                  quantity: double.tryParse(
                      quantityController.text.replaceAll(',', '.')),
                  unit: unitController.text.trim().isEmpty
                      ? null
                      : unitController.text.trim(),
                  isStaple: item.isStaple,
                  expiresAt: expiresAt,
                  addedAt: item.addedAt,
                );

                await ref
                    .read(pantryRepositoryProvider)
                    .updateItem(familyId, updated);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStaple(PantryItem item) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    final updated = item.copyWith(isStaple: !item.isStaple);
    await ref.read(pantryRepositoryProvider).updateItem(familyId, updated);
  }

  Future<void> _removeItem(PantryItem item) async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;

    final repository = ref.read(pantryRepositoryProvider);
    // Annonce sans attendre le serveur, sinon rien ne s'affiche hors ligne
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${item.name} supprimé'),
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () => repository.restoreItem(familyId, item),
        ),
      ),
    );
    await repository.removeItem(familyId, item.id);
  }

  void _confirmClear() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Vider le frigo ?'),
        content: const Text('Les ingrédients de base, le congélateur et la cave sont conservés.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final familyId = ref.read(currentFamilyIdProvider);
              if (familyId == null) return;

              await ref.read(pantryRepositoryProvider).clearPantry(
                    familyId,
                    keepStaples: true,
                  );
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Vider'),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet for adding frozen dishes
/// Supports manual entry or selection from existing recipes
class _AddFreezerSheet extends ConsumerStatefulWidget {
  final ScrollController scrollController;
  final Future<void> Function(String name, List<DishCategory> categories, MealType? mealType, int portions) onAddManual;
  final Future<void> Function(Recipe recipe, int portions) onAddFromRecipe;

  const _AddFreezerSheet({
    required this.scrollController,
    required this.onAddManual,
    required this.onAddFromRecipe,
  });

  @override
  ConsumerState<_AddFreezerSheet> createState() => _AddFreezerSheetState();
}

enum _FreezerAddMode { manual, fromRecipe }

class _AddFreezerSheetState extends ConsumerState<_AddFreezerSheet> {
  _FreezerAddMode _mode = _FreezerAddMode.manual;

  // Manual mode state
  final _nameController = TextEditingController();
  final Set<DishCategory> _selectedCategories = {DishCategory.complete};
  MealType? _selectedMealType;
  int _manualPortions = 1;

  // Recipe mode state
  Recipe? _selectedRecipe;
  int _recipePortions = 1;
  String _searchQuery = '';

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recipesAsync = ref.watch(familyRecipesProvider);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.colorTextHint,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.ac_unit, color: AppColors.info),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Ajouter au congélateur',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Mode selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<_FreezerAddMode>(
              segments: const [
                ButtonSegment(
                  value: _FreezerAddMode.manual,
                  label: Text('Entrée manuelle'),
                  icon: Icon(Icons.edit),
                ),
                ButtonSegment(
                  value: _FreezerAddMode.fromRecipe,
                  label: Text('Depuis recette'),
                  icon: Icon(Icons.menu_book),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (Set<_FreezerAddMode> selected) {
                setState(() => _mode = selected.first);
              },
            ),
          ),

          const SizedBox(height: 16),

          // Content based on mode
          Expanded(
            child: _mode == _FreezerAddMode.manual
                ? _buildManualMode()
                : _buildRecipeMode(recipesAsync),
          ),

          // Add button
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _canAdd() ? _handleAdd : null,
                  icon: const Icon(Icons.add),
                  label: Text(_getAddButtonLabel()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualMode() {
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        // Name field
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: 'Nom du plat *',
            hintText: 'Ex: Lasagnes, Soupe de légumes...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onChanged: (_) => setState(() {}),
        ),

        const SizedBox(height: 20),

        // Categories
        const Text(
          'Catégories',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: DishCategory.values.map((category) {
            final isSelected = _selectedCategories.contains(category);
            return FilterChip(
              label: Text(category.label),
              avatar: Text(category.icon),
              selected: isSelected,
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _selectedCategories.add(category);
                  } else {
                    _selectedCategories.remove(category);
                  }
                });
              },
              selectedColor: AppColors.primary.withValues(alpha: 0.2),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        // Meal type selector
        const Text(
          'Type de repas',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilterChip(
              label: const Text('Non défini'),
              selected: _selectedMealType == null,
              onSelected: (_) => setState(() => _selectedMealType = null),
            ),
            ...MealType.values.map((type) => FilterChip(
              label: Text('${type.icon} ${type.label}'),
              selected: _selectedMealType == type,
              onSelected: (_) => setState(() => _selectedMealType = type),
              selectedColor: AppColors.primary.withValues(alpha: 0.2),
            )),
          ],
        ),

        const SizedBox(height: 20),

        // Portions selector
        _buildPortionsSelector(_manualPortions, (value) {
          setState(() => _manualPortions = value);
        }),
      ],
    );
  }

  Widget _buildRecipeMode(AsyncValue<List<Recipe>> recipesAsync) {
    return Column(
      children: [
        // Search field
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Rechercher une recette...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
          ),
        ),

        const SizedBox(height: 12),

        // Recipe list
        Expanded(
          child: recipesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Erreur: $e')),
            data: (recipes) {
              final filtered = recipes.where((r) {
                if (_searchQuery.isEmpty) return true;
                return r.title.toLowerCase().contains(_searchQuery);
              }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.menu_book, size: 48, color: context.colorTextHint),
                      const SizedBox(height: 12),
                      Text(
                        recipes.isEmpty
                            ? 'Aucune recette'
                            : 'Aucune recette trouvée',
                        style: TextStyle(color: context.colorTextSecondary),
                      ),
                    ],
                  ),
                );
              }

              return ListView.builder(
                controller: widget.scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final recipe = filtered[index];
                  final isSelected = _selectedRecipe?.id == recipe.id;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: isSelected ? AppColors.primary.withValues(alpha: 0.1) : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: isSelected
                          ? const BorderSide(color: AppColors.primary, width: 2)
                          : BorderSide.none,
                    ),
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selectedRecipe = isSelected ? null : recipe;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            // Image
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: context.colorSurfaceVariant,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: recipe.imageUrl != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        recipe.imageUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => const Icon(
                                          Icons.restaurant,
                                          color: AppColors.textHint,
                                        ),
                                      ),
                                    )
                                  : Icon(
                                      Icons.restaurant,
                                      color: context.colorTextHint,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            // Title
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    recipe.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (recipe.servings > 0)
                                    Text(
                                      '${recipe.servings} portions',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.colorTextSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            // Selection indicator
                            if (isSelected)
                              const Icon(Icons.check_circle, color: AppColors.primary),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),

        // Portions selector (only if recipe selected)
        if (_selectedRecipe != null)
          Container(
            padding: const EdgeInsets.all(16),
            child: _buildPortionsSelector(_recipePortions, (value) {
              setState(() => _recipePortions = value);
            }),
          ),
      ],
    );
  }

  Widget _buildPortionsSelector(int value, ValueChanged<int> onChanged) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colorSurfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.restaurant, color: AppColors.primary),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Nombre de portions',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          // Decrease button
          IconButton(
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline),
            color: AppColors.primary,
          ),
          // Value
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$value',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
          // Increase button
          IconButton(
            onPressed: value < 20 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_circle_outline),
            color: AppColors.primary,
          ),
        ],
      ),
    );
  }

  bool _canAdd() {
    if (_mode == _FreezerAddMode.manual) {
      return _nameController.text.trim().isNotEmpty;
    } else {
      return _selectedRecipe != null;
    }
  }

  String _getAddButtonLabel() {
    final portions = _mode == _FreezerAddMode.manual ? _manualPortions : _recipePortions;
    if (_mode == _FreezerAddMode.manual) {
      final name = _nameController.text.trim();
      if (name.isEmpty) {
        return 'Ajouter';
      }
      return 'Ajouter $portions portion${portions > 1 ? 's' : ''}';
    } else {
      if (_selectedRecipe == null) {
        return 'Sélectionnez une recette';
      }
      return 'Ajouter $portions portion${portions > 1 ? 's' : ''}';
    }
  }

  void _handleAdd() {
    if (_mode == _FreezerAddMode.manual) {
      final name = _nameController.text.trim();
      if (name.isNotEmpty) {
        widget.onAddManual(name, _selectedCategories.toList(), _selectedMealType, _manualPortions);
      }
    } else {
      if (_selectedRecipe != null) {
        widget.onAddFromRecipe(_selectedRecipe!, _recipePortions);
      }
    }
  }
}
