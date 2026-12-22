import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../domain/loyalty_card.dart';

/// Resultat d'un scan : le code lu et son format.
class ScannedCode {
  final String code;
  final CardCodeFormat format;
  const ScannedCode(this.code, this.format);
}

/// Scanne un code avec l'appareil photo : une carte, ou un produit si
/// [productOnly] (codes EAN et UPC seulement).
class BarcodeScannerScreen extends StatefulWidget {
  final bool productOnly;
  const BarcodeScannerScreen({super.key, this.productOnly = false});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  static const _productFormats = [
    BarcodeFormat.ean13,
    BarcodeFormat.ean8,
    BarcodeFormat.upcA,
  ];

  late final _controller = MobileScannerController(
    formats: widget.productOnly ? _productFormats : const [],
  );
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value == null || value.isEmpty) continue;
      final format = CardCodeFormat.fromScanner(barcode.format.name);
      if (format == null) continue;
      _done = true;
      Navigator.of(context).pop(ScannedCode(value, format));
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.productOnly ? 'Scanner un produit' : 'Scanner la carte'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flashlight_on_outlined),
            tooltip: 'Lampe',
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  "Impossible d'utiliser l'appareil photo.\n"
                  "Autorisez-le dans les réglages du téléphone, ou saisissez le code à la main.",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black.withValues(alpha: 0.6),
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Text(
                widget.productOnly
                    ? 'Placez le code-barres du produit dans le cadre.'
                    : 'Placez le code-barres ou le QR code de la carte dans le cadre.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
