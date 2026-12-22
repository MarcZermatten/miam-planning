import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/quantity_utils.dart';
import '../../family/data/family_repository.dart';
import '../../pantry/data/pantry_repository.dart';
import '../data/shopping_repository.dart';
import '../domain/put_away.dart';
import '../domain/shopping_item.dart';

/// Fait passer les articles achetes au stock, avec une date proposee
Future<void> showPutAwaySheet(BuildContext context, List<ShoppingItem> bought) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => PutAwaySheet(bought: bought),
  );
}

class PutAwaySheet extends ConsumerStatefulWidget {
  final List<ShoppingItem> bought;

  const PutAwaySheet({super.key, required this.bought});

  @override
  ConsumerState<PutAwaySheet> createState() => _PutAwaySheetState();
}

class _PutAwaySheetState extends ConsumerState<PutAwaySheet> {
  final _today = DateUtils.dateOnly(DateTime.now());
  late final _items = [
    ...widget.bought.where(isFood),
    ...widget.bought.where((i) => !isFood(i)),
  ];
  late final _selected = {
    for (final i in _items)
      if (isFood(i)) i.id
  };
  late final _expiry = {for (final i in _items) i.id: suggestExpiry(i, _today)};
  bool _removeOthers = true;

  @override
  Widget build(BuildContext context) {
    final pantry = ref.watch(pantryItemsProvider);
    final count = _selected.length;
    final hasOthers = count < _items.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ranger les achats',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Dates estimées : touchez-les pour les corriger.',
                style: TextStyle(color: context.colorTextSecondary),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: _items.map(_buildRow).toList(),
          ),
        ),
        if (hasOthers) ...[
          const Divider(height: 1),
          SwitchListTile(
            dense: true,
            value: _removeOthers,
            onChanged: (value) => setState(() => _removeOthers = value),
            title: const Text('Retirer aussi les autres de la liste'),
          ),
        ],
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              // Sans le stock charge, on creerait des doublons
              onPressed: pantry.hasValue && (count > 0 || _removeOthers)
                  ? _store
                  : null,
              child: Text(switch (count) {
                0 => 'Retirer de la liste',
                1 => 'Mettre 1 article au stock',
                _ => 'Mettre $count articles au stock',
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRow(ShoppingItem item) {
    final isSelected = _selected.contains(item.id);
    final expiry = _expiry[item.id];
    return CheckboxListTile(
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      value: isSelected,
      onChanged: (value) => setState(() {
        value ?? false ? _selected.add(item.id) : _selected.remove(item.id);
      }),
      title: Text(item.name, style: const TextStyle(fontSize: 15)),
      subtitle: item.quantity == null
          ? null
          : Text(QuantityUtils.formatQuantity(item.quantity, item.unit)),
      secondary: isSelected
          ? TextButton(
              onPressed: () => _pickExpiry(item),
              child: Text(expiry == null
                  ? 'Sans date'
                  : '${expiry.day}.${expiry.month}.${expiry.year}'),
            )
          : null,
    );
  }

  Future<void> _pickExpiry(ShoppingItem item) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry[item.id] ?? _today,
      firstDate: _today,
      lastDate: DateTime(_today.year + 15),
      helpText: 'Péremption : ${item.name}',
    );
    if (picked != null && mounted) setState(() => _expiry[item.id] = picked);
  }

  void _store() {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    final stored = _items.where((i) => _selected.contains(i.id)).toList();
    final messenger = ScaffoldMessenger.of(context);

    // Sans attendre le serveur : hors ligne, le rangement part plus tard
    ref.read(shoppingRepositoryProvider).moveToPantry(
          familyId: familyId,
          pantryItems: putAway(
            bought: {for (final i in stored) i: _expiry[i.id]},
            pantry: ref.read(pantryItemsProvider).value ?? const [],
            now: DateTime.now(),
          ),
          removedIds: [
            for (final i in _items)
              if (_removeOthers || _selected.contains(i.id)) i.id,
          ],
        );
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text(switch (stored.length) {
        0 => 'Articles retirés de la liste',
        1 => '1 article mis au stock',
        final n => '$n articles mis au stock',
      }),
    ));
  }
}
