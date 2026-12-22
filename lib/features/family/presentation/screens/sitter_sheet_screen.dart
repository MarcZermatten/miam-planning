import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/background_write.dart';
import '../../../../core/utils/dates.dart';
import '../../../meal_plan/data/meal_plan_repository.dart';
import '../../../meal_plan/domain/meal_plan.dart';
import '../../data/family_repository.dart';
import '../../domain/sitter_sheet.dart';

/// Fiche a envoyer a la baby-sitter : apercu, consignes modifiables, partage
class SitterSheetScreen extends ConsumerStatefulWidget {
  const SitterSheetScreen({super.key});

  @override
  ConsumerState<SitterSheetScreen> createState() => _SitterSheetScreenState();
}

class _SitterSheetScreenState extends ConsumerState<SitterSheetScreen> {
  late final _info = TextEditingController(
      text: ref.read(currentFamilyProvider).value?.settings.sitterInfo ?? '');

  @override
  void dispose() {
    _info.dispose();
    super.dispose();
  }

  /// Garde les consignes pour la prochaine fois
  void _saveInfo() {
    final family = ref.read(currentFamilyProvider).value;
    final text = _info.text.trim();
    if (family == null || text == (family.settings.sitterInfo ?? '')) return;
    writeInBackground(
      context,
      ref.read(familyRepositoryProvider).updateFamily(
            family.id,
            settings: family.settings.copyWith(sitterInfo: text),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekStart = MealPlan.getWeekStart(now);
    final plan = (ref.watch(upcomingMealPlansProvider).value ?? const [])
        .where((p) => isSameDay(p.weekStart, weekStart))
        .firstOrNull;
    final text = buildSitterSheet(
      members: ref.watch(familyMembersProvider).value ?? const [],
      info: _info.text,
      todayMeals: plan?.getMealsForDate(now),
      now: now,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Fiche baby-sitter')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _info,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Nos consignes',
              alignLabelWithHint: true,
              hintText: 'Nos téléphones, adresse, wifi, heure de retour…',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Text(
            'Le coucher et les habitudes de chaque enfant se notent dans sa fiche '
            '(Portefeuille, Santé). Le numéro d\'assuré n\'est jamais partagé.',
            style: TextStyle(color: context.colorTextSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(text, style: const TextStyle(height: 1.4)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: () {
              _saveInfo();
              SharePlus.instance.share(ShareParams(text: text));
            },
            icon: const Icon(Icons.share),
            label: const Text('Enregistrer et partager'),
          ),
        ),
      ),
    );
  }
}
