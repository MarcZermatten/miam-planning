import '../../../core/utils/ingredient_matcher.dart';
import '../../dishes/domain/dish.dart';
import '../../wine/domain/wine_bottle.dart';
import 'pantry_item.dart';

/// Ordres de tri des trois onglets du stock. Le premier est celui par defaut.
enum PantrySort {
  name('Alphabétique'),
  category('Par catégorie'),
  expiry('Péremption proche'),
  recent('Ajout récent');

  final String label;
  const PantrySort(this.label);
}

enum FreezerSort {
  name('Alphabétique'),
  oldest('Congelé depuis longtemps'),
  portions('Nombre de portions');

  final String label;
  const FreezerSort(this.label);
}

enum WineSort {
  name('Alphabétique'),
  type('Couleur'),
  year('Année'),
  consumeBefore('À boire en premier'),
  rating('Note'),
  recent('Ajout récent');

  final String label;
  const WineSort(this.label);
}

/// Ordre alphabetique sans tenir compte des accents ni des majuscules
/// ("Épinards" se range avec les E, pas apres le Z).
int compareNames(String a, String b) =>
    IngredientMatcher.normalize(a).compareTo(IngredientMatcher.normalize(b));

/// Dates croissantes, les elements sans date a la fin
int _compareDates(DateTime? a, DateTime? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return a.compareTo(b);
}

/// Trie une copie ; a egalite, l'ordre alphabetique departage toujours
List<T> _sorted<T>(
  Iterable<T> items,
  int Function(T a, T b) compare,
  String Function(T) nameOf,
) {
  return items.toList()
    ..sort((a, b) {
      final result = compare(a, b);
      return result != 0 ? result : compareNames(nameOf(a), nameOf(b));
    });
}

List<PantryItem> sortPantry(Iterable<PantryItem> items, PantrySort sort) {
  return _sorted(items, (a, b) {
    switch (sort) {
      case PantrySort.name:
        return 0;
      case PantrySort.category:
        final orderA = (a.categoryEnum ?? PantryCategory.other).sortOrder;
        final orderB = (b.categoryEnum ?? PantryCategory.other).sortOrder;
        return orderA.compareTo(orderB);
      case PantrySort.expiry:
        return _compareDates(a.expiresAt, b.expiresAt);
      case PantrySort.recent:
        return b.addedAt.compareTo(a.addedAt);
    }
  }, (item) => item.name);
}

List<Dish> sortFreezer(Iterable<Dish> dishes, FreezerSort sort) {
  return _sorted(dishes, (a, b) {
    switch (sort) {
      case FreezerSort.name:
        return 0;
      case FreezerSort.oldest:
        return _compareDates(a.frozenAt, b.frozenAt);
      case FreezerSort.portions:
        return b.frozenPortions.compareTo(a.frozenPortions);
    }
  }, (dish) => dish.name);
}

List<WineBottle> sortWines(Iterable<WineBottle> wines, WineSort sort) {
  return _sorted(wines, (a, b) {
    switch (sort) {
      case WineSort.name:
        return 0;
      case WineSort.type:
        return a.type.index.compareTo(b.type.index);
      case WineSort.year:
        return (b.year ?? 0).compareTo(a.year ?? 0);
      case WineSort.consumeBefore:
        return _compareDates(a.consumeBefore, b.consumeBefore);
      case WineSort.rating:
        return (b.rating ?? 0).compareTo(a.rating ?? 0);
      case WineSort.recent:
        return b.addedAt.compareTo(a.addedAt);
    }
  }, (wine) => wine.name);
}
