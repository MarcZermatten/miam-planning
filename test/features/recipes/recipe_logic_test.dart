import 'package:flutter_test/flutter_test.dart';
import 'package:popote/features/recipes/data/recipe_scraper.dart';
import 'package:popote/features/recipes/domain/recipe.dart';

RecipeRating _rating(String id, String name) => RecipeRating(
    odauyX6H2Z: id, memberName: name, score: 4, isKid: id.isEmpty, ratedAt: DateTime(2026));

void main() {
  const lines = {
    "2 gousses d'ail": (2.0, null, "gousses d'ail"),
    'laitue': (null, null, 'laitue'),
    '1 grosse carotte': (1.0, null, 'grosse carotte'),
    '500 g de farine': (500.0, 'g', 'farine'),
    '500g farine': (500.0, 'g', 'farine'),
    "20 cl d'huile": (20.0, 'cl', 'huile'),
    '1,5 kg de boeuf': (1.5, 'kg', 'boeuf'),
    '1/2 citron': (0.5, null, 'citron'),
    '1 1/2 dl de lait': (1.5, 'dl', 'lait'),
    '1½ dl de lait': (1.5, 'dl', 'lait'),
    '1 000 g de riz': (1000.0, 'g', 'riz'),
    '2 tranches de jambon': (2.0, 'tranches', 'jambon'),
    'sel': (null, null, 'sel'),
  };
  lines.forEach((text, expected) {
    test('import : $text', () {
      final i = RecipeScraper.parseIngredient(text);
      expect((i.amount, i.unit, i.name), expected);
    });
  });

  test('deux enfants sans compte notent chacun la recette', () {
    expect(_rating('', 'Léa').isSameAuthor(_rating('', 'Zoé')), isFalse);
    expect(_rating('', 'Léa').isSameAuthor(_rating('', 'Léa')), isTrue);
    expect(_rating('u1', 'Marc').isSameAuthor(_rating('u1', 'Marco')), isTrue);
    expect(_rating('u1', 'Marc').isSameAuthor(_rating('u2', 'Marc')), isFalse);
  });

  test('description et image effacables', () {
    final r = Recipe(
        id: 'r', title: 't', description: 'd', imageUrl: 'i', createdAt: DateTime(2026), createdBy: 'u');
    final cleared = r.copyWith(description: '', clearDescription: true, clearImageUrl: true);
    expect(cleared.description, isNull);
    expect(cleared.imageUrl, isNull);
  });
}
