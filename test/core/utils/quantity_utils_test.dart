import 'package:flutter_test/flutter_test.dart';
import 'package:popote/core/utils/quantity_utils.dart';

void main() {
  group('QuantityUtils.normalizeUnit', () {
    test('reconnait les unites standard', () {
      expect(QuantityUtils.normalizeUnit('g'), 'g');
      expect(QuantityUtils.normalizeUnit('KG'), 'kg');
    });

    test('resout les alias', () {
      expect(QuantityUtils.normalizeUnit('grammes'), 'g');
      expect(QuantityUtils.normalizeUnit('kilos'), 'kg');
      expect(QuantityUtils.normalizeUnit('litres'), 'l');
      expect(QuantityUtils.normalizeUnit('pieces'), 'pc');
    });

    test('retourne null pour vide', () {
      expect(QuantityUtils.normalizeUnit(null), null);
      expect(QuantityUtils.normalizeUnit(''), null);
    });
  });

  group('QuantityUtils.parseQuantity', () {
    test('parse nombre + unite', () {
      final parsed = QuantityUtils.parseQuantity('500g');
      expect(parsed?.amount, 500);
      expect(parsed?.unit, 'g');
    });

    test('parse virgule decimale', () {
      final parsed = QuantityUtils.parseQuantity('1,5 kg');
      expect(parsed?.amount, 1.5);
      expect(parsed?.unit, 'kg');
    });

    test('parse sans unite', () {
      final parsed = QuantityUtils.parseQuantity('3');
      expect(parsed?.amount, 3);
      expect(parsed?.unit, null);
    });

    test('retourne null sur texte invalide', () {
      expect(QuantityUtils.parseQuantity('abc'), null);
    });
  });

  group('QuantityUtils.convert', () {
    test('convertit dans la meme categorie', () {
      expect(QuantityUtils.convert(0.5, 'kg', 'g'), 500);
      expect(QuantityUtils.convert(2, 'l', 'dl'), 20);
      expect(QuantityUtils.convert(500, 'g', 'kg'), 0.5);
      expect(QuantityUtils.convert(3, 'cs', 'ml'), 45);
    });

    test('refuse les categories incompatibles', () {
      expect(QuantityUtils.convert(100, 'g', 'ml'), null);
      expect(QuantityUtils.convert(1, 'pc', 'g'), null);
    });
  });

  group('QuantityUtils.optimizeDisplay', () {
    test('1500 g devient 1.5 kg', () {
      final opt = QuantityUtils.optimizeDisplay(1500, 'g');
      expect(opt.amount, 1.5);
      expect(opt.unit, 'kg');
    });

    test('2000 ml devient 2 l', () {
      final opt = QuantityUtils.optimizeDisplay(2000, 'ml');
      expect(opt.amount, 2);
      expect(opt.unit, 'l');
    });

    test('unite inconnue inchangee', () {
      final opt = QuantityUtils.optimizeDisplay(2, 'barquette');
      expect(opt.amount, 2);
      expect(opt.unit, 'barquette');
    });
  });

  group('QuantityUtils.formatQuantity', () {
    test('entier sans decimales', () {
      expect(QuantityUtils.formatQuantity(2.0, 'kg'), '2 kg');
    });

    test('decimales sans zeros superflus', () {
      expect(QuantityUtils.formatQuantity(1.5, 'kg'), '1.5 kg');
    });

    test('sans unite', () {
      expect(QuantityUtils.formatQuantity(3.0, null), '3');
    });
  });
}
