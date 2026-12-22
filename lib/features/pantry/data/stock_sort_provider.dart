import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/providers/theme_provider.dart';
import '../domain/stock_sort.dart';

/// Choix de tri memorise sur le telephone
class SortNotifier<T extends Enum> extends StateNotifier<T> {
  final SharedPreferences _prefs;
  final String _key;

  SortNotifier(this._prefs, this._key, List<T> values)
      : super(values.firstWhere(
          (v) => v.name == _prefs.getString(_key),
          orElse: () => values.first,
        ));

  void select(T value) {
    state = value;
    _prefs.setString(_key, value.name);
  }
}

final pantrySortProvider =
    StateNotifierProvider<SortNotifier<PantrySort>, PantrySort>((ref) {
  return SortNotifier(
      ref.watch(sharedPreferencesProvider), 'sort_pantry', PantrySort.values);
});

final freezerSortProvider =
    StateNotifierProvider<SortNotifier<FreezerSort>, FreezerSort>((ref) {
  return SortNotifier(
      ref.watch(sharedPreferencesProvider), 'sort_freezer', FreezerSort.values);
});

final wineSortProvider =
    StateNotifierProvider<SortNotifier<WineSort>, WineSort>((ref) {
  return SortNotifier(
      ref.watch(sharedPreferencesProvider), 'sort_wine', WineSort.values);
});
