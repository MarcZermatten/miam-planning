import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/domain/family_member.dart';
import '../widgets/wallet_widgets.dart';

/// Fiche sante d'un membre : naissance, medecin, assurance, groupe sanguin.
class HealthProfileFormScreen extends ConsumerStatefulWidget {
  final FamilyMember member;
  const HealthProfileFormScreen({super.key, required this.member});

  @override
  ConsumerState<HealthProfileFormScreen> createState() => _HealthProfileFormScreenState();
}

class _HealthProfileFormScreenState extends ConsumerState<HealthProfileFormScreen> {
  static const _bloodTypes = ['', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

  late final TextEditingController _doctor;
  late final TextEditingController _insurance;
  DateTime? _birthDate;
  late String _bloodType;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    _doctor = TextEditingController(text: m.doctor ?? '');
    _insurance = TextEditingController(text: m.insuranceNumber ?? '');
    _birthDate = m.birthDate;
    _bloodType = _bloodTypes.contains(m.bloodType) ? m.bloodType! : '';
  }

  @override
  void dispose() {
    _doctor.dispose();
    _insurance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    setState(() => _saving = true);
    try {
      // Mise a jour ciblee : ne touche pas aux autres champs du membre.
      await ref.read(familyRepositoryProvider).updateMemberFields(
        familyId,
        widget.member.id,
        {
          'birthDate': _birthDate,
          'doctor': _doctor.text.trim(),
          'insuranceNumber': _insurance.text.trim(),
          'bloodType': _bloodType,
        },
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Enregistrement impossible : $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text('Fiche de ${widget.member.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          DateField(
            label: 'Date de naissance',
            value: _birthDate,
            firstDate: DateTime(now.year - 110),
            lastDate: now,
            onChanged: (d) => setState(() => _birthDate = d),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _doctor,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Médecin ou pédiatre',
              hintText: 'Nom et téléphone',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _insurance,
            decoration: const InputDecoration(labelText: "N° d'assuré (caisse maladie)"),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _bloodType,
            decoration: const InputDecoration(labelText: 'Groupe sanguin'),
            items: [
              for (final b in _bloodTypes)
                DropdownMenuItem(value: b, child: Text(b.isEmpty ? 'Inconnu' : b)),
            ],
            onChanged: (b) => setState(() => _bloodType = b ?? ''),
          ),
          const SizedBox(height: 12),
          Text(
            'Les allergies se règlent dans « Ma famille ».',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }
}
