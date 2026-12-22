import 'package:cloud_firestore/cloud_firestore.dart';

/// Role in the family
enum FamilyRole {
  admin,
  parent,
  child,
}

/// Family member model
class FamilyMember {
  final String id;
  final String odauyX6H2Z;
  final String name;
  final FamilyRole role;
  final List<String> allergies;
  final List<String> restrictions;
  final String? avatarUrl;
  final bool isKid;
  final DateTime joinedAt;
  // Picky eater mode
  final bool isPickyEater;
  final List<String> safeIngredients; // Ingredients the kid eats without issues
  final List<String> avoidIngredients; // Ingredients the kid refuses
  // Profil (hub famille)
  final int? colorValue; // Couleur du membre (ARGB), null = couleur par defaut
  final DateTime? birthDate;
  final String? doctor; // Pediatre / medecin traitant
  final String? insuranceNumber; // N. d'assure caisse maladie
  final String? bloodType;
  final String? clothesSize;
  final String? shoeSize;
  final String? sitterNote; // Coucher, doudou... pour la baby-sitter

  FamilyMember({
    required this.id,
    required this.odauyX6H2Z,
    required this.name,
    required this.role,
    this.allergies = const [],
    this.restrictions = const [],
    this.avatarUrl,
    this.isKid = false,
    required this.joinedAt,
    this.isPickyEater = false,
    this.safeIngredients = const [],
    this.avoidIngredients = const [],
    this.colorValue,
    this.birthDate,
    this.doctor,
    this.insuranceNumber,
    this.bloodType,
    this.clothesSize,
    this.shoeSize,
    this.sitterNote,
  });

  /// Membre sans compte (enfant ajoute par un parent)
  bool get hasAccount => odauyX6H2Z.isNotEmpty;

  factory FamilyMember.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FamilyMember(
      id: doc.id,
      odauyX6H2Z: data['odauyX6H2Z'] ?? '',
      name: data['name'] ?? '',
      role: FamilyRole.values.firstWhere(
        (r) => r.name == data['role'],
        orElse: () => FamilyRole.parent,
      ),
      allergies: List<String>.from(data['allergies'] ?? []),
      restrictions: List<String>.from(data['restrictions'] ?? []),
      avatarUrl: data['avatarUrl'],
      isKid: data['isKid'] ?? false,
      joinedAt: (data['joinedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isPickyEater: data['isPickyEater'] ?? false,
      safeIngredients: List<String>.from(data['safeIngredients'] ?? []),
      avoidIngredients: List<String>.from(data['avoidIngredients'] ?? []),
      colorValue: data['colorValue'] as int?,
      birthDate: (data['birthDate'] as Timestamp?)?.toDate(),
      doctor: data['doctor'] as String?,
      insuranceNumber: data['insuranceNumber'] as String?,
      bloodType: data['bloodType'] as String?,
      clothesSize: data['clothesSize'] as String?,
      shoeSize: data['shoeSize'] as String?,
      sitterNote: data['sitterNote'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'odauyX6H2Z': odauyX6H2Z,
      'name': name,
      'role': role.name,
      'allergies': allergies,
      'restrictions': restrictions,
      'avatarUrl': avatarUrl,
      'isKid': isKid,
      'joinedAt': Timestamp.fromDate(joinedAt),
      'isPickyEater': isPickyEater,
      'safeIngredients': safeIngredients,
      'avoidIngredients': avoidIngredients,
      'colorValue': colorValue,
      'birthDate': birthDate != null ? Timestamp.fromDate(birthDate!) : null,
      'doctor': doctor,
      'insuranceNumber': insuranceNumber,
      'bloodType': bloodType,
      'clothesSize': clothesSize,
      'shoeSize': shoeSize,
      'sitterNote': sitterNote,
    };
  }

  FamilyMember copyWith({
    String? name,
    FamilyRole? role,
    List<String>? allergies,
    List<String>? restrictions,
    String? avatarUrl,
    bool? isKid,
    bool? isPickyEater,
    List<String>? safeIngredients,
    List<String>? avoidIngredients,
    int? colorValue,
    DateTime? birthDate,
    String? doctor,
    String? insuranceNumber,
    String? bloodType,
  }) {
    return FamilyMember(
      id: id,
      odauyX6H2Z: odauyX6H2Z,
      name: name ?? this.name,
      role: role ?? this.role,
      allergies: allergies ?? this.allergies,
      restrictions: restrictions ?? this.restrictions,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isKid: isKid ?? this.isKid,
      joinedAt: joinedAt,
      isPickyEater: isPickyEater ?? this.isPickyEater,
      safeIngredients: safeIngredients ?? this.safeIngredients,
      avoidIngredients: avoidIngredients ?? this.avoidIngredients,
      colorValue: colorValue ?? this.colorValue,
      birthDate: birthDate ?? this.birthDate,
      doctor: doctor ?? this.doctor,
      insuranceNumber: insuranceNumber ?? this.insuranceNumber,
      bloodType: bloodType ?? this.bloodType,
      clothesSize: clothesSize,
      shoeSize: shoeSize,
      sitterNote: sitterNote,
    );
  }
}
