import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/background_write.dart';
import '../../../core/utils/dates.dart';
import '../../family/data/family_repository.dart';
import '../../family/domain/member_colors.dart';
import '../../wallet/presentation/screens/document_form_screen.dart';
import '../../wallet/presentation/widgets/wallet_widgets.dart';
import '../data/agenda_repository.dart';
import '../domain/family_event.dart';

class EventFormScreen extends ConsumerStatefulWidget {
  final FamilyEvent? event;

  /// Jour touche dans l'agenda : date proposee, ou occurrence d'une serie
  final DateTime day;

  const EventFormScreen({super.key, this.event, required this.day});

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  static const _reminders = <int?, String>{
    null: 'Aucun',
    0: 'Au début',
    15: '15 minutes avant',
    30: '30 minutes avant',
    60: '1 heure avant',
    120: '2 heures avant',
    1440: '1 jour avant',
    2880: '2 jours avant',
    10080: '1 semaine avant',
  };

  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.event?.title ?? '');
  late final _place = TextEditingController(text: widget.event?.place ?? '');
  late final _note = TextEditingController(text: widget.event?.note ?? '');
  late DateTime _start = widget.event?.start ??
      DateTime(widget.day.year, widget.day.month, widget.day.day, 9);
  late DateTime _end = widget.event?.end ?? _start.add(const Duration(hours: 1));
  late bool _allDay = widget.event?.allDay ?? false;
  late final _memberIds = {...?widget.event?.memberIds};
  late EventRepeat _repeat = widget.event?.repeat ?? EventRepeat.none;
  late DateTime? _until = widget.event?.repeatUntil;
  late int? _reminder =
      widget.event == null ? 60 : widget.event!.reminderMinutes;

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Deplace le debut en gardant la duree
  void _setStart(DateTime start) => setState(() {
        final days = daysBetween(_start, _end);
        final minutes = (_end.hour - _start.hour) * 60 + _end.minute - _start.minute;
        _start = start;
        _end = DateTime(start.year, start.month, start.day + days, start.hour,
            start.minute + minutes);
      });

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (picked == null || !mounted) return;
    final value = DateTime(
        current.year, current.month, current.day, picked.hour, picked.minute);
    if (isStart) return _setStart(value);
    setState(() {
      _end = value;
      // "22:00 - 1:00" se termine le lendemain
      if (_end.isBefore(_start)) _end = addDaysKeepingTime(_end, 1);
    });
  }

  static DateTime addDaysKeepingTime(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final event = FamilyEvent(
      id: widget.event?.id ?? '',
      title: _title.text.trim(),
      start: _allDay ? dayOf(_start) : _start,
      end: _allDay ? dayOf(_end) : _end,
      allDay: _allDay,
      memberIds: _memberIds.toList(),
      place: clean(_place),
      note: clean(_note),
      repeat: _repeat,
      repeatUntil: _repeat == EventRepeat.none ? null : _until,
      skipped: widget.event?.skipped ?? const [],
      reminderMinutes: _reminder,
      createdAt: widget.event?.createdAt ?? DateTime.now(),
    );
    if (_reminder != null) ensureReminderPermission(ref);
    writeInBackground(context, ref.read(agendaRepositoryProvider).save(familyId, event));
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final event = widget.event!;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    final repository = ref.read(agendaRepositoryProvider);

    if (event.repeat == EventRepeat.none) {
      if (!await confirmDelete(context, '« ${event.title} »') || !mounted) return;
      writeInBackground(context, repository.delete(familyId, event.id));
      Navigator.pop(context);
      return;
    }
    final whole = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ?'),
        content: Text('« ${event.title} » se répète.'),
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Seulement ${longDay(widget.day)}'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Toute la série'),
          ),
        ],
      ),
    );
    if (whole == null || !mounted) return;
    writeInBackground(
      context,
      whole
          ? repository.delete(familyId, event.id)
          : repository.save(familyId, event.skip(widget.day)),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(familyMembersProvider).value ?? const [];
    final first = DateTime(2020), last = DateTime(DateTime.now().year + 10);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.event == null ? 'Nouvel événement' : "Modifier l'événement"),
        actions: [
          if (widget.event != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Supprimer',
              onPressed: _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            TextFormField(
              controller: _title,
              autofocus: widget.event == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Titre',
                hintText: 'Ex. Piscine, pédiatre, souper chez les grands-parents',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Indiquez un titre' : null,
            ),
            const FormSectionLabel('Pour'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  label: const Text('Toute la famille'),
                  selected: _memberIds.isEmpty,
                  onSelected: (_) => setState(_memberIds.clear),
                ),
                for (final m in sortedMembers(members))
                  FilterChip(
                    avatar: MemberDot(color: MemberColors.of(m, members)),
                    showCheckmark: false,
                    label: Text(m.name),
                    selected: _memberIds.contains(m.id),
                    onSelected: (on) => setState(() =>
                        on ? _memberIds.add(m.id) : _memberIds.remove(m.id)),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Toute la journée'),
              value: _allDay,
              onChanged: (v) => setState(() => _allDay = v),
            ),
            DateField(
              label: _allDay ? 'Du' : 'Date',
              value: _start,
              clearable: false,
              firstDate: first,
              lastDate: last,
              onChanged: (d) => _setStart(DateTime(
                  d!.year, d.month, d.day, _start.hour, _start.minute)),
            ),
            const SizedBox(height: 12),
            if (_allDay)
              DateField(
                label: 'Au',
                value: _end,
                clearable: false,
                firstDate: dayOf(_start),
                lastDate: last,
                onChanged: (d) => setState(() => _end = DateTime(
                    d!.year, d.month, d.day, _end.hour, _end.minute)),
              )
            else
              Row(
                children: [
                  Expanded(child: _timeField('De', _start, isStart: true)),
                  const SizedBox(width: 12),
                  Expanded(child: _timeField('À', _end, isStart: false)),
                ],
              ),
            const SizedBox(height: 16),
            DropdownButtonFormField<EventRepeat>(
              initialValue: _repeat,
              decoration: const InputDecoration(
                labelText: 'Répéter',
                prefixIcon: Icon(Icons.repeat),
              ),
              items: [
                for (final r in EventRepeat.values)
                  DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: (r) => setState(() => _repeat = r ?? _repeat),
            ),
            if (_repeat != EventRepeat.none) ...[
              const SizedBox(height: 12),
              DateField(
                label: "Jusqu'au",
                value: _until,
                firstDate: dayOf(_start),
                lastDate: last,
                onChanged: (d) => setState(() => _until = d),
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<int?>(
              initialValue: _reminders.containsKey(_reminder) ? _reminder : null,
              decoration: const InputDecoration(
                labelText: 'Rappel',
                prefixIcon: Icon(Icons.notifications_outlined),
              ),
              items: [
                for (final MapEntry(key: minutes, value: label) in _reminders.entries)
                  DropdownMenuItem(value: minutes, child: Text(label)),
              ],
              onChanged: (m) => setState(() => _reminder = m),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _place,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Lieu (facultatif)',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Note (facultatif)'),
              minLines: 1,
              maxLines: 4,
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: _save, child: const Text('Enregistrer')),
          ],
        ),
      ),
    );
  }

  Widget _timeField(String label, DateTime value, {required bool isStart}) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _pickTime(isStart: isStart),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.schedule),
        ),
        child: Text(hourText(value)),
      ),
    );
  }
}
