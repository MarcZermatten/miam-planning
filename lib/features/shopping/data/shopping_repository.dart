import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../family/data/family_repository.dart';
import '../../pantry/domain/pantry_item.dart';
import '../domain/meal_shopping.dart';
import '../domain/shopping_item.dart';

final shoppingRepositoryProvider = Provider<ShoppingRepository>((ref) {
  return ShoppingRepository(FirebaseFirestore.instance);
});

/// Stream of current shopping list items
final shoppingItemsProvider = StreamProvider<List<ShoppingItem>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value([]);
  return ref.watch(shoppingRepositoryProvider).watchShoppingItems(familyId);
});

/// Stream of item history for suggestions (unique item names)
final shoppingHistoryProvider = StreamProvider<List<String>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value([]);
  return ref.watch(shoppingRepositoryProvider).watchItemHistory(familyId);
});

class ShoppingRepository {
  final FirebaseFirestore _firestore;

  ShoppingRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _shoppingCollection(String familyId) {
    return _firestore.collection('families').doc(familyId).collection('shopping');
  }

  CollectionReference<Map<String, dynamic>> _historyCollection(String familyId) {
    return _firestore.collection('families').doc(familyId).collection('shopping_history');
  }

  /// Watch current shopping list
  Stream<List<ShoppingItem>> watchShoppingItems(String familyId) {
    return _shoppingCollection(familyId)
        .snapshots()
        .map((snapshot) {
          final items = snapshot.docs.map((doc) => ShoppingItem.fromFirestore(doc)).toList();
          // Sort client-side: unchecked first, then by date
          items.sort((a, b) {
            if (a.isChecked != b.isChecked) {
              return a.isChecked ? 1 : -1; // Unchecked first
            }
            return b.addedAt.compareTo(a.addedAt); // Newest first
          });
          return items;
        });
  }

  /// Watch item history for autocomplete suggestions
  Stream<List<String>> watchItemHistory(String familyId) {
    return _historyCollection(familyId)
        .orderBy('useCount', descending: true)
        .limit(200)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) => doc['name'] as String).toList();
        });
  }

  /// Add item to shopping list
  Future<void> addItem({
    required String familyId,
    required String name,
    ShoppingCategory? category,
    double? quantity,
    String? unit,
    String? addedBy,
  }) async {
    final detectedCategory = category ?? ShoppingItem.detectCategory(name);

    await _shoppingCollection(familyId).add({
      'name': name,
      'category': detectedCategory.name,
      'quantity': quantity,
      'unit': unit,
      'isChecked': false,
      'addedAt': FieldValue.serverTimestamp(),
      'addedBy': addedBy,
    });

    // Update history for suggestions
    await _updateHistory(familyId, name, detectedCategory);
  }

  /// Add multiple items at once (batch add)
  Future<void> addItems({
    required String familyId,
    required List<String> names,
    String? addedBy,
  }) async {
    final batch = _firestore.batch();

    for (final name in names) {
      if (name.trim().isEmpty) continue;

      final category = ShoppingItem.detectCategory(name);
      final docRef = _shoppingCollection(familyId).doc();

      batch.set(docRef, {
        'name': name.trim(),
        'category': category.name,
        'quantity': null,
        'unit': null,
        'isChecked': false,
        'addedAt': FieldValue.serverTimestamp(),
        'addedBy': addedBy,
      });
    }

    await batch.commit();

    // Update history for all items
    for (final name in names) {
      if (name.trim().isEmpty) continue;
      await _updateHistory(familyId, name.trim(), ShoppingItem.detectCategory(name));
    }
  }

  /// Ajoute les ingredients manquants des repas. Si l'article est deja sur
  /// la liste, sa quantite augmente au lieu de creer un doublon.
  Future<void> addNeeds({
    required String familyId,
    required List<ShoppingNeed> needs,
    String? addedBy,
  }) async {
    final batch = _firestore.batch();
    for (final need in needs) {
      final item = need.listItem;
      final total = item?.quantity == null || need.quantity == null
          ? null
          : addQuantities(item!.quantity!, item.unit, need.quantity!, need.unit);
      if (total != null) {
        batch.update(
            _shoppingCollection(familyId).doc(item!.id), {'quantity': total});
        continue;
      }
      batch.set(_shoppingCollection(familyId).doc(), {
        'name': need.name,
        'category': ShoppingItem.detectCategory(need.name).name,
        'quantity': need.quantity,
        'unit': need.unit,
        'isChecked': false,
        'addedAt': FieldValue.serverTimestamp(),
        'addedBy': addedBy,
      });
    }
    await batch.commit();
  }

  /// Passe des achats au stock et les retire de la liste, en un seul lot :
  /// jamais l'un sans l'autre
  Future<void> moveToPantry({
    required String familyId,
    required List<PantryItem> pantryItems,
    required List<String> removedIds,
  }) async {
    final pantry =
        _firestore.collection('families').doc(familyId).collection('pantry');
    final batch = _firestore.batch();
    for (final item in pantryItems) {
      final doc = item.id.isEmpty ? pantry.doc() : pantry.doc(item.id);
      batch.set(doc, item.toFirestore());
    }
    for (final id in removedIds) {
      batch.delete(_shoppingCollection(familyId).doc(id));
    }
    await batch.commit();
  }

  /// Update item history for suggestions
  Future<void> _updateHistory(String familyId, String name, ShoppingCategory category) async {
    // Un "/" dans un identifiant Firestore serait lu comme un sous-dossier
    final normalizedName = name.toLowerCase().trim().replaceAll('/', '-');
    final historyRef = _historyCollection(familyId).doc(normalizedName);

    await historyRef.set({
      'name': name.trim(),
      'category': category.name,
      'useCount': FieldValue.increment(1),
      'lastUsed': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Toggle item checked status
  Future<void> toggleChecked(String familyId, String itemId, bool isChecked) async {
    await _shoppingCollection(familyId).doc(itemId).update({
      'isChecked': isChecked,
    });
  }

  /// Update an item's name, category and quantity
  Future<void> updateItem({
    required String familyId,
    required String itemId,
    required String name,
    required ShoppingCategory category,
    required double? quantity,
    required String? unit,
  }) async {
    await _shoppingCollection(familyId).doc(itemId).update({
      'name': name,
      'category': category.name,
      'quantity': quantity,
      'unit': unit,
    });
  }

  /// Delete item
  Future<void> deleteItem(String familyId, String itemId) async {
    await _shoppingCollection(familyId).doc(itemId).delete();
  }

  /// Clear checked items
  Future<void> clearChecked(String familyId) async {
    final snapshot = await _shoppingCollection(familyId)
        .where('isChecked', isEqualTo: true)
        .get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  /// Clear all items
  Future<void> clearAll(String familyId) async {
    final snapshot = await _shoppingCollection(familyId).get();

    final batch = _firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }
}
