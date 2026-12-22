import 'package:flutter_test/flutter_test.dart';
import 'package:popote/features/dishes/domain/dish.dart';
import 'package:popote/features/pantry/domain/pantry_item.dart';
import 'package:popote/features/pantry/domain/stock_sort.dart';
import 'package:popote/features/wine/domain/wine_bottle.dart';

final _now = DateTime.now();
DateTime _inDays(int n) => DateTime(_now.year, _now.month, _now.day + n);

PantryItem _item(String name, {int? expires, String? category, int added = 0}) =>
    PantryItem(
      id: name,
      name: name,
      category: category,
      expiresAt: expires == null ? null : _inDays(expires),
      addedAt: _inDays(added),
    );

Dish _dish({int portions = 0, DateTime? frozenAt}) => Dish(
      id: 'd',
      name: 'Lasagnes',
      createdAt: _now,
      createdBy: 'u',
      recipeIds: const ['r1'],
      isFrozen: portions > 0,
      frozenPortions: portions,
      frozenAt: frozenAt,
    );

void main() {
  List<String> names(Iterable<PantryItem> items) => items.map((i) => i.name).toList();

  test('le tri par defaut est alphabetique partout', () {
    expect(PantrySort.values.first, PantrySort.name);
    expect(FreezerSort.values.first, FreezerSort.name);
    expect(WineSort.values.first, WineSort.name);
  });

  test('alphabetique : accents et majuscules ignores', () {
    final sorted = sortPantry(
      [_item('Zucchini'), _item('épinards'), _item('Farine'), _item('ail'), _item('Œufs'), _item('Oignon')],
      PantrySort.name,
    );
    expect(names(sorted), ['ail', 'épinards', 'Farine', 'Œufs', 'Oignon', 'Zucchini']);
  });

  test('peremption : la plus proche en tete, sans date a la fin par nom', () {
    final sorted = sortPantry(
      [_item('Sel'), _item('Lait', expires: 5), _item('Ail'), _item('Crème', expires: 1)],
      PantrySort.expiry,
    );
    expect(names(sorted), ['Crème', 'Lait', 'Ail', 'Sel']);
  });

  test('categorie puis nom ; ajout recent', () {
    final items = [
      _item('Yaourt', category: 'dairy', added: -3),
      _item('Truc', added: -1),
      _item('Beurre', category: 'dairy', added: -5),
      _item('Pomme', category: 'fruits', added: -4),
    ];
    expect(names(sortPantry(items, PantrySort.category)), ['Pomme', 'Beurre', 'Yaourt', 'Truc']);
    expect(names(sortPantry(items, PantrySort.recent)), ['Truc', 'Yaourt', 'Pomme', 'Beurre']);
  });

  test('un produit reste bon le jour de sa date', () {
    expect(_item('a', expires: 0).isExpired, isFalse);
    expect(_item('a', expires: 0).expiresSoon, isTrue);
    expect(_item('a', expires: 3).expiresSoon, isTrue);
    expect(_item('a', expires: 4).expiresSoon, isFalse);
    expect(_item('a', expires: -1).isExpired, isTrue);
    expect(_item('a').isExpired, isFalse);
    final wine = WineBottle(
        id: 'w', name: 'w', type: WineType.red, addedAt: _now, consumeBefore: _inDays(0));
    expect(wine.isExpired, isFalse);
    expect(wine.shouldConsumeSoon, isTrue);
  });

  test('congelateur vide puis recongele : nouvelle date', () {
    final old = DateTime(2025, 1, 1);
    final empty = _dish(portions: 1, frozenAt: old).useFrozenPortions(1);
    expect(empty.frozenAt, isNull);
    expect(empty.recipeIds, ['r1']);
    // Plats deja enregistres avec l'ancienne date fautive
    final refrozen = _dish(frozenAt: old).addFrozenPortions(2);
    expect(refrozen.frozenAt!.year, _now.year);
    // Ajout a un stock existant : la date la plus ancienne compte
    expect(_dish(portions: 1, frozenAt: old).addFrozenPortions(1).frozenAt, old);
  });
}
