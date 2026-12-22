import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/background_write.dart';
import '../../family/data/family_repository.dart';
import '../../wallet/presentation/screens/document_form_screen.dart';
import '../data/agenda_reminder_service.dart';
import '../data/agenda_repository.dart';
import '../data/phone_calendar.dart';
import '../domain/waste_calendar.dart';

Future<void> showAgendaSettings(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AgendaSettingsSheet(),
    );

class AgendaSettingsSheet extends ConsumerStatefulWidget {
  const AgendaSettingsSheet({super.key});

  @override
  ConsumerState<AgendaSettingsSheet> createState() => _AgendaSettingsSheetState();
}

class _AgendaSettingsSheetState extends ConsumerState<AgendaSettingsSheet> {
  List<({String id, String name, String? account})>? _calendars;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load(ask: false);
  }

  Future<void> _load({required bool ask}) async {
    final phone = ref.read(phoneCalendarProvider);
    try {
      final granted =
          ask ? await phone.requestPermission() : await phone.hasPermission();
      if (!granted) {
        if (ask && mounted) {
          setState(() => _message =
              "Accès refusé. Autorisez l'agenda dans les réglages du téléphone.");
        }
        return;
      }
      final calendars = await phone.calendars();
      if (mounted) setState(() => _calendars = calendars);
    } catch (e) {
      if (mounted) setState(() => _message = 'Agendas illisibles : $e');
    }
  }

  void _setSector(WasteSector? sector) {
    final family = ref.read(currentFamilyProvider).value;
    if (family == null) return;
    if (sector != null) ensureReminderPermission(ref);
    writeInBackground(
      context,
      ref.read(familyRepositoryProvider).updateFamily(
            family.id,
            settings: family.settings.copyWith(wasteSector: () => sector?.name),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sector = ref.watch(wasteSectorProvider);
    final selected = ref.watch(selectedCalendarsProvider);
    final secondary = TextStyle(color: context.colorTextSecondary);

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: [
        const Text(
          "Réglages de l'agenda",
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 20),
        const Text('Ramassage des déchets à Gland',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Non'),
              selected: sector == null,
              onSelected: (_) => _setSector(null),
            ),
            for (final s in WasteSector.values)
              ChoiceChip(
                label: Text('Secteur ${s.label}'),
                selected: sector == s,
                onSelected: (_) => _setSector(s),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Nord : ordures le lundi. Sud : ordures le mardi.', style: secondary),
        if (sector != null) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Me le rappeler la veille à 19 h'),
            subtitle: const Text('Sur ce téléphone'),
            value: ref.watch(wasteReminderProvider),
            onChanged: (v) => ref.read(wasteReminderProvider.notifier).set(v),
          ),
          Text(
            'Dès le 8 janvier 2027, les dates sont calculées sur le rythme de 2026 : '
            "la ville n'a pas encore publié son calendrier.",
            style: secondary,
          ),
        ],
        const SizedBox(height: 24),
        const Text('Agendas de ce téléphone',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(
          'Google, Outlook ou autre. Visibles seulement sur ce téléphone, '
          'jamais envoyés à la famille.',
          style: secondary,
        ),
        const SizedBox(height: 8),
        if (_calendars == null)
          OutlinedButton.icon(
            onPressed: () => _load(ask: true),
            icon: const Icon(Icons.smartphone),
            label: const Text('Choisir mes agendas'),
          )
        else if (_calendars!.isEmpty)
          const Text('Aucun agenda sur ce téléphone.')
        else
          for (final c in _calendars!)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(c.name),
              subtitle: c.account == null || c.account == c.name
                  ? null
                  : Text(c.account!),
              value: selected.contains(c.id),
              onChanged: (v) => ref
                  .read(selectedCalendarsProvider.notifier)
                  .toggle(c.id, v ?? false),
            ),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(_message!, style: const TextStyle(color: AppColors.error)),
        ],
      ],
    );
  }
}
