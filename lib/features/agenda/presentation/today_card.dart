import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../routing/app_router.dart';
import '../data/agenda_repository.dart';
import '../domain/agenda_entry.dart';
import '../domain/swiss_calendar.dart';
import 'agenda_entry_tile.dart';

/// Aujourd'hui et demain sur l'accueil. Les echeances du portefeuille ont
/// deja leur carte : elles ne sont pas repetees ici.
class TodayCard extends ConsumerWidget {
  const TodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(agendaSourcesProvider);
    final now = DateTime.now();
    List<AgendaEntry> entriesOn(DateTime day) => sources
        .on(day, now: now)
        .where((e) => e.kind != AgendaKind.deadline && e.kind != AgendaKind.health)
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRoutes.agenda),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (day, label) in [
                  (dayOf(now), "Aujourd'hui"),
                  (addDays(now, 1), 'Demain'),
                ]) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: Text(
                      [label, ?holidayName(day)].join(' · '),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (entriesOn(day).isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                      child: Text('Rien de prévu',
                          style: TextStyle(color: context.colorTextSecondary)),
                    )
                  else
                    for (final entry in entriesOn(day)) AgendaEntryTile(entry: entry),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
