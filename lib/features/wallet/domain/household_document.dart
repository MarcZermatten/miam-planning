import 'package:cloud_firestore/cloud_firestore.dart';

enum DocumentCategory {
  identity("Pièce d'identité"),
  transport('Transport'),
  insurance('Assurance'),
  health('Santé'),
  vehicle('Véhicule'),
  warranty('Garantie'),
  subscription('Abonnement'),
  other('Autre');

  final String label;
  const DocumentCategory(this.label);

  static DocumentCategory fromName(String? name) {
    return DocumentCategory.values.firstWhere(
      (c) => c.name == name,
      orElse: () => DocumentCategory.other,
    );
  }
}

enum ExpiryStatus { none, ok, soon, expired }

/// Nombre de jours calendaires entre deux dates (heures ignorees).
int calendarDaysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Document du foyer avec echeance eventuelle (carte d'identite,
/// abonnement, assurance, garantie...).
class HouseholdDocument {
  final String id;
  final String title;
  final DocumentCategory category;
  final String? memberId; // null = toute la famille
  final String? number;
  final DateTime? expiryDate;
  final int reminderDays; // rappel X jours avant l'echeance
  final String? note;
  final DateTime createdAt;

  const HouseholdDocument({
    required this.id,
    required this.title,
    required this.category,
    this.memberId,
    this.number,
    this.expiryDate,
    this.reminderDays = 30,
    this.note,
    required this.createdAt,
  });

  /// Jours restants avant l'echeance (negatif si depassee).
  int? daysLeft(DateTime now) {
    if (expiryDate == null) return null;
    return calendarDaysBetween(now, expiryDate!);
  }

  ExpiryStatus status(DateTime now) {
    final days = daysLeft(now);
    if (days == null) return ExpiryStatus.none;
    if (days < 0) return ExpiryStatus.expired;
    if (days <= reminderDays) return ExpiryStatus.soon;
    return ExpiryStatus.ok;
  }

  /// Date du rappel (a 9h), ou null sans echeance.
  DateTime? get reminderDate {
    if (expiryDate == null) return null;
    final d = expiryDate!;
    return DateTime(d.year, d.month, d.day - reminderDays, 9);
  }

  factory HouseholdDocument.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return HouseholdDocument(
      id: doc.id,
      title: data['title'] ?? '',
      category: DocumentCategory.fromName(data['category'] as String?),
      memberId: data['memberId'] as String?,
      number: data['number'] as String?,
      expiryDate: (data['expiryDate'] as Timestamp?)?.toDate(),
      reminderDays: data['reminderDays'] as int? ?? 30,
      note: data['note'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'category': category.name,
      'memberId': memberId,
      'number': number,
      'expiryDate': expiryDate != null ? Timestamp.fromDate(expiryDate!) : null,
      'reminderDays': reminderDays,
      'note': note,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// Trie les documents : echeance la plus proche d'abord, sans echeance a la fin.
List<HouseholdDocument> sortDocumentsByExpiry(List<HouseholdDocument> docs) {
  final sorted = [...docs];
  sorted.sort((a, b) {
    if (a.expiryDate == null && b.expiryDate == null) {
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
    if (a.expiryDate == null) return 1;
    if (b.expiryDate == null) return -1;
    return a.expiryDate!.compareTo(b.expiryDate!);
  });
  return sorted;
}

/// Texte court decrivant l'echeance ("dans 12 j", "expiré depuis 3 j").
String formatDaysLeft(int days) {
  if (days == 0) return "aujourd'hui";
  if (days == 1) return 'demain';
  if (days == -1) return 'expiré hier';
  if (days < 0) return 'expiré depuis ${_span(-days)}';
  return 'dans ${_span(days)}';
}

String _span(int days) {
  if (days < 60) return '$days j';
  if (days < 730) return '${days ~/ 30} mois';
  return '${days ~/ 365} ans';
}
