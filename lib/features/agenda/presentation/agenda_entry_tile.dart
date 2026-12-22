import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../family/data/family_repository.dart';
import '../../family/domain/member_colors.dart';
import '../../tasks/presentation/task_actions.dart';
import '../domain/agenda_entry.dart';

/// Couleur d'une ligne : celle du membre concerne, sinon celle du type
Color agendaColor(BuildContext context, WidgetRef ref, AgendaEntry entry) {
  if (entry.colorValue != null) return Color(entry.colorValue!);
  final members = ref.watch(familyMembersProvider).value ?? const [];
  if (entry.memberIds.length == 1) {
    for (final m in members) {
      if (m.id == entry.memberIds.first) return MemberColors.of(m, members);
    }
  }
  return switch (entry.kind) {
    AgendaKind.waste => switch (entry.title) {
        'Déchets organiques' => const Color(0xFF8D6E63),
        'Papier et carton' => const Color(0xFF90A4AE),
        _ => AppColors.success,
      },
    AgendaKind.deadline || AgendaKind.health => AppColors.warning,
    _ => context.colorPrimary,
  };
}

/// Une ligne de l'agenda, sur l'accueil comme dans l'agenda
class AgendaEntryTile extends ConsumerWidget {
  final AgendaEntry entry;
  final VoidCallback? onTap;

  const AgendaEntryTile({super.key, required this.entry, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(familyMembersProvider).value ?? const [];
    final names = [
      for (final m in members)
        if (entry.memberIds.contains(m.id)) m.name,
    ];
    final isBirthday = entry.kind == AgendaKind.birthday;
    final details = [
      if (entry.timeText != null) entry.timeText!,
      if (entry.detail != null) entry.detail!,
      if (names.isNotEmpty && !isBirthday) names.join(', '),
    ].join(' · ');

    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      leading: Icon(
        switch (entry.kind) {
          AgendaKind.birthday => Icons.cake_outlined,
          AgendaKind.waste => Icons.delete_outline,
          AgendaKind.event => Icons.event_outlined,
          AgendaKind.phone => Icons.smartphone,
          AgendaKind.deadline => Icons.assignment_late_outlined,
          AgendaKind.health => Icons.medical_services_outlined,
          AgendaKind.task => Icons.radio_button_unchecked,
        },
        color: agendaColor(context, ref, entry),
      ),
      title: Text(
        entry.title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      subtitle: details.isEmpty
          ? null
          : Text(details, style: TextStyle(color: context.colorTextSecondary)),
      trailing: entry.task == null
          ? null
          : IconButton(
              icon: const Icon(Icons.check),
              tooltip: 'Marquer comme fait',
              onPressed: () => completeTask(context, ref, entry.task!),
            ),
      onTap: onTap,
    );
  }
}
