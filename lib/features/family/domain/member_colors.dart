import 'package:flutter/material.dart';
import 'family_member.dart';

/// Couleurs attribuables aux membres de la famille.
/// Servent a reperer d'un coup d'oeil a qui appartient un document,
/// une carte ou (plus tard) un rendez-vous de l'agenda.
class MemberColors {
  static const palette = <Color>[
    Color(0xFF00796B), // vert sapin
    Color(0xFF1976D2), // bleu
    Color(0xFFC2185B), // framboise
    Color(0xFFF57C00), // orange
    Color(0xFF7B1FA2), // violet
    Color(0xFF5D4037), // brun
    Color(0xFF455A64), // ardoise
    Color(0xFF689F38), // vert olive
  ];

  /// Couleur d'un membre : celle choisie, sinon une couleur stable
  /// derivee de sa position dans la liste triee par date d'arrivee.
  static Color of(FamilyMember member, List<FamilyMember> all) {
    if (member.colorValue != null) return Color(member.colorValue!);
    final sorted = [...all]..sort((a, b) => a.joinedAt.compareTo(b.joinedAt));
    final index = sorted.indexWhere((m) => m.id == member.id);
    return palette[(index < 0 ? 0 : index) % palette.length];
  }
}

/// Age lisible a partir d'une date de naissance ("2 ans", "8 mois").
String formatAge(DateTime birthDate, {DateTime? now}) {
  final today = now ?? DateTime.now();
  var months = (today.year - birthDate.year) * 12 + today.month - birthDate.month;
  if (today.day < birthDate.day) months--;
  if (months < 0) months = 0;
  if (months < 24) {
    if (months < 1) return 'nouveau-né';
    return '$months mois';
  }
  final years = months ~/ 12;
  return '$years ans';
}
