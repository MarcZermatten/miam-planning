import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../routing/app_router.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/domain/family_member.dart';
import '../../data/wallet_repository.dart';
import '../../domain/health_entry.dart';
import '../../domain/household_document.dart';
import '../screens/documents_tab.dart';
import 'wallet_widgets.dart';

/// Echeance a signaler sur l'accueil.
class Deadline {
  final String title;
  final String? who;
  final DateTime date;
  final int days;
  final ExpiryStatus status;
  final bool isHealth;

  const Deadline({
    required this.title,
    required this.who,
    required this.date,
    required this.days,
    required this.status,
    required this.isHealth,
  });
}

/// Echeances a signaler : documents expires ou dans leur fenetre de
/// rappel, et rendez-vous de sante dans les 30 jours.
List<Deadline> collectDeadlines({
  required DateTime now,
  required List<HouseholdDocument> documents,
  required List<HealthEntry> healthEntries,
  required List<FamilyMember> members,
}) {
  String? name(String? id) {
    for (final m in members) {
      if (m.id == id) return m.name;
    }
    return null;
  }

  final result = <Deadline>[];
  for (final doc in documents) {
    final status = doc.status(now);
    if (status != ExpiryStatus.expired && status != ExpiryStatus.soon) continue;
    result.add(Deadline(
      title: doc.title,
      who: name(doc.memberId),
      date: doc.expiryDate!,
      days: doc.daysLeft(now)!,
      status: status,
      isHealth: false,
    ));
  }
  for (final entry in healthEntries) {
    final next = entry.nextDate;
    if (next == null) continue;
    final days = calendarDaysBetween(now, next);
    if (days < 0 || days > 30) continue;
    result.add(Deadline(
      title: entry.title,
      who: name(entry.memberId),
      date: next,
      days: days,
      status: ExpiryStatus.soon,
      isHealth: true,
    ));
  }
  result.sort((a, b) => a.date.compareTo(b.date));
  return result;
}

/// Carte de l'accueil listant les echeances proches. Invisible s'il n'y en a pas.
class DeadlinesCard extends ConsumerWidget {
  const DeadlinesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(householdDocumentsProvider).value ?? const [];
    final entries = ref.watch(healthEntriesProvider).value ?? const [];
    final members = ref.watch(familyMembersProvider).value ?? const [];

    final deadlines = collectDeadlines(
      now: DateTime.now(),
      documents: documents,
      healthEntries: entries,
      members: members,
    );
    if (deadlines.isEmpty) return const SizedBox.shrink();

    const maxShown = 4;
    final shown = deadlines.take(maxShown).toList();
    final hidden = deadlines.length - shown.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Échéances',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final d in shown)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      d.isHealth ? Icons.medical_services_outlined : Icons.event_outlined,
                      color: context.colorTextSecondary,
                    ),
                    title: Text(
                      d.title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      [if (d.who != null) d.who!, formatDate(d.date)].join(' · '),
                    ),
                    trailing: ExpiryBadge(status: d.status, days: d.days),
                    onTap: () => context.push(
                      '${AppRoutes.wallet}?tab=${d.isHealth ? 2 : 1}',
                    ),
                  ),
                if (hidden > 0)
                  ListTile(
                    dense: true,
                    title: Text(
                      hidden == 1 ? '1 autre échéance' : '$hidden autres échéances',
                      style: TextStyle(color: context.colorTextSecondary),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('${AppRoutes.wallet}?tab=1'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
