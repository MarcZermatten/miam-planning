import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/ingredient_matcher.dart';
import '../../family/data/family_repository.dart';
import '../domain/pantry_item.dart';

/// Pantry repository provider
final pantryRepositoryProvider = Provider<PantryRepository>((ref) {
  return PantryRepository(ref.watch(firestoreProvider));
});

/// Stream des ingredients du garde-manger
final pantryItemsProvider = StreamProvider<List<PantryItem>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value([]);
  return ref.watch(pantryRepositoryProvider).watchPantryItems(familyId);
});

/// Ingredients de base (staples) seulement
final pantryStaplesProvider = Provider<List<PantryItem>>((ref) {
  final items = ref.watch(pantryItemsProvider);
  return items.when(
    data: (list) => list.where((i) => i.isStaple).toList(),
    loading: () => [],
    error: (_, __) => [],
  );
});

/// Pantry repository for Firestore operations
class PantryRepository {
  final FirebaseFirestore _firestore;

  PantryRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _pantryRef(String familyId) =>
      _firestore.collection('families').doc(familyId).collection('pantry');

  /// Watch all pantry items
  Stream<List<PantryItem>> watchPantryItems(String familyId) {
    return _pantryRef(familyId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => PantryItem.fromFirestore(doc)).toList();
    });
  }

  /// Add an item to pantry
  Future<PantryItem> addItem({
    required String familyId,
    required String name,
    String? category,
    double? quantity,
    String? unit,
    bool isStaple = false,
    DateTime? expiresAt,
  }) async {
    final docRef = _pantryRef(familyId).doc();
    final item = PantryItem(
      id: docRef.id,
      name: name,
      category: category,
      quantity: quantity,
      unit: unit,
      isStaple: isStaple,
      expiresAt: expiresAt,
      addedAt: DateTime.now(),
    );

    await docRef.set(item.toFirestore());
    return item;
  }

  /// Add multiple items quickly (from text input)
  Future<List<PantryItem>> addItemsFromText({
    required String familyId,
    required String text,
  }) async {
    // Une virgule entre deux chiffres est une decimale ("1,5 l de lait")
    final names = text
        .split(RegExp(r'\n|,(?!\d)|(?<!\d),'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);

    // Un seul lot : hors ligne, attendre chaque ecriture bloquerait la suite
    final batch = _firestore.batch();
    final items = <PantryItem>[];
    for (final name in names) {
      final docRef = _pantryRef(familyId).doc();
      final item = PantryItem(id: docRef.id, name: name, addedAt: DateTime.now());
      batch.set(docRef, item.toFirestore());
      items.add(item);
    }
    await batch.commit();

    return items;
  }

  /// Update an item
  Future<void> updateItem(String familyId, PantryItem item) async {
    await _pantryRef(familyId).doc(item.id).update(item.toFirestore());
  }

  /// Update only the quantity of an item
  Future<void> updateQuantity(
    String familyId,
    String itemId,
    double? quantity,
  ) async {
    await _pantryRef(familyId).doc(itemId).update({'quantity': quantity});
  }

  /// Remove an item
  Future<void> removeItem(String familyId, String itemId) async {
    await _pantryRef(familyId).doc(itemId).delete();
  }

  /// Remet un element supprime (annulation)
  Future<void> restoreItem(String familyId, PantryItem item) async {
    await _pantryRef(familyId).doc(item.id).set(item.toFirestore());
  }

  /// Clear all items (except staples optionally)
  Future<void> clearPantry(String familyId, {bool keepStaples = true}) async {
    final snapshot = await _pantryRef(familyId).get();
    final batch = _firestore.batch();

    for (final doc in snapshot.docs) {
      if (keepStaples) {
        final data = doc.data();
        if (data['isStaple'] == true) continue;
      }
      batch.delete(doc.reference);
    }

    await batch.commit();
  }

  /// Check if ingredient is available in pantry
  Future<bool> hasIngredient(String familyId, String ingredientName) async {
    final snapshot = await _pantryRef(familyId).get();

    return snapshot.docs.any((doc) {
      final name = (doc.data()['name'] as String?) ?? '';
      return name.isNotEmpty && IngredientMatcher.matches(name, ingredientName);
    });
  }

  /// Get list of available ingredient names
  Future<Set<String>> getAvailableIngredientNames(String familyId) async {
    final snapshot = await _pantryRef(familyId).get();
    return snapshot.docs
        .map((doc) => (doc.data()['name'] as String?)?.toLowerCase().trim() ?? '')
        .where((name) => name.isNotEmpty)
        .toSet();
  }
}
