import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/utils/ingredient_matcher.dart';

/// Categories for shopping items - auto-detected based on item name
enum ShoppingCategory {
  fruitsLegumes,
  viandes,
  poissons,
  produitsFrais,
  epicerie,
  boissons,
  surgeles,
  boulangerie,
  hygiene,
  autre,
}

extension ShoppingCategoryExtension on ShoppingCategory {
  String get label {
    switch (this) {
      case ShoppingCategory.fruitsLegumes:
        return 'Fruits & Légumes';
      case ShoppingCategory.viandes:
        return 'Viandes';
      case ShoppingCategory.poissons:
        return 'Poissons';
      case ShoppingCategory.produitsFrais:
        return 'Produits frais';
      case ShoppingCategory.epicerie:
        return 'Épicerie';
      case ShoppingCategory.boissons:
        return 'Boissons';
      case ShoppingCategory.surgeles:
        return 'Surgelés';
      case ShoppingCategory.boulangerie:
        return 'Boulangerie';
      case ShoppingCategory.hygiene:
        return 'Hygiène';
      case ShoppingCategory.autre:
        return 'Autre';
    }
  }

  String get icon {
    switch (this) {
      case ShoppingCategory.fruitsLegumes:
        return '🥬';
      case ShoppingCategory.viandes:
        return '🥩';
      case ShoppingCategory.poissons:
        return '🐟';
      case ShoppingCategory.produitsFrais:
        return '🧀';
      case ShoppingCategory.epicerie:
        return '🛒';
      case ShoppingCategory.boissons:
        return '🍷';
      case ShoppingCategory.surgeles:
        return '❄️';
      case ShoppingCategory.boulangerie:
        return '🥖';
      case ShoppingCategory.hygiene:
        return '🧴';
      case ShoppingCategory.autre:
        return '📦';
    }
  }

  int get sortOrder {
    switch (this) {
      case ShoppingCategory.fruitsLegumes:
        return 0;
      case ShoppingCategory.boulangerie:
        return 1;
      case ShoppingCategory.viandes:
        return 2;
      case ShoppingCategory.poissons:
        return 3;
      case ShoppingCategory.produitsFrais:
        return 4;
      case ShoppingCategory.surgeles:
        return 5;
      case ShoppingCategory.epicerie:
        return 6;
      case ShoppingCategory.boissons:
        return 7;
      case ShoppingCategory.hygiene:
        return 8;
      case ShoppingCategory.autre:
        return 9;
    }
  }
}

class ShoppingItem {
  final String id;
  final String name;
  final ShoppingCategory category;
  final double? quantity;
  final String? unit;
  final bool isChecked;
  final DateTime addedAt;
  final String? addedBy;

  ShoppingItem({
    required this.id,
    required this.name,
    required this.category,
    this.quantity,
    this.unit,
    this.isChecked = false,
    required this.addedAt,
    this.addedBy,
  });

  factory ShoppingItem.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ShoppingItem(
      id: doc.id,
      name: data['name'] ?? '',
      category: ShoppingCategory.values.firstWhere(
        (e) => e.name == data['category'],
        orElse: () => ShoppingCategory.autre,
      ),
      quantity: (data['quantity'] as num?)?.toDouble(),
      unit: data['unit'],
      isChecked: data['isChecked'] ?? false,
      addedAt: (data['addedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      addedBy: data['addedBy'],
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'category': category.name,
      'quantity': quantity,
      'unit': unit,
      'isChecked': isChecked,
      'addedAt': Timestamp.fromDate(addedAt),
      'addedBy': addedBy,
    };
  }

  ShoppingItem copyWith({
    String? id,
    String? name,
    ShoppingCategory? category,
    double? quantity,
    String? unit,
    bool? isChecked,
    DateTime? addedAt,
    String? addedBy,
  }) {
    return ShoppingItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      isChecked: isChecked ?? this.isChecked,
      addedAt: addedAt ?? this.addedAt,
      addedBy: addedBy ?? this.addedBy,
    );
  }

