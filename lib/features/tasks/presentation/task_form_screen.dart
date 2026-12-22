import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/background_write.dart';
import '../../../core/utils/dates.dart';
import '../../family/data/family_repository.dart';
import '../../wallet/presentation/screens/document_form_screen.dart';
import '../../wallet/presentation/widgets/wallet_widgets.dart';
import '../data/task_repository.dart';
import '../domain/household_task.dart';

class TaskFormScreen extends ConsumerStatefulWidget {
  final HouseholdTask? task;
  const TaskFormScreen({super.key, this.task});

  @override
  ConsumerState<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends ConsumerState<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title ?? '');
  late final _note = TextEditingController(text: widget.task?.note ?? '');
  late final _every =
      TextEditingController(text: '${widget.task?.repeatEvery ?? 1}');
  late String? _memberId = widget.task?.memberId;
  late DateTime? _due =
      widget.task == null ? dayOf(DateTime.now()) : widget.task!.dueDate;
  late bool _repeats = widget.task?.isRepeating ?? false;
  late TaskUnit _unit = widget.task?.repeatUnit ?? TaskUnit.weeks;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _every.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    final note = _note.text.trim();
    final task = HouseholdTask(
      id: widget.task?.id ?? '',
      title: _title.text.trim(),
      memberId: _memberId,
      // Une tache qui revient a toujours une date de depart
      dueDate: _due ?? (_repeats ? dayOf(DateTime.now()) : null),
      repeatEvery: _repeats ? int.parse(_every.text) : null,
      repeatUnit: _unit,
      note: note.isEmpty ? null : note,
      doneAt: widget.task?.doneAt,
      doneBy: widget.task?.doneBy,
      createdAt: widget.task?.createdAt ?? DateTime.now(),
    );
    if (task.dueDate != null) ensureReminderPermission(ref);
    writeInBackground(context, ref.read(taskRepositoryProvider).save(familyId, task));
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final task = widget.task!;
    if (!await confirmDelete(context, 'La tâche « ${task.title} »') || !mounted) return;
    final familyId = ref.read(currentFamilyIdProvider);
    if (familyId == null) return;
    writeInBackground(context, ref.read(taskRepositoryProvider).delete(familyId, task.id));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(familyMembersProvider).value ?? const [];
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'Nouvelle tâche' : 'Modifier la tâche'),
        actions: [
          if (widget.task != null)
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
              autofocus: widget.task == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Tâche',
                hintText: 'Ex. Nettoyer le filtre de la hotte',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Indiquez la tâche' : null,
            ),
            const FormSectionLabel('Qui'),
            MemberPicker(
              members: members,
              selectedId: _memberId,
              familyLabel: 'Peu importe',
              onChanged: (id) => setState(() => _memberId = id),
            ),
            const SizedBox(height: 20),
            DateField(
              label: 'Pour le',
              value: _due,
              firstDate: DateTime(now.year - 1),
              lastDate: DateTime(now.year + 10),
              onChanged: (d) => setState(() => _due = d),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Revient régulièrement'),
              subtitle: const Text('La prochaine date part du jour où elle est faite'),
              value: _repeats,
              onChanged: (v) => setState(() => _repeats = v),
            ),
            if (_repeats)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: TextFormField(
                      controller: _every,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      decoration: const InputDecoration(labelText: 'Tous les'),
                      validator: (v) =>
                          (int.tryParse(v ?? '') ?? 0) < 1 ? '1 ou plus' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<TaskUnit>(
                      initialValue: _unit,
                      decoration: const InputDecoration(labelText: 'Unité'),
                      items: [
                        for (final u in TaskUnit.values)
                          DropdownMenuItem(value: u, child: Text(u.plural)),
                      ],
                      onChanged: (u) => setState(() => _unit = u ?? _unit),
                    ),
                  ),
                ],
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
}
