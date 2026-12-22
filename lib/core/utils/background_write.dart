import 'package:flutter/material.dart';

/// Lance une ecriture sans l'attendre : hors ligne, Firestore garde la
/// modification et ne repond qu'au retour du reseau. Un refus du serveur est
/// quand meme signale.
void writeInBackground(BuildContext context, Future<void> write) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  write.catchError((Object e) {
    messenger?.showSnackBar(
      SnackBar(content: Text('Enregistrement refusé : $e')),
    );
  });
}
