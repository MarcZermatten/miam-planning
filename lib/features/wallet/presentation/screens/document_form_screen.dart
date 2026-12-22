import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/notification_service.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/domain/family_member.dart';
import '../../data/wallet_repository.dart';
import '../../domain/household_document.dart';
import '../widgets/wallet_widgets.dart';

/// Demande l'autorisation d'afficher des notifications (rappels).
Future<void> ensureReminderPermission(WidgetRef ref) async {
  try {
    final notifications = ref.read(notificationServiceProvider);
    await notifications.initialize();
    await notifications.requestPermissions();
  } catch (_) {
    // Sans notifications, l'echeance reste visible dans l'application.
  }
}

/// Creation ou modification d'un document a echeance.
class DocumentFormScreen extends ConsumerStatefulWidget {
  final HouseholdDocument? document;
  const DocumentFormScreen({super.key, this.document});

  @override
  ConsumerState<DocumentFormScreen> createState() => _DocumentFormScreenState();
}

class _DocumentFormScreenState extends ConsumerState<DocumentFormScreen> {
  static const _reminderChoices = <int, String>{
    7: '1 semaine avant',
    14: '2 semaines avant',
    30: '1 mois avant',
    60: '2 mois avant',
    90: '3 mois avant',
    180: '6 mois avant',
  };

  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final TextEditingController _title;
  late final TextEditingController _number;
  late final TextEditingController _note;
  late DocumentCategory _category;
  String? _memberId;
  DateTime? _expiry;
  late int _reminderDays;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final doc = widget.document;
    _title = TextEditingController(text: doc?.title ?? '');
    _number = TextEditingController(text: doc?.number ?? '');
    _note = TextEditingController(text: doc?.note ?? '');
    _category = doc?.category ?? DocumentCategory.identity;
    _memberId = doc?.memberId;
    _expiry = doc?.expiryDate;
    final days = doc?.reminderDays ?? 30;
    _reminderDays = _reminderChoices.containsKey(days) ? days : 30;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _title.dispose();
    _number.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _clean(TextEditingController c) {
    final text = c.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      // Les champs obligatoires sont en haut : on y ramene l'utilisateur.
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      return;
    }
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    setState(() => _saving = true);
    final document = HouseholdDocument(
      id: widget.document?.id ?? '',
      title: _title.text.trim(),
      category: _category,
      memberId: _memberId,
      number: _clean(_number),
      expiryDate: _expiry,
      reminderDays: _reminderDays,
      note: _clean(_note),
      createdAt: widget.document?.createdAt ?? DateTime.now(),
    );
    try {
      if (_expiry != null) await ensureReminderPermission(ref);
      await ref.read(walletRepositoryProvider).saveDocument(familyId, document);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Enregistrement impossible : $e')),
      );
    }
  }

  Future<void> _delete() async {
    final doc = widget.document;
    if (doc == null) return;
    final ok = await confirmDelete(context, 'Le document « ${doc.title} »');
    if (!ok || !mounted) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    Navigator.of(context).pop();
    await ref.read(walletRepositoryProvider).deleteDocument(familyId, doc.id);
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(familyMembersProvider).value ?? const <FamilyMember>[];
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.document == null ? 'Nouveau document' : 'Modifier le document'),
        actions: [
          if (widget.document != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Supprimer',
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom du document',
                hintText: "Ex. Carte d'identité, demi-tarif",
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Indiquez un nom' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<DocumentCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: [
                for (final c in DocumentCategory.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (c) {
                if (c != null) setState(() => _category = c);
              },
            ),
            const FormSectionLabel('Concerne'),
            MemberPicker(
              members: members,
              selectedId: _memberId,
              onChanged: (id) => setState(() => _memberId = id),
            ),
            const SizedBox(height: 20),
            DateField(
              label: "Date d'échéance",
              value: _expiry,
              firstDate: DateTime(now.year - 5),
              lastDate: DateTime(now.year + 30),
              onChanged: (d) => setState(() => _expiry = d),
            ),
            if (_expiry != null) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _reminderDays,
                decoration: const InputDecoration(
                  labelText: 'Rappel',
                  prefixIcon: Icon(Icons.notifications_outlined),
                ),
                items: [
                  for (final entry in _reminderChoices.entries)
                    DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                ],
                onChanged: (d) {
                  if (d != null) setState(() => _reminderDays = d);
                },
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _number,
              decoration: const InputDecoration(labelText: 'Numéro (facultatif)'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (facultatif)'),
              maxLines: 3,
              minLines: 1,
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
