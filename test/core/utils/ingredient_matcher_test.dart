import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/utils/ingredient_matcher.dart';

void main() {
  group('IngredientMatcher.matches', () {
    test('egalite simple, casse et accents ignores', () {
      expect(IngredientMatcher.matches('Tomate', 'tomate'), true);
      expect(IngredientMatcher.matches('crème fraîche', 'creme fraiche'), true);
    });

    test('singulier/pluriel', () {
      expect(IngredientMatcher.matches('tomates', 'tomate'), true);
      expect(IngredientMatcher.matches('œufs', 'oeuf'), true);
      expect(IngredientMatcher.matches('oignons', 'oignon'), true);
    });

    test('meme mot principal avec qualificatif', () {
      expect(IngredientMatcher.matches('tomates cerises', 'tomate'), true);
      expect(IngredientMatcher.matches('oignon rouge', 'oignons'), true);
      expect(IngredientMatcher.matches('huile d\'olive', 'huile'), true);
    });

    test('pas de faux positif sur sous-chaine (regression)', () {
      // Ancien bug: contains() bidirectionnel
      expect(IngredientMatcher.matches('sauce tomate', 'tomate'), false);
      expect(IngredientMatcher.matches('beurre demi-sel', 'sel'), false);
      expect(IngredientMatcher.matches('confiture', 'fit'), false);
    });

    test('ingredients differents', () {
      expect(IngredientMatcher.matches('courgette', 'carotte'), false);
      expect(IngredientMatcher.matches('lait', 'ail'), false);
    });
  });

  group('IngredientMatcher.matchesAny', () {
    test('trouve dans une liste', () {
      final pantry = {'tomates', 'oignons rouges', 'sauce soja'};
      expect(IngredientMatcher.matchesAny('tomate', pantry), true);
      expect(IngredientMatcher.matchesAny('oignon', pantry), true);
      expect(IngredientMatcher.matchesAny('soja', pantry), false);
      expect(IngredientMatcher.matchesAny('carotte', pantry), false);
    });
  });
}
