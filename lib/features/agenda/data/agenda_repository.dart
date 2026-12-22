import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../family/data/family_repository.dart';
import '../../tasks/data/task_repository.dart';
import '../../wallet/data/wallet_repository.dart';
import '../domain/agenda_entry.dart';
import '../domain/family_event.dart';
import '../domain/waste_calendar.dart';
import 'phone_calendar.dart';

final agendaRepositoryProvider = Provider<AgendaRepository>(
    (ref) => AgendaRepository(ref.watch(firestoreProvider)));

final familyEventsProvider = StreamProvider<List<FamilyEvent>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value(const []);
  return ref.watch(agendaRepositoryProvider).watchEvents(familyId);
});

final wasteSectorProvider = Provider<WasteSector?>((ref) => WasteSector.fromName(
    ref.watch(currentFamilyProvider).value?.settings.wasteSector));

/// Toutes les sources de l'agenda ; chacune arrive quand elle est prete
final agendaSourcesProvider = Provider<AgendaSources>((ref) => AgendaSources(
      events: ref.watch(familyEventsProvider).value ?? const [],
      phoneEvents: ref.watch(phoneEventsProvider).value ?? const [],
      tasks: ref.watch(householdTasksProvider).value ?? const [],
      documents: ref.watch(householdDocumentsProvider).value ?? const [],
      healthEntries: ref.watch(healthEntriesProvider).value ?? const [],
      members: ref.watch(familyMembersProvider).value ?? const [],
      wasteSector: ref.watch(wasteSectorProvider),
    ));

class AgendaRepository {
  final FirebaseFirestore _firestore;

  AgendaRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _events(String familyId) =>
      _firestore.collection('families').doc(familyId).collection('events');

  Stream<List<FamilyEvent>> watchEvents(String familyId) => _events(familyId)
      .snapshots()
      .map((s) => s.docs.map(FamilyEvent.fromFirestore).toList());

  /// Cree l'evenement si son id est vide, sinon le remplace
  Future<void> save(String familyId, FamilyEvent event) =>
      _events(familyId).doc(event.id.isEmpty ? null : event.id).set(event.toFirestore());

  Future<void> delete(String familyId, String eventId) =>
      _events(familyId).doc(eventId).delete();
}
