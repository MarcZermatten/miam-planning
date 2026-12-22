import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../../core/utils/quantity_utils.dart';
import '../../family/data/family_repository.dart';

/// Produit reconnu par son code-barres
class ScannedProduct {
  final String name;
  final double? quantity;
  final String? unit;
  final String? category;

  const ScannedProduct({required this.name, this.quantity, this.unit, this.category});

  /// Reponse d'Open Food Facts, null si le produit y est inconnu ou sans nom
  static ScannedProduct? fromOpenFoodFacts(Map<String, dynamic> json) {
    final product = json['product'];
    if (product is! Map) return null;
    String? text(String key) {
      final value = product[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    final name = text('product_name_fr') ?? text('product_name') ?? text('generic_name_fr');
    if (name == null) return null;
    final amount = double.tryParse('${product['product_quantity'] ?? ''}');
    final unit = QuantityUtils.normalizeUnit(text('product_quantity_unit') ?? 'g');
    final valid = amount != null && amount > 0 && (unit == 'g' || unit == 'ml');
    return ScannedProduct(
      name: name[0].toUpperCase() + name.substring(1),
      quantity: valid ? amount : null,
      unit: valid ? unit : null,
    );
  }
}

final productLookupProvider = Provider<ProductLookup>(
    (ref) => ProductLookup(ref.watch(firestoreProvider), http.Client()));

class ProductLookup {
  final FirebaseFirestore _firestore;
  final http.Client _client;

  ProductLookup(this._firestore, this._client);

  DocumentReference<Map<String, dynamic>> _doc(String familyId, String code) =>
      _firestore.collection('families').doc(familyId).collection('products').doc(code);

  /// D'abord ce que la famille a deja enregistre, sinon Open Food Facts.
  /// Seul le code-barres sort du telephone.
  Future<ScannedProduct?> find(String familyId, String code) async {
    try {
      final saved = await _doc(familyId, code).get().timeout(const Duration(seconds: 4));
      final data = saved.data();
      if (data != null) {
        return ScannedProduct(
          name: data['name'] ?? '',
          quantity: (data['quantity'] as num?)?.toDouble(),
          unit: data['unit'] as String?,
          category: data['category'] as String?,
        );
      }
    } catch (e) {
      debugPrint('Produit memorise illisible : $e');
    }
    final response = await _client.get(
      Uri.https('world.openfoodfacts.org', '/api/v2/product/$code.json', {
        'fields': 'product_name,product_name_fr,generic_name_fr,'
            'product_quantity,product_quantity_unit',
      }),
      headers: const {'User-Agent': 'Popote/1.8 (Android)'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw http.ClientException('Réponse ${response.statusCode}');
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes));
    return json is Map<String, dynamic> ? ScannedProduct.fromOpenFoodFacts(json) : null;
  }

  /// Garde le nom corrige pour le prochain scan
  Future<void> remember(String familyId, String code, ScannedProduct product) =>
      _doc(familyId, code).set({
        'name': product.name,
        'quantity': product.quantity,
        'unit': product.unit,
        'category': product.category,
      });
}
