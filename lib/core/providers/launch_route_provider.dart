import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ecran demande par une notification ou un widget, ouvert des que l'accueil
/// est pret (apres la connexion), puis remis a null
final launchRouteProvider = StateProvider<String?>((ref) => null);
