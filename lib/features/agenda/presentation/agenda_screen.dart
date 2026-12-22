import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/dates.dart';
import '../../../routing/app_router.dart';
import '../../tasks/presentation/task_form_screen.dart';
import '../data/agenda_repository.dart';
import '../data/phone_calendar.dart';
import '../domain/agenda_entry.dart';
import '../domain/swiss_calendar.dart';
import 'agenda_entry_tile.dart';
import 'agenda_settings_sheet.dart';
import 'event_form_screen.dart';

/// Agenda du foyer : un mois en haut, le detail des jours en dessous
class AgendaScreen extends ConsumerStatefulWidget {
  /// Pour les tests ; aujourd'hui sinon
  final DateTime? initialDay;

  const AgendaScreen({super.key, this.initialDay});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  /// Jours detailles sous le mois
  static const _listDays = 30;

  late DateTime _selected = dayOf(widget.initialDay ?? DateTime.now());
  late DateTime _month = DateTime(_selected.year, _selected.month);
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Un rendez-vous a pu etre ajoute dans Google Agenda entre-temps
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(phoneEventsProvider);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(DateTime day) {
    setState(() {
      _selected = day;
      _month = DateTime(day.year, day.month);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _changeMonth(int offset) => setState(
      () => _month = DateTime(_month.year, _month.month + offset));

  void _openEntry(AgendaEntry entry, DateTime day) {
    Widget? form;
    if (entry.event != null) {
      form = EventFormScreen(event: entry.event, day: entry.occurrence ?? day);
    } else if (entry.task != null) {
      form = TaskFormScreen(task: entry.task);
    }
    if (form != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => form!));
    } else if (entry.kind == AgendaKind.deadline) {
      context.push('${AppRoutes.wallet}?tab=1');
    } else if (entry.kind == AgendaKind.health) {
      context.push('${AppRoutes.wallet}?tab=2');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(agendaSourcesProvider);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        actions: [
          IconButton(
            icon: const Icon(Icons.today),
            tooltip: "Aujourd'hui",
            onPressed: () => _select(dayOf(now)),
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Réglages',
            onPressed: () => showAgendaSettings(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nouvel événement',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => EventFormScreen(day: _selected)),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          _buildMonth(sources, now),
          const Divider(height: 1),
          Expanded(child: _buildDays(sources, now)),
        ],
      ),
    );
  }

  Widget _buildMonth(AgendaSources sources, DateTime now) {
    final first = addDays(_month, 1 - _month.weekday);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final weeks = ((_month.weekday - 1 + daysInMonth) / 7).ceil();
    final name = monthNames[_month.month - 1];

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final speed = d.primaryVelocity ?? 0;
        if (speed.abs() > 200) _changeMonth(speed < 0 ? 1 : -1);
      },
      child: Container(
        color: context.colorSurface,
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Mois précédent',
                  onPressed: () => _changeMonth(-1),
                ),
                Expanded(
                  child: Text(
                    '${name[0].toUpperCase()}${name.substring(1)} ${_month.year}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Mois suivant',
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
            Row(
              children: [
                for (final d in weekdayNames)
                  Expanded(
                    child: Text(
                      d[0].toUpperCase(),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: context.colorTextSecondary),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (var w = 0; w < weeks; w++)
              Row(
                children: [
                  for (var d = 0; d < 7; d++)
                    Expanded(
                      child: _buildCell(addDays(first, 7 * w + d), sources, now),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCell(DateTime day, AgendaSources sources, DateTime now) {
    final inMonth = day.month == _month.month;
    final isSelected = isSameDay(day, _selected);
    final isToday = isSameDay(day, now);
    final isHoliday = holidayName(day) != null;
    final entries = sources.on(day, now: now);
    final colors = {
      for (final e in entries) agendaColor(context, ref, e),
    }.take(4).toList();

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${longDay(day)}, ${entries.length} élément${entries.length > 1 ? 's' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _select(day),
        child: Container(
          height: 42,
          // Bande continue pour les vacances scolaires
          color: schoolHolidayOn(day) != null
              ? context.colorPrimary.withValues(alpha: inMonth ? 0.14 : 0.06)
              : null,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 28,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? context.colorPrimaryDark : null,
                  border: isToday && !isSelected
                      ? Border.all(color: context.colorPrimaryDark, width: 1.5)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        isToday || isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected
                        ? (context.isDarkMode ? Colors.black : Colors.white)
                        : !inMonth
                            ? context.colorTextHint.withValues(alpha: 0.6)
                            : isHoliday
                                ? AppColors.error
                                : null,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final color in colors)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: inMonth ? color : color.withValues(alpha: 0.4),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDays(AgendaSources sources, DateTime now) {
    final sections = <Widget>[];
    for (var i = 0; i < _listDays; i++) {
      final day = addDays(_selected, i);
      final entries = sources.on(day, now: now);
      final notes = [
        if (holidayName(day) != null) '${holidayName(day)} (férié)',
        // Rappelees au jour choisi, puis seulement quand elles commencent
        if (schoolHolidayOn(day) case final school?
            when i == 0 || isSameDay(school.first, day))
          '${school.name} jusqu\'au ${school.last.day} ${monthNames[school.last.month - 1]}',
      ];
      if (i > 0 && entries.isEmpty && notes.isEmpty) continue;

      sections.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(relativeDay(day, now),
                style: const TextStyle(fontWeight: FontWeight.bold)),
            for (final note in notes)
              Text(note, style: TextStyle(color: context.colorPrimaryDark)),
          ],
        ),
      ));
      if (entries.isEmpty && i == 0) {
        sections.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text('Rien de prévu',
              style: TextStyle(color: context.colorTextSecondary)),
        ));
      }
      for (final entry in entries) {
        sections.add(AgendaEntryTile(
          entry: entry,
          onTap: () => _openEntry(entry, day),
        ));
      }
    }
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 88),
      children: sections,
    );
  }
}
