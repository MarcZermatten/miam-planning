import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/ingredient_matcher.dart';
import '../../family/data/family_repository.dart';
import '../domain/recurring_item.dart';
import '../domain/shopping_item.dart';
import 'shopping_repository.dart';

final recurringRepositoryProvider = Provider<RecurringRepository>(
    (ref) => RecurringRepository(ref.watch(firestoreProvider)));

final recurringItemsProvider = StreamProvider<List<RecurringItem>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value(const []);
  return ref.watch(recurringRepositoryProvider).watch(familyId);
});

/// Remet sur la liste les articles arrives a echeance
final recurringBootstrapProvider = Provider<void>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  final items = ref.watch(recurringItemsProvider).value;
  if (familyId == null || items == null) return;
  final now = DateTime.now();
  final due = items.where((i) => i.isDue(now)).toList();
  if (due.isEmpty) return;
  final repository = ref.watch(recurringRepositoryProvider);
  Future(() async {
    try {
      // Sans abonnement : cocher un article ne doit pas relancer l'ajout
      final list = await ref.read(shoppingItemsProvider.future);
      final pending = {
        for (final s in list)
          if (!s.isChecked) IngredientMatcher.key(s.name),
      };
      for (final item in due) {
        await repository.addDue(familyId, item, now,
            alreadyListed: pending.contains(IngredientMatcher.key(item.name)));
      }
    } catch (e) {
      // Hors ligne : nouvel essai au prochain lancement
      debugPrint('Articles recurrents : $e');
    }
  });
});

class RecurringRepository {
  final FirebaseFirestore _firestore;

  RecurringRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _items(String familyId) => _firestore
      .collection('families')
      .doc(familyId)
      .collection('recurring_shopping');

  Stream<List<RecurringItem>> watch(String familyId) =>
      _items(familyId).snapshots().map((s) {
        final items = s.docs.map(RecurringItem.fromFirestore).toList();
        items.sort((a, b) => IngredientMatcher.normalize(a.name)
            .compareTo(IngredientMatcher.normalize(b.name)));
        return items;
      });

  Future<void> save(String familyId, RecurringItem item) =>
      _items(familyId).doc(item.id.isEmpty ? null : item.id).set(item.toFirestore());

  Future<void> delete(String familyId, String id) => _items(familyId).doc(id).delete();

  /// Une transaction : deux telephones ouverts en meme temps n'ajoutent
  /// l'article qu'une fois.
  Future<void> addDue(String familyId, RecurringItem item, DateTime now,
      {required bool alreadyListed}) {
    final doc = _items(familyId).doc(item.id);
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(doc);
      if (!snapshot.exists) return;
      final current = RecurringItem.fromFirestore(snapshot);
      if (!current.isDue(now)) return;
      if (!alreadyListed) {
        transaction.set(
          _firestore.collection('families').doc(familyId).collection('shopping').doc(),
          {
            'name': current.name,
            'category': ShoppingItem.detectCategory(current.name).name,
            'quantity': current.quantity,
            'unit': current.unit,
            'isChecked': false,
            'addedAt': FieldValue.serverTimestamp(),
            'addedBy': null,
          },
        );
      }
      transaction.update(
          doc, {'nextDate': Timestamp.fromDate(dayOf(current.dateAfter(now)))});
    });
  }
}
