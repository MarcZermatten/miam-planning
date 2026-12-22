import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../family/data/family_repository.dart';
import '../domain/health_entry.dart';
import '../domain/household_document.dart';
import '../domain/loyalty_card.dart';

final walletRepositoryProvider = Provider<WalletRepository>((ref) {
  return WalletRepository(ref.watch(firestoreProvider));
});

final loyaltyCardsProvider = StreamProvider<List<LoyaltyCard>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value([]);
  return ref.watch(walletRepositoryProvider).watchCards(familyId);
});

final householdDocumentsProvider = StreamProvider<List<HouseholdDocument>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value([]);
  return ref.watch(walletRepositoryProvider).watchDocuments(familyId);
});

final healthEntriesProvider = StreamProvider<List<HealthEntry>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value([]);
  return ref.watch(walletRepositoryProvider).watchHealthEntries(familyId);
});

/// Cartes de fidelite, documents et carnet de sante de la famille.
/// Le tri se fait cote client : les volumes sont petits et cela evite
/// de creer des index Firestore.
class WalletRepository {
  final FirebaseFirestore _firestore;

  WalletRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _col(String familyId, String name) {
    return _firestore.collection('families').doc(familyId).collection(name);
  }

  // --- Cartes de fidelite ---

  Stream<List<LoyaltyCard>> watchCards(String familyId) {
    return _col(familyId, 'loyaltyCards').snapshots().map((snapshot) {
      final cards = snapshot.docs.map(LoyaltyCard.fromFirestore).toList();
      cards.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return cards;
    });
  }

  /// Cree la carte si son id est vide, sinon la met a jour.
  Future<void> saveCard(String familyId, LoyaltyCard card) async {
    final col = _col(familyId, 'loyaltyCards');
    if (card.id.isEmpty) {
      await col.add(card.toFirestore());
    } else {
      await col.doc(card.id).set(card.toFirestore());
    }
  }

  Future<void> deleteCard(String familyId, String cardId) {
    return _col(familyId, 'loyaltyCards').doc(cardId).delete();
  }

  // --- Documents ---

  Stream<List<HouseholdDocument>> watchDocuments(String familyId) {
    return _col(familyId, 'documents').snapshots().map((snapshot) {
      return sortDocumentsByExpiry(
        snapshot.docs.map(HouseholdDocument.fromFirestore).toList(),
      );
    });
  }

  Future<void> saveDocument(String familyId, HouseholdDocument document) async {
    final col = _col(familyId, 'documents');
    if (document.id.isEmpty) {
      await col.add(document.toFirestore());
    } else {
      await col.doc(document.id).set(document.toFirestore());
    }
  }

  Future<void> deleteDocument(String familyId, String documentId) {
    return _col(familyId, 'documents').doc(documentId).delete();
  }

  // --- Carnet de sante ---

  Stream<List<HealthEntry>> watchHealthEntries(String familyId) {
    return _col(familyId, 'healthEntries').snapshots().map((snapshot) {
      final entries = snapshot.docs.map(HealthEntry.fromFirestore).toList();
      entries.sort((a, b) => b.date.compareTo(a.date));
      return entries;
    });
  }

  Future<void> saveHealthEntry(String familyId, HealthEntry entry) async {
    final col = _col(familyId, 'healthEntries');
    if (entry.id.isEmpty) {
      await col.add(entry.toFirestore());
    } else {
      await col.doc(entry.id).set(entry.toFirestore());
    }
  }

  Future<void> deleteHealthEntry(String familyId, String entryId) {
    return _col(familyId, 'healthEntries').doc(entryId).delete();
  }
}
