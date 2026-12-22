import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/presentation/screens/sitter_sheet_screen.dart';
import '../../../family/domain/family_member.dart';
import '../../../family/domain/member_colors.dart';
import '../../data/wallet_repository.dart';
import '../../domain/health_entry.dart';
import '../../domain/household_document.dart' show calendarDaysBetween, formatDaysLeft;
import '../widgets/wallet_widgets.dart';
import 'health_entry_form_screen.dart';
import 'health_profile_form_screen.dart';

IconData healthEntryIcon(HealthEntryType type) {
  return switch (type) {
    HealthEntryType.vaccine => Icons.vaccines_outlined,
    HealthEntryType.checkup => Icons.fact_check_outlined,
    HealthEntryType.illness => Icons.sick_outlined,
    HealthEntryType.medication => Icons.medication_outlined,
    HealthEntryType.measure => Icons.straighten,
    HealthEntryType.other => Icons.notes,
  };
}

/// Membre affiche dans l'onglet sante (partage avec le bouton d'ajout).
final healthSelectedMemberProvider = StateProvider<String?>((ref) => null);

/// Membre effectivement selectionne : le choix de l'utilisateur, sinon
/// le premier enfant, sinon le premier membre.
FamilyMember? resolveHealthMember(List<FamilyMember> members, String? selectedId) {
  if (members.isEmpty) return null;
  for (final m in members) {
    if (m.id == selectedId) return m;
  }
  final sorted = [...members]..sort((a, b) => a.joinedAt.compareTo(b.joinedAt));
  for (final m in sorted) {
    if (m.isKid) return m;
  }
  return sorted.first;
}

/// Onglet du carnet de sante.
class HealthTab extends ConsumerWidget {
  const HealthTab({super.key});

  static void openEntryForm(
    BuildContext context, {
    required String memberId,
    HealthEntry? entry,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HealthEntryFormScreen(memberId: memberId, entry: entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(familyMembersProvider);
    final entriesAsync = ref.watch(healthEntriesProvider);
    final selectedId = ref.watch(healthSelectedMemberProvider);

    if (membersAsync.isLoading || entriesAsync.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (entriesAsync.hasError) {
      return Center(child: Text('Erreur : ${entriesAsync.error}'));
    }
    final members = membersAsync.value ?? const <FamilyMember>[];
    final member = resolveHealthMember(members, selectedId);
    if (member == null) {
      return const Center(child: Text('Aucun membre dans la famille'));
    }

    final now = DateTime.now();
    final entries =
        (entriesAsync.value ?? const <HealthEntry>[]).where((e) => e.memberId == member.id).toList();
    final upcoming = entries
        .where((e) => e.nextDate != null && calendarDaysBetween(now, e.nextDate!) >= 0)
        .toList()
      ..sort((a, b) => a.nextDate!.compareTo(b.nextDate!));

    // Enfants d'abord : ce sont eux que l'on consulte le plus ici.
    final ordered = [...members]
      ..sort((a, b) {
        if (a.isKid != b.isKid) return a.isKid ? -1 : 1;
        return a.joinedAt.compareTo(b.joinedAt);
      });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final m in ordered)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: MemberDot(color: MemberColors.of(m, members)),
                    showCheckmark: false,
                    label: Text(m.name),
                    selected: m.id == member.id,
                    onSelected: (_) =>
                        ref.read(healthSelectedMemberProvider.notifier).state = m.id,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _ProfileCard(member: member, color: MemberColors.of(member, members)),
        if (members.any((m) => m.isKid)) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SitterSheetScreen()),
            ),
            icon: const Icon(Icons.child_care),
            label: const Text('Fiche baby-sitter'),
          ),
        ],
        if (upcoming.isNotEmpty) ...[
          const _SectionTitle('À prévoir'),
          for (final e in upcoming)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(Icons.event_outlined, color: context.colorPrimary),
                title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${formatDate(e.nextDate!)} · ${formatDaysLeft(calendarDaysBetween(now, e.nextDate!))}',
                ),
                onTap: () => openEntryForm(context, memberId: member.id, entry: e),
              ),
            ),
        ],
        const _SectionTitle('Historique'),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Rien pour le moment. Ajoutez un vaccin, un contrôle ou une mesure avec le bouton « Ajouter ».',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.colorTextSecondary),
            ),
          ),
        for (final e in entries)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(healthEntryIcon(e.type), color: context.colorTextSecondary),
              title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(_entrySubtitle(e)),
              onTap: () => openEntryForm(context, memberId: member.id, entry: e),
            ),
          ),
      ],
    );
  }

  static String _entrySubtitle(HealthEntry e) {
    final parts = <String>[
      formatDate(e.date),
      if (e.title != e.type.label) e.type.label,
    ];
    if (e.heightCm != null) parts.add('${_num(e.heightCm!)} cm');
    if (e.weightKg != null) parts.add('${_num(e.weightKg!)} kg');
    return parts.join(' · ');
  }

  static String _num(double v) {
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final FamilyMember member;
  final Color color;

  const _ProfileCard({required this.member, required this.color});

  @override
  Widget build(BuildContext context) {
    String? filled(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

    final rows = <(String, String)>[
      if (member.birthDate != null)
        ('Naissance', '${formatDate(member.birthDate!)} · ${formatAge(member.birthDate!)}'),
      if (filled(member.doctor) != null) ('Médecin', filled(member.doctor)!),
      if (filled(member.insuranceNumber) != null)
        ("N° d'assuré", filled(member.insuranceNumber)!),
      if (filled(member.bloodType) != null) ('Groupe sanguin', filled(member.bloodType)!),
      if (filled(member.clothesSize) != null) ('Taille habits', filled(member.clothesSize)!),
      if (filled(member.shoeSize) != null) ('Pointure', filled(member.shoeSize)!),
      if (filled(member.sitterNote) != null) ('Baby-sitter', filled(member.sitterNote)!),
      if (member.allergies.isNotEmpty)
        ('Allergies', member.allergies.map((a) => a.replaceAll('_', ' ')).join(', ')),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                MemberDot(color: color, size: 12),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    member.name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Modifier la fiche',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HealthProfileFormScreen(member: member),
                    ),
                  ),
                ),
              ],
            ),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  'Complétez la fiche : date de naissance, médecin, numéro d\'assuré.',
                  style: TextStyle(color: context.colorTextSecondary),
                ),
              ),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 116,
                      child: Text(label, style: TextStyle(color: context.colorTextSecondary)),
                    ),
                    Expanded(child: SelectableText(value)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
