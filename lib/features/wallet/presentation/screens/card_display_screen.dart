import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:screen_brightness/screen_brightness.dart';
import '../../../family/data/family_repository.dart';
import '../../data/wallet_repository.dart';
import '../../domain/loyalty_card.dart';
import '../widgets/wallet_widgets.dart';
import 'card_form_screen.dart';

Barcode barcodeFor(CardCodeFormat format) {
  return switch (format) {
    CardCodeFormat.code128 => Barcode.code128(),
    CardCodeFormat.ean13 => Barcode.ean13(),
    CardCodeFormat.ean8 => Barcode.ean8(),
    CardCodeFormat.upcA => Barcode.upcA(),
    CardCodeFormat.code39 => Barcode.code39(),
    CardCodeFormat.itf => Barcode.itf(),
    CardCodeFormat.qrCode => Barcode.qrCode(),
    CardCodeFormat.dataMatrix => Barcode.dataMatrix(),
    CardCodeFormat.pdf417 => Barcode.pdf417(),
    CardCodeFormat.aztec => Barcode.aztec(),
  };
}

/// Code d'une carte, dessine sur fond blanc pour etre lisible par un scanner.
class CardCodeView extends StatelessWidget {
  final String code;
  final CardCodeFormat format;

  const CardCodeView({super.key, required this.code, required this.format});

  @override
  Widget build(BuildContext context) {
    final square = format.is2D && format != CardCodeFormat.pdf417;
    return BarcodeWidget(
      barcode: barcodeFor(format),
      data: code,
      drawText: false,
      color: Colors.black,
      backgroundColor: Colors.white,
      width: square ? 220 : double.infinity,
      height: square ? 220 : 110,
      errorBuilder: (context, error) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'Ce code ne peut pas être dessiné au format ${format.label}.\n'
          'Modifiez la carte pour changer de format.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black87),
        ),
      ),
    );
  }
}

/// Affichage plein ecran d'une carte, a presenter a la caisse.
/// La luminosite est poussee au maximum tant que l'ecran est ouvert.
class CardDisplayScreen extends ConsumerStatefulWidget {
  final String cardId;
  const CardDisplayScreen({super.key, required this.cardId});

  @override
  ConsumerState<CardDisplayScreen> createState() => _CardDisplayScreenState();
}

class _CardDisplayScreenState extends ConsumerState<CardDisplayScreen> {
  @override
  void initState() {
    super.initState();
    _setBrightness(max: true);
  }

  @override
  void dispose() {
    _setBrightness(max: false);
    super.dispose();
  }

  Future<void> _setBrightness({required bool max}) async {
    try {
      if (max) {
        await ScreenBrightness.instance.setApplicationScreenBrightness(1.0);
      } else {
        await ScreenBrightness.instance.resetApplicationScreenBrightness();
      }
    } catch (_) {
      // Non disponible sur cette plateforme : l'affichage reste utilisable.
    }
  }

  Future<void> _delete(LoyaltyCard card) async {
    final ok = await confirmDelete(context, 'La carte « ${card.name} »');
    if (!ok || !mounted) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    Navigator.of(context).pop();
    await ref.read(walletRepositoryProvider).deleteCard(familyId, card.id);
  }

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(loyaltyCardsProvider).value ?? const <LoyaltyCard>[];
    LoyaltyCard? card;
    for (final c in cards) {
      if (c.id == widget.cardId) card = c;
    }
    if (card == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Carte introuvable')),
      );
    }
    final current = card;
    final color = Color(current.colorValue);

    return Scaffold(
      backgroundColor: color,
      appBar: AppBar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        title: Text(current.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Modifier',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => CardFormScreen(card: current)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Supprimer',
            onPressed: () => _delete(current),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        CardCodeView(code: current.code, format: current.format),
                        const SizedBox(height: 16),
                        SelectableText(
                          current.code,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 18,
                            letterSpacing: 1.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (current.note != null && current.note!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      current.note!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 15,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
