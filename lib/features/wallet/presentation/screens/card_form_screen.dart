import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/domain/family_member.dart';
import '../../data/wallet_repository.dart';
import '../../domain/loyalty_card.dart';
import '../widgets/wallet_widgets.dart';
import 'barcode_scanner_screen.dart';
import 'card_display_screen.dart';

/// Creation ou modification d'une carte de fidelite.
class CardFormScreen extends ConsumerStatefulWidget {
  final LoyaltyCard? card;
  const CardFormScreen({super.key, this.card});

  @override
  ConsumerState<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends ConsumerState<CardFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _note;
  late CardCodeFormat _format;
  late int _color;
  String? _memberId;
  bool _formatChosen = false; // format scanne ou choisi a la main
  bool _saving = false;
  bool _submitted = false; // apres un premier essai, les erreurs se mettent a jour en direct

  bool get _canScan =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    final card = widget.card;
    _name = TextEditingController(text: card?.name ?? '');
    _code = TextEditingController(text: card?.code ?? '');
    _note = TextEditingController(text: card?.note ?? '');
    _format = card?.format ?? CardCodeFormat.code128;
    _color = card?.colorValue ?? cardColorPalette.last;
    _memberId = card?.memberId;
    _formatChosen = card != null;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _name.dispose();
    _code.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final result = await Navigator.of(context).push<ScannedCode>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (result == null || !mounted) return;
    setState(() {
      _code.text = result.code;
      _format = result.format;
      _formatChosen = true;
    });
  }

  void _onCodeChanged(String value) {
    setState(() {
      if (!_formatChosen) _format = CardCodeFormat.guess(value.trim());
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _submitted = true);
      // Les champs obligatoires sont en haut : on y ramene l'utilisateur.
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
      return;
    }
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    setState(() => _saving = true);
    final note = _note.text.trim();
    final card = LoyaltyCard(
      id: widget.card?.id ?? '',
      name: _name.text.trim(),
      code: _code.text.trim(),
      format: _format,
      colorValue: _color,
      memberId: _memberId,
      note: note.isEmpty ? null : note,
      createdAt: widget.card?.createdAt ?? DateTime.now(),
    );
    try {
      await ref.read(walletRepositoryProvider).saveCard(familyId, card);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Enregistrement impossible : $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(familyMembersProvider).value ?? const <FamilyMember>[];
    final code = _code.text.trim();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.card == null ? 'Nouvelle carte' : 'Modifier la carte'),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode:
            _submitted ? AutovalidateMode.always : AutovalidateMode.disabled,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Enseigne'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? "Indiquez le nom de l'enseigne" : null,
              onChanged: (_) => setState(() {}),
            ),
            if (widget.card == null && _name.text.trim().isEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final preset in CardPreset.all)
                    ActionChip(
                      label: Text(preset.name),
                      onPressed: () => setState(() {
                        _name.text = preset.name;
                        _color = preset.colorValue;
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _code,
              decoration: InputDecoration(
                labelText: 'Numéro de la carte',
                suffixIcon: _canScan
                    ? IconButton(
                        icon: const Icon(Icons.qr_code_scanner),
                        tooltip: 'Scanner',
                        onPressed: _scan,
                      )
                    : null,
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Scannez ou saisissez le numéro' : null,
              onChanged: _onCodeChanged,
            ),
            if (_canScan && code.isEmpty) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _scan,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scanner la carte'),
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<CardCodeFormat>(
              initialValue: _format,
              key: ValueKey(_format),
              decoration: const InputDecoration(labelText: 'Format du code'),
              items: [
                for (final f in CardCodeFormat.values)
                  DropdownMenuItem(value: f, child: Text(f.label)),
              ],
              onChanged: (f) {
                if (f == null) return;
                setState(() {
                  _format = f;
                  _formatChosen = true;
                });
              },
            ),
            if (code.isNotEmpty) ...[
              const FormSectionLabel('Aperçu'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.black12),
                ),
                child: Center(child: CardCodeView(code: code, format: _format)),
              ),
            ],
            const FormSectionLabel('Couleur'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final value in cardColorPalette)
                  _ColorChoice(
                    color: Color(value),
                    selected: value == _color,
                    onTap: () => setState(() => _color = value),
                  ),
              ],
            ),
            const FormSectionLabel('À qui est la carte'),
            MemberPicker(
              members: members,
              selectedId: _memberId,
              onChanged: (id) => setState(() => _memberId = id),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (facultatif)'),
              maxLines: 2,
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

class _ColorChoice extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ColorChoice({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Couleur',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected
              ? const Icon(Icons.check, color: Colors.white, size: 22)
              : null,
        ),
      ),
    );
  }
}

/// Choix de couleur reutilisable (profil d'un membre).
class ColorChoiceRow extends StatelessWidget {
  final List<Color> colors;
  final Color? selected;
  final ValueChanged<Color> onChanged;

  const ColorChoiceRow({
    super.key,
    required this.colors,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final c in colors)
          _ColorChoice(
            color: c,
            selected: selected?.toARGB32() == c.toARGB32(),
            onTap: () => onChanged(c),
          ),
      ],
    );
  }
}
