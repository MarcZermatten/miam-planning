import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/quantity_utils.dart';
import '../../auth/data/auth_repository.dart';
import '../../family/data/family_repository.dart';
import '../../pantry/data/pantry_repository.dart';
import '../data/shopping_repository.dart';
import '../domain/meal_shopping.dart';

/// Propose les ingredients manquants, a valider avant l'ajout aux courses
Future<void> showMealShoppingSheet(
  BuildContext context, {
  required String subtitle,
  required MealIngredients meals,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => MealShoppingSheet(subtitle: subtitle, meals: meals),
  );
}

class MealShoppingSheet extends ConsumerStatefulWidget {
  final String subtitle;
  final MealIngredients meals;

  const MealShoppingSheet({
    super.key,
    required this.subtitle,
    required this.meals,
  });

  @override
  ConsumerState<MealShoppingSheet> createState() => _MealShoppingSheetState();
}

class _MealShoppingSheetState extends ConsumerState<MealShoppingSheet> {
  /// Lignes cochees ou decochees a la main
  final _overrides = <String, bool>{};

  bool _isSelected(ShoppingNeed need) => _overrides[need.key] ?? need.toBuy;

  @override
  Widget build(BuildContext context) {
    final pantry = ref.watch(pantryItemsProvider);
    final shopping = ref.watch(shoppingItemsProvider);
    if (pantry.isLoading || shopping.isLoading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final needs = computeNeeds(
      ingredients: widget.meals.ingredients,
      pantry: pantry.value ?? const [],
      shopping: shopping.value ?? const [],
    );
    final toBuy = needs.where((n) => n.toBuy).toList();
    final covered = needs.where((n) => !n.toBuy).toList();
    final selected = needs.where(_isSelected).toList();
    final unknown = widget.meals.withoutIngredients;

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
                'Ajouter aux courses',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                widget.subtitle,
                style: TextStyle(color: context.colorTextSecondary),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              if (needs.isEmpty)
                _note('Aucun ingrédient à ajouter pour ces repas.'),
              if (toBuy.isNotEmpty) _header('À acheter'),
              ...toBuy.map(_buildRow),
              if (covered.isNotEmpty) _header('Vous en avez déjà'),
              ...covered.map(_buildRow),
              if (unknown.isNotEmpty)
                _note('Sans liste d\'ingrédients : ${unknown.join(', ')}.'),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: selected.isEmpty ? null : () => _add(selected),
              child: Text(switch (selected.length) {
                0 => 'Rien à ajouter',
                1 => 'Ajouter 1 article',
                final n => 'Ajouter $n articles',
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: context.colorTextSecondary,
          ),
        ),
      );

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: TextStyle(color: context.colorTextSecondary)),
      );

  Widget _buildRow(ShoppingNeed need) {
    final quantity = need.quantity == null
        ? ''
        : QuantityUtils.formatQuantity(need.quantity, need.unit);
    final detail = switch (need.status) {
      NeedStatus.inStock => 'Au stock',
      NeedStatus.onList => 'Déjà sur la liste',
      NeedStatus.staple => 'Ingrédient de base',
      NeedStatus.partial => 'Complément, le reste est déjà prévu',
      NeedStatus.missing => need.similarInStock != null
          ? 'Au stock, à vérifier : ${need.similarInStock}'
          : need.sources.join(', '),
    };
    return CheckboxListTile(
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
      value: _isSelected(need),
      onChanged: (value) =>
          setState(() => _overrides[need.key] = value ?? false),
      title: Text(need.name, style: const TextStyle(fontSize: 15)),
      subtitle: Text(
        detail,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: context.colorTextSecondary),
      ),
      secondary: quantity.isEmpty ? null : Text(quantity),
    );
  }

  void _add(List<ShoppingNeed> needs) {
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    // Sans attendre le serveur : hors ligne, l'ajout part plus tard
    ref.read(shoppingRepositoryProvider).addNeeds(
          familyId: familyId,
          needs: needs,
          addedBy: ref.read(currentUserProvider)?.uid,
        );
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text(needs.length == 1
          ? '1 article ajouté aux courses'
          : '${needs.length} articles ajoutés aux courses'),
    ));
  }
}
