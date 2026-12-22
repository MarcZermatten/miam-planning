import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../family/data/family_repository.dart';
import '../../data/wallet_repository.dart';
import '../../domain/health_entry.dart';
import '../widgets/wallet_widgets.dart';
import 'document_form_screen.dart' show ensureReminderPermission;

/// Lit un nombre saisi avec une virgule ou un point.
double? parseDecimal(String text) {
  final cleaned = text.trim().replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

/// Creation ou modification d'une entree du carnet de sante.
class HealthEntryFormScreen extends ConsumerStatefulWidget {
  final String memberId;
  final HealthEntry? entry;

  const HealthEntryFormScreen({super.key, required this.memberId, this.entry});

  @override
  ConsumerState<HealthEntryFormScreen> createState() => _HealthEntryFormScreenState();
}

class _HealthEntryFormScreenState extends ConsumerState<HealthEntryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final TextEditingController _title;
  late final TextEditingController _note;
  late final TextEditingController _height;
  late final TextEditingController _weight;
  late HealthEntryType _type;
  late DateTime _date;
  DateTime? _nextDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _title = TextEditingController(text: e?.title ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _height = TextEditingController(text: _fmt(e?.heightCm));
    _weight = TextEditingController(text: _fmt(e?.weightKg));
    _type = e?.type ?? HealthEntryType.vaccine;
    _date = e?.date ?? DateTime.now();
    _nextDate = e?.nextDate;
  }

  static String _fmt(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _title.dispose();
    _note.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  String? _validateNumber(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final n = parseDecimal(v);
    if (n == null || n <= 0) return 'Nombre invalide';
    return null;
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
    final isMeasure = _type == HealthEntryType.measure;
    final title = _title.text.trim();
    final note = _note.text.trim();
    final entry = HealthEntry(
      id: widget.entry?.id ?? '',
      memberId: widget.memberId,
      type: _type,
      title: title.isEmpty ? _type.label : title,
      date: _date,
      note: note.isEmpty ? null : note,
      heightCm: isMeasure ? parseDecimal(_height.text) : null,
      weightKg: isMeasure ? parseDecimal(_weight.text) : null,
      nextDate: _nextDate,
      createdAt: widget.entry?.createdAt ?? DateTime.now(),
    );
    try {
      if (_nextDate != null) await ensureReminderPermission(ref);
      await ref.read(walletRepositoryProvider).saveHealthEntry(familyId, entry);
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
    final entry = widget.entry;
    if (entry == null) return;
    final ok = await confirmDelete(context, 'L\'entrée « ${entry.title} »');
    if (!ok || !mounted) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    Navigator.of(context).pop();
    await ref.read(walletRepositoryProvider).deleteHealthEntry(familyId, entry.id);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isMeasure = _type == HealthEntryType.measure;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entry == null ? 'Nouvelle entrée' : "Modifier l'entrée"),
        actions: [
          if (widget.entry != null)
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
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final t in HealthEntryType.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: isMeasure ? 'Intitulé (facultatif)' : 'Intitulé',
                hintText: switch (_type) {
                  HealthEntryType.vaccine => 'Ex. Rappel DTP, ROR 2e dose',
                  HealthEntryType.checkup => 'Ex. Contrôle des 2 ans, dentiste',
                  HealthEntryType.illness => 'Ex. Otite, varicelle',
                  HealthEntryType.medication => 'Ex. Algifor 100 mg, 5 ml',
                  _ => null,
                },
              ),
              validator: (v) {
                if (isMeasure) return null;
                return (v == null || v.trim().isEmpty) ? 'Indiquez un intitulé' : null;
              },
            ),
            const SizedBox(height: 16),
            DateField(
              label: 'Date',
              value: _date,
              clearable: false,
              firstDate: DateTime(now.year - 100),
              lastDate: DateTime(now.year + 1),
              onChanged: (d) {
                if (d != null) setState(() => _date = d);
              },
            ),
            if (isMeasure) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _height,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Taille', suffixText: 'cm'),
                      validator: _validateNumber,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _weight,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Poids', suffixText: 'kg'),
                      validator: _validateNumber,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            DateField(
              label: 'Prochaine échéance (rappel)',
              value: _nextDate,
              firstDate: DateTime(now.year, now.month, now.day),
              lastDate: DateTime(now.year + 20),
              onChanged: (d) => setState(() => _nextDate = d),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (facultatif)'),
              maxLines: 4,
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
