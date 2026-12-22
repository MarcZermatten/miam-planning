import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../family/domain/family_member.dart';
import '../../../family/domain/member_colors.dart';

/// Date au format suisse : 03.11.2026
String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Membres tries : adultes d'abord, puis enfants, par anciennete.
List<FamilyMember> sortedMembers(List<FamilyMember> members) {
  final sorted = [...members];
  sorted.sort((a, b) {
    if (a.isKid != b.isKid) return a.isKid ? 1 : -1;
    return a.joinedAt.compareTo(b.joinedAt);
  });
  return sorted;
}

/// Pastille de couleur d'un membre.
class MemberDot extends StatelessWidget {
  final Color color;
  final double size;
  const MemberDot({super.key, required this.color, this.size = 10});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Choix d'un membre (ou de toute la famille quand [allowFamily]).
class MemberPicker extends StatelessWidget {
  final List<FamilyMember> members;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final bool allowFamily;
  final String familyLabel;

  const MemberPicker({
    super.key,
    required this.members,
    required this.selectedId,
    required this.onChanged,
    this.allowFamily = true,
    this.familyLabel = 'Famille',
  });

  @override
  Widget build(BuildContext context) {
    final sorted = sortedMembers(members);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        if (allowFamily)
          ChoiceChip(
            label: Text(familyLabel),
            selected: selectedId == null,
            onSelected: (_) => onChanged(null),
          ),
        for (final m in sorted)
          ChoiceChip(
            avatar: MemberDot(color: MemberColors.of(m, members)),
            showCheckmark: false,
            label: Text(m.name),
            selected: selectedId == m.id,
            onSelected: (_) => onChanged(m.id),
          ),
      ],
    );
  }
}

/// Titre de section dans un formulaire.
class FormSectionLabel extends StatelessWidget {
  final String text;
  const FormSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.colorTextSecondary,
        ),
      ),
    );
  }
}

/// Champ de date : affiche la date choisie, ouvre le calendrier au toucher.
class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final bool clearable;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.clearable = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final now = DateTime.now();
        var initial = value ?? now;
        if (initial.isBefore(firstDate)) initial = firstDate;
        if (initial.isAfter(lastDate)) initial = lastDate;
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: firstDate,
          lastDate: lastDate,
        );
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.event_outlined),
          suffixIcon: clearable && value != null
              ? IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Effacer la date',
                  onPressed: () => onChanged(null),
                )
              : null,
        ),
        child: Text(
          value != null ? formatDate(value!) : 'Aucune',
          style: TextStyle(
            color: value != null ? context.colorTextPrimary : context.colorTextHint,
          ),
        ),
      ),
    );
  }
}

/// Etat vide d'un onglet.
class WalletEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  const WalletEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: context.colorTextHint),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: TextStyle(color: context.colorTextSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Demande de confirmation avant suppression.
Future<bool> confirmDelete(BuildContext context, String what) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Supprimer ?'),
      content: Text('$what sera supprimé pour toute la famille.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Supprimer'),
        ),
      ],
    ),
  );
  return result ?? false;
}
