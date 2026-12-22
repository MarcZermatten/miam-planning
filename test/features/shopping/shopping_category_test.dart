import 'package:flutter_test/flutter_test.dart';
import 'package:popote/features/shopping/domain/shopping_item.dart';

void main() {
  const expected = {
    'Épinards': ShoppingCategory.fruitsLegumes,
    'Pommes de terre': ShoppingCategory.fruitsLegumes,
    'Haricots verts': ShoppingCategory.fruitsLegumes,
    'Ail': ShoppingCategory.fruitsLegumes,
    'Volaille': ShoppingCategory.autre, // contient "ail"
    'Pâtes': ShoppingCategory.epicerie,
    'Vinaigre': ShoppingCategory.epicerie, // contient "vin"
    'Sauce tomate': ShoppingCategory.epicerie,
    'Gâteau': ShoppingCategory.boulangerie, // contient "eau"
    'Thé vert': ShoppingCategory.boissons,
    'Café': ShoppingCategory.boissons,
    "Jus d'orange": ShoppingCategory.boissons,
    'Eau minérale': ShoppingCategory.boissons,
    'Œufs': ShoppingCategory.produitsFrais,
    'Crème': ShoppingCategory.produitsFrais,
    'Filet de saumon': ShoppingCategory.poissons,
    'Fruits de mer': ShoppingCategory.poissons,
    'Filet mignon': ShoppingCategory.viandes,
    'Bœuf haché': ShoppingCategory.viandes,
    'Pizza surgelée': ShoppingCategory.surgeles,
    'Papier toilette': ShoppingCategory.hygiene,
    'Piles AA': ShoppingCategory.autre,
  };
  expected.forEach((name, category) {
    test('$name -> ${category.label}', () {
      expect(ShoppingItem.detectCategory(name), category);
    });
  });
}
