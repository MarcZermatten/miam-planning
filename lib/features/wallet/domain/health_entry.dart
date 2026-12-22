import 'package:cloud_firestore/cloud_firestore.dart';

enum HealthEntryType {
  vaccine('Vaccin'),
  checkup('Contrôle'),
  illness('Maladie'),
  medication('Médicament'),
  measure('Taille et poids'),
  other('Autre');

  final String label;
  const HealthEntryType(this.label);

  static HealthEntryType fromName(String? name) {
    return HealthEntryType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => HealthEntryType.other,
    );
  }
}

/// Entree du carnet de sante d'un membre.
class HealthEntry {
  final String id;
  final String memberId;
  final HealthEntryType type;
  final String title;
  final DateTime date;
  final String? note;
  final double? heightCm;
  final double? weightKg;
  final DateTime? nextDate; // prochain rappel / rendez-vous a prevoir
  final DateTime createdAt;

  const HealthEntry({
    required this.id,
    required this.memberId,
    required this.type,
    required this.title,
    required this.date,
    this.note,
    this.heightCm,
    this.weightKg,
    this.nextDate,
    required this.createdAt,
  });

  /// Date de notification du prochain rappel : une semaine avant, a 9h.
  DateTime? get reminderDate {
    if (nextDate == null) return null;
    final d = nextDate!;
    return DateTime(d.year, d.month, d.day - 7, 9);
  }

  factory HealthEntry.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return HealthEntry(
      id: doc.id,
      memberId: data['memberId'] ?? '',
      type: HealthEntryType.fromName(data['type'] as String?),
      title: data['title'] ?? '',
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      note: data['note'] as String?,
      heightCm: (data['heightCm'] as num?)?.toDouble(),
      weightKg: (data['weightKg'] as num?)?.toDouble(),
      nextDate: (data['nextDate'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'memberId': memberId,
      'type': type.name,
      'title': title,
      'date': Timestamp.fromDate(date),
      'note': note,
      'heightCm': heightCm,
      'weightKg': weightKg,
      'nextDate': nextDate != null ? Timestamp.fromDate(nextDate!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
