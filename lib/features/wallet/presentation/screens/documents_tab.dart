import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/domain/family_member.dart';
import '../../../family/domain/member_colors.dart';
import '../../data/wallet_repository.dart';
import '../../domain/household_document.dart';
import '../widgets/wallet_widgets.dart';
import 'document_form_screen.dart';

IconData documentCategoryIcon(DocumentCategory category) {
  return switch (category) {
    DocumentCategory.identity => Icons.badge_outlined,
    DocumentCategory.transport => Icons.train_outlined,
    DocumentCategory.insurance => Icons.shield_outlined,
    DocumentCategory.health => Icons.medical_services_outlined,
    DocumentCategory.vehicle => Icons.directions_car_outlined,
    DocumentCategory.warranty => Icons.receipt_long_outlined,
    DocumentCategory.subscription => Icons.autorenew,
    DocumentCategory.other => Icons.description_outlined,
  };
}

/// Onglet des documents a echeance.
class DocumentsTab extends ConsumerStatefulWidget {
  const DocumentsTab({super.key});

  static void openForm(BuildContext context, {HouseholdDocument? document}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DocumentFormScreen(document: document)),
    );
  }

  @override
  ConsumerState<DocumentsTab> createState() => _DocumentsTabState();
}

class _DocumentsTabState extends ConsumerState<DocumentsTab> {
  /// null = tous ; '' = documents de la famille ; sinon id du membre
  String? _filter;

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(householdDocumentsProvider);
    final members = ref.watch(familyMembersProvider).value ?? const <FamilyMember>[];

    return docsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Erreur : $e')),
      data: (docs) {
        if (docs.isEmpty) {
          return WalletEmptyState(
            icon: Icons.folder_open_outlined,
            title: 'Aucun document',
            message:
                "Cartes d'identité, abonnements, assurances, garanties : notez l'échéance, Popote vous prévient à temps.",
            actionLabel: 'Ajouter un document',
            onAction: () => DocumentsTab.openForm(context),
          );
        }

        final visible = docs.where((d) {
          if (_filter == null) return true;
          if (_filter == '') return d.memberId == null;
          return d.memberId == _filter;
        }).toList();
        final now = DateTime.now();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('Tous', null),
                  _filterChip('Famille', ''),
                  for (final m in sortedMembers(members))
                    _filterChip(m.name, m.id, color: MemberColors.of(m, members)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Text(
                  'Aucun document pour ce filtre.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colorTextSecondary),
                ),
              ),
            for (final doc in visible)
              DocumentTile(
                document: doc,
                now: now,
                members: members,
                onTap: () => DocumentsTab.openForm(context, document: doc),
              ),
          ],
        );
      },
    );
  }

  Widget _filterChip(String label, String? value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: color != null ? MemberDot(color: color) : null,
        showCheckmark: color == null,
        label: Text(label),
        selected: _filter == value,
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }
}

class DocumentTile extends StatelessWidget {
  final HouseholdDocument document;
  final DateTime now;
  final List<FamilyMember> members;
  final VoidCallback onTap;

  const DocumentTile({
    super.key,
    required this.document,
    required this.now,
    required this.members,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    FamilyMember? member;
    for (final m in members) {
      if (m.id == document.memberId) member = m;
    }
    final status = document.status(now);
    final days = document.daysLeft(now);

    final subtitleParts = <String>[
      document.category.label,
      if (member != null) member.name,
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          documentCategoryIcon(document.category),
          color: member != null
              ? MemberColors.of(member, members)
              : context.colorTextSecondary,
        ),
        title: Text(
          document.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitleParts.join(' · ')),
        trailing: days == null
            ? null
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDate(document.expiryDate!),
                    style: TextStyle(fontSize: 13, color: context.colorTextSecondary),
                  ),
                  const SizedBox(height: 4),
                  ExpiryBadge(status: status, days: days),
                ],
              ),
      ),
    );
  }
}

/// Pastille d'echeance : rouge si depassee, orange si proche.
class ExpiryBadge extends StatelessWidget {
  final ExpiryStatus status;
  final int days;

  const ExpiryBadge({super.key, required this.status, required this.days});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    final (Color fg, Color bg) = switch (status) {
      ExpiryStatus.expired => (
          dark ? const Color(0xFFFF8A80) : const Color(0xFFB71C1C),
          AppColors.error.withValues(alpha: dark ? 0.22 : 0.12),
        ),
      ExpiryStatus.soon => (
          dark ? const Color(0xFFFFCC80) : const Color(0xFF9A5B00),
          AppColors.warning.withValues(alpha: dark ? 0.22 : 0.16),
        ),
      _ => (context.colorTextSecondary, Colors.transparent),
    };
    return Container(
      padding: status == ExpiryStatus.ok
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        formatDaysLeft(days),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
