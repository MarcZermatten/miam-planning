import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/background_write.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/quantity_utils.dart';
import '../../family/data/family_repository.dart';
import '../../wallet/presentation/widgets/wallet_widgets.dart';
import '../data/recurring_repository.dart';
import '../domain/recurring_item.dart';

class RecurringItemsScreen extends ConsumerWidget {
  const RecurringItemsScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [RecurringItem? item]) async {
    final result = await showDialog<RecurringItem>(
      context: context,
      builder: (_) => _RecurringDialog(item: item),
    );
    final familyId = ref.read(currentFamilyIdProvider);
    if (result == null || familyId == null || !context.mounted) return;
    writeInBackground(
        context, ref.read(recurringRepositoryProvider).save(familyId, result));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, RecurringItem item) async {
    if (!await confirmDelete(context, '« ${item.name} »') || !context.mounted) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    writeInBackground(
        context, ref.read(recurringRepositoryProvider).delete(familyId, item.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(recurringItemsProvider);
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Articles récurrents')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nouvel article récurrent',
        onPressed: () => _edit(context, ref),
        child: const Icon(Icons.add),
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erreur : $e')),
        data: (list) => list.isEmpty
            ? WalletEmptyState(
                icon: Icons.repeat,
                title: 'Aucun article récurrent',
                message: 'Lait, couches, café : ils se remettent tout seuls sur la '
                    'liste, au rythme choisi.',
                actionLabel: 'Ajouter un article',
                onAction: () => _edit(context, ref),
              )
            : ListView(
                padding: const EdgeInsets.only(top: 8, bottom: 88),
                children: [
                  for (final item in list)
                    ListTile(
                      title: Text([
                        item.name,
                        if (item.quantity != null)
                          '(${QuantityUtils.formatQuantity(item.quantity, item.unit)})',
                      ].join(' ')),
                      subtitle: Text(
                          '${item.repeatText} · ${relativeDay(item.nextDate, now)}'),
                      onTap: () => _edit(context, ref, item),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Supprimer',
                        onPressed: () => _delete(context, ref, item),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _RecurringDialog extends StatefulWidget {
  final RecurringItem? item;
  const _RecurringDialog({this.item});

  @override
  State<_RecurringDialog> createState() => _RecurringDialogState();
}

class _RecurringDialogState extends State<_RecurringDialog> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _quantity = TextEditingController(
      text: QuantityUtils.formatQuantity(widget.item?.quantity, null));
  late final _unit = TextEditingController(text: widget.item?.unit ?? '');
  late int _weeks = widget.item?.everyWeeks ?? 1;
  late DateTime _next = widget.item?.nextDate ?? dayOf(DateTime.now());

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final unit = _unit.text.trim();
    Navigator.pop(
      context,
      RecurringItem(
        id: widget.item?.id ?? '',
        name: name,
        quantity: double.tryParse(_quantity.text.trim().replaceAll(',', '.')),
        unit: unit.isEmpty ? null : unit,
        everyWeeks: _weeks,
        nextDate: _next,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return AlertDialog(
      title: Text(widget.item == null ? 'Nouvel article récurrent' : "Modifier l'article"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            TextField(
              controller: _name,
              autofocus: widget.item == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Article', hintText: 'Ex. Lait'),
            ),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: TextField(
                    controller: _quantity,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Quantité'),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    decoration: const InputDecoration(labelText: 'Unité'),
                  ),
                ),
              ],
            ),
            DropdownButtonFormField<int>(
              initialValue: _weeks,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Rythme'),
              items: [
                for (final w in {1, 2, 3, 4, 6, 8, 12, _weeks}.toList()..sort())
                  DropdownMenuItem(
                    value: w,
                    child: Text(w == 1 ? 'Chaque semaine' : 'Toutes les $w semaines'),
                  ),
              ],
              onChanged: (w) => setState(() => _weeks = w ?? _weeks),
            ),
            DateField(
              label: 'Prochain ajout',
              value: _next,
              clearable: false,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 2),
              onChanged: (d) => setState(() => _next = d!),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }
}