  /// Mots reconnus par rayon (sans accents, au singulier)
  static const _keywords = {
    ShoppingCategory.fruitsLegumes: [
      'pomme', 'poire', 'banane', 'orange', 'citron', 'fraise', 'framboise',
      'tomate', 'salade', 'laitue', 'carotte', 'oignon', 'ail', 'poireau',
      'courgette', 'aubergine', 'poivron', 'concombre', 'celeri', 'brocoli',
      'chou', 'epinard', 'haricot vert', 'petit pois', 'pomme de terre',
      'patate', 'avocat', 'melon', 'pasteque', 'raisin', 'peche', 'abricot',
      'mangue', 'ananas', 'kiwi', 'fruit', 'legume', 'champignon', 'radis',
    ],
    ShoppingCategory.viandes: [
      'poulet', 'boeuf', 'porc', 'veau', 'agneau', 'canard', 'dinde',
      'jambon', 'lard', 'lardon', 'bacon', 'saucisse', 'saucisson', 'viande',
      'steak', 'escalope', 'merguez', 'chipolata',
    ],
    ShoppingCategory.poissons: [
      'saumon', 'thon', 'cabillaud', 'crevette', 'moule', 'huitre',
      'poisson', 'truite', 'sardine', 'maquereau', 'sole', 'bar', 'dorade',
      'crabe', 'homard', 'langoustine', 'fruit de mer',
    ],
    ShoppingCategory.produitsFrais: [
      'lait', 'fromage', 'yaourt', 'yogourt', 'beurre', 'creme', 'oeuf',
      'mozzarella', 'gruyere', 'emmental', 'parmesan', 'camembert', 'brie',
      'ricotta', 'mascarpone', 'cottage', 'feta', 'chevre',
    ],
    ShoppingCategory.boulangerie: [
      'pain', 'baguette', 'croissant', 'brioche', 'gateau', 'tarte',
      'patisserie', 'cookie', 'biscuit', 'muffin', 'cake',
    ],
    ShoppingCategory.surgeles: [
      'surgele', 'glace', 'congele', 'pizza surgelee', 'frite surgelee',
    ],
    ShoppingCategory.boissons: [
      'eau', 'jus', 'soda', 'coca', 'biere', 'vin', 'cafe', 'the',
      'sirop', 'limonade', 'sprite', 'fanta', 'orangina', 'boisson',
    ],
    ShoppingCategory.hygiene: [
      'savon', 'shampoing', 'dentifrice', 'brosse', 'papier toilette',
      'mouchoir', 'deodorant', 'rasoir', 'coton', 'serviette', 'lessive',
      'nettoyant', 'eponge', 'liquide vaisselle',
    ],
    ShoppingCategory.epicerie: [
      'pate', 'riz', 'farine', 'sucre', 'sel', 'poivre', 'huile', 'vinaigre',
      'conserve', 'sauce', 'moutarde', 'ketchup', 'mayonnaise', 'epice',
      'cereale', 'muesli', 'confiture', 'miel', 'nutella', 'chocolat',
      'chips', 'olive', 'cornichon', 'bouillon', 'soupe',
    ],
  };

  /// Mots de decoupe, retenus seulement si rien d'autre ne correspond
  /// ("filet de saumon" est un poisson)
  static const _meatCuts = ['filet', 'cote', 'roti', 'hache'];

  static final _patterns = {
    for (final entry in _keywords.entries)
      entry.key: entry.value.map(_wordPattern).toList(),
  };

  static final _meatCutPatterns = _meatCuts.map(_wordPattern).toList();

  /// Vrai si [name] contient [keyword] en mot entier (accents ignores)
  static bool containsWord(String name, String keyword) =>
      _wordPattern(keyword).hasMatch(IngredientMatcher.normalize(name));

  /// Mot entier, singulier ou pluriel : "eau" ne matche pas "gateau"
  static RegExp _wordPattern(String keyword) {
    final words = keyword.split(' ').map((w) => '$w(?:e?s|x|e)?');
    return RegExp('\\b${words.join(r'\s+')}\\b');
  }

  /// Auto-detect category based on item name.
  /// Le mot le plus a gauche gagne ("jus d'orange" est une boisson), puis
  /// l'expression la plus longue ("fruits de mer" avant "fruits").
  static ShoppingCategory detectCategory(String itemName) {
    final name = IngredientMatcher.normalize(itemName);

    ShoppingCategory? best;
    var bestStart = name.length;
    var bestLength = 0;
    _patterns.forEach((category, patterns) {
      for (final pattern in patterns) {
        final match = pattern.firstMatch(name);
        if (match == null) continue;
        final length = match.end - match.start;
        if (match.start < bestStart ||
            (match.start == bestStart && length > bestLength)) {
          best = category;
          bestStart = match.start;
          bestLength = length;
        }
      }
    });
    if (best != null) return best!;

    if (_meatCutPatterns.any((p) => p.hasMatch(name))) {
      return ShoppingCategory.viandes;
    }
    return ShoppingCategory.autre;
  }
}
