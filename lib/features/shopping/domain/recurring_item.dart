import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/utils/dates.dart';

/// Article remis tout seul sur la liste a intervalle regulier
class RecurringItem {
  final String id;
  final String name;
  final double? quantity;
  final String? unit;
  final int everyWeeks;
  final DateTime nextDate;

  const RecurringItem({
    required this.id,
    required this.name,
    this.quantity,
    this.unit,
    required this.everyWeeks,
    required this.nextDate,
  });

  bool isDue(DateTime now) => daysBetween(nextDate, now) >= 0;

  /// Prochaine date apres aujourd'hui, au meme jour de la semaine. Les
  /// passages manques ne s'accumulent pas.
  DateTime dateAfter(DateTime now) {
    final step = 7 * everyWeeks;
    final late = daysBetween(nextDate, now);
    if (late < 0) return nextDate;
    return addDays(nextDate, (late ~/ step + 1) * step);
  }

  String get repeatText =>
      everyWeeks == 1 ? 'Chaque semaine' : 'Toutes les $everyWeeks semaines';

  Map<String, dynamic> toFirestore() => {
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'everyWeeks': everyWeeks,
        'nextDate': Timestamp.fromDate(nextDate),
      };

  factory RecurringItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final weeks = (data['everyWeeks'] as num?)?.toInt() ?? 1;
    return RecurringItem(
      id: doc.id,
      name: data['name'] ?? '',
      quantity: (data['quantity'] as num?)?.toDouble(),
      unit: data['unit'] as String?,
      everyWeeks: weeks < 1 ? 1 : weeks,
      nextDate: (data['nextDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
