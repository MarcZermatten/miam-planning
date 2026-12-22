import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../family/data/family_repository.dart';
import '../../../family/domain/family_member.dart';
import '../../data/wallet_repository.dart';
import '../../domain/loyalty_card.dart';
import '../widgets/wallet_widgets.dart';
import 'card_display_screen.dart';
import 'card_form_screen.dart';

/// Onglet des cartes de fidelite.
class CardsTab extends ConsumerWidget {
  const CardsTab({super.key});

  static void openForm(BuildContext context, {LoyaltyCard? card}) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CardFormScreen(card: card)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cardsAsync = ref.watch(loyaltyCardsProvider);
    final members = ref.watch(familyMembersProvider).value ?? const <FamilyMember>[];

    return cardsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Erreur : $e')),
      data: (cards) {
        if (cards.isEmpty) {
          return WalletEmptyState(
            icon: Icons.loyalty_outlined,
            title: 'Aucune carte',
            message:
                'Scannez vos cartes de fidélité pour les présenter à la caisse depuis votre téléphone.',
            actionLabel: 'Ajouter une carte',
            onAction: () => openForm(context),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.6,
          ),
          itemCount: cards.length,
          itemBuilder: (context, index) {
            final card = cards[index];
            String owner = 'Famille';
            for (final m in members) {
              if (m.id == card.memberId) owner = m.name;
            }
            return LoyaltyCardTile(
              card: card,
              owner: owner,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CardDisplayScreen(cardId: card.id),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class LoyaltyCardTile extends StatelessWidget {
  final LoyaltyCard card;
  final String owner;
  final VoidCallback onTap;

  const LoyaltyCardTile({
    super.key,
    required this.card,
    required this.owner,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Color(card.colorValue),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      owner,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (card.format.is2D)
                    Icon(
                      Icons.qr_code_2,
                      color: Colors.white.withValues(alpha: 0.85),
                      size: 20,
                    )
                  else
                    CustomPaint(
                      size: const Size(22, 16),
                      painter: _BarsPainter(Colors.white.withValues(alpha: 0.85)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Petit pictogramme de code-barres.
class _BarsPainter extends CustomPainter {
  final Color color;
  const _BarsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    // largeurs alternees barre / espace
    const widths = [2.0, 1.0, 1.0, 2.0, 3.0, 1.0, 1.0, 2.0, 2.0, 1.0, 1.0, 1.0, 3.0];
    var x = 0.0;
    for (var i = 0; i < widths.length && x < size.width; i++) {
      if (i.isEven) {
        canvas.drawRect(Rect.fromLTWH(x, 0, widths[i], size.height), paint);
      }
      x += widths[i];
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) => oldDelegate.color != color;
}
