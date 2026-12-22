import 'package:cloud_firestore/cloud_firestore.dart';

/// Formats de code pris en charge pour l'affichage a la caisse.
/// Les noms correspondent a ceux renvoyes par le scanner.
enum CardCodeFormat {
  code128('Code 128'),
  ean13('EAN-13'),
  ean8('EAN-8'),
  upcA('UPC-A'),
  code39('Code 39'),
  itf('ITF'),
  qrCode('QR code'),
  dataMatrix('DataMatrix'),
  pdf417('PDF417'),
  aztec('Aztec');

  final String label;
  const CardCodeFormat(this.label);

  bool get is2D =>
      this == qrCode || this == dataMatrix || this == aztec || this == pdf417;

  static CardCodeFormat fromName(String? name) {
    return CardCodeFormat.values.firstWhere(
      (f) => f.name == name,
      orElse: () => CardCodeFormat.code128,
    );
  }

  /// Format a partir du nom renvoye par le scanner (null si non gere).
  static CardCodeFormat? fromScanner(String name) {
    if (name.startsWith('itf')) return CardCodeFormat.itf;
    for (final f in CardCodeFormat.values) {
      if (f.name == name) return f;
    }
    return null;
  }

  /// Devine le format d'un code saisi a la main.
  static CardCodeFormat guess(String code) {
    final digitsOnly = RegExp(r'^\d+$').hasMatch(code);
    if (digitsOnly && code.length == 13 && hasValidEanChecksum(code)) {
      return CardCodeFormat.ean13;
    }
    if (digitsOnly && code.length == 8 && hasValidEanChecksum(code)) {
      return CardCodeFormat.ean8;
    }
    return CardCodeFormat.code128;
  }
}

/// Verifie la cle de controle d'un code EAN-8 ou EAN-13.
bool hasValidEanChecksum(String code) {
  if (!RegExp(r'^\d+$').hasMatch(code)) return false;
  if (code.length != 8 && code.length != 13) return false;
  var sum = 0;
  final body = code.substring(0, code.length - 1);
  for (var i = 0; i < body.length; i++) {
    final digit = int.parse(body[body.length - 1 - i]);
    sum += i.isEven ? digit * 3 : digit;
  }
  final check = (10 - sum % 10) % 10;
  return check == int.parse(code[code.length - 1]);
}

/// Carte de fidelite partagee dans la famille.
class LoyaltyCard {
  final String id;
  final String name;
  final String code;
  final CardCodeFormat format;
  final int colorValue;
  final String? memberId; // null = toute la famille
  final String? note;
  final DateTime createdAt;

  const LoyaltyCard({
    required this.id,
    required this.name,
    required this.code,
    required this.format,
    required this.colorValue,
    this.memberId,
    this.note,
    required this.createdAt,
  });

  factory LoyaltyCard.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LoyaltyCard(
      id: doc.id,
      name: data['name'] ?? '',
      code: data['code'] ?? '',
      format: CardCodeFormat.fromName(data['format'] as String?),
      colorValue: data['colorValue'] as int? ?? 0xFF455A64,
      memberId: data['memberId'] as String?,
      note: data['note'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'code': code,
      'format': format.name,
      'colorValue': colorValue,
      'memberId': memberId,
      'note': note,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

/// Enseignes courantes proposees a la creation d'une carte.
class CardPreset {
  final String name;
  final int colorValue;
  const CardPreset(this.name, this.colorValue);

  static const all = <CardPreset>[
    CardPreset('Migros Cumulus', 0xFFE65100),
    CardPreset('Coop Supercard', 0xFFC62828),
    CardPreset('Manor', 0xFF37474F),
    CardPreset('IKEA Family', 0xFF1565C0),
    CardPreset('Decathlon', 0xFF0277BD),
    CardPreset('Payot', 0xFF6A1B9A),
    CardPreset('Jumbo', 0xFFAD1457),
    CardPreset('Landi', 0xFF2E7D32),
  ];
}

/// Couleurs proposees pour une carte.
const cardColorPalette = <int>[
  0xFFE65100,
  0xFFC62828,
  0xFFAD1457,
  0xFF6A1B9A,
  0xFF1565C0,
  0xFF0277BD,
  0xFF00796B,
  0xFF2E7D32,
  0xFF5D4037,
  0xFF37474F,
];
