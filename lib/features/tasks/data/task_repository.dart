import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../family/data/family_repository.dart';
import '../domain/household_task.dart';

final taskRepositoryProvider =
    Provider<TaskRepository>((ref) => TaskRepository(ref.watch(firestoreProvider)));

final householdTasksProvider = StreamProvider<List<HouseholdTask>>((ref) {
  final familyId = ref.watch(currentFamilyIdProvider);
  if (familyId == null) return Stream.value(const []);
  return ref.watch(taskRepositoryProvider).watchTasks(familyId);
});

class TaskRepository {
  final FirebaseFirestore _firestore;

  TaskRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> _tasks(String familyId) =>
      _firestore.collection('families').doc(familyId).collection('tasks');

  Stream<List<HouseholdTask>> watchTasks(String familyId) => _tasks(familyId)
      .snapshots()
      .map((s) => s.docs.map(HouseholdTask.fromFirestore).toList());

  /// Cree la tache si son id est vide, sinon la remplace
  Future<void> save(String familyId, HouseholdTask task) =>
      _tasks(familyId).doc(task.id.isEmpty ? null : task.id).set(task.toFirestore());

  Future<void> delete(String familyId, String taskId) =>
      _tasks(familyId).doc(taskId).delete();
}
