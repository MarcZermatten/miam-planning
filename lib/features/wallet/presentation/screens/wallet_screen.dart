import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../family/data/family_repository.dart';
import 'cards_tab.dart';
import 'documents_tab.dart';
import 'health_tab.dart';

/// Portefeuille de la famille : cartes de fidelite, documents a echeance
/// et carnet de sante.
class WalletScreen extends ConsumerStatefulWidget {
  /// Onglet ouvert a l'arrivee (0 cartes, 1 documents, 2 sante).
  final int initialTab;
  const WalletScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2),
    );
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _add() {
    switch (_tabs.index) {
      case 0:
        CardsTab.openForm(context);
      case 1:
        DocumentsTab.openForm(context);
      default:
        final members = ref.read(familyMembersProvider).value ?? [];
        final member = resolveHealthMember(
          members,
          ref.read(healthSelectedMemberProvider),
        );
        if (member != null) {
          HealthTab.openEntryForm(context, memberId: member.id);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Portefeuille'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Cartes'),
            Tab(text: 'Documents'),
            Tab(text: 'Santé'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [CardsTab(), DocumentsTab(), HealthTab()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Ajouter'),
      ),
    );
  }
}
