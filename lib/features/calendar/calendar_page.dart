import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../app_colors.dart';
import '../../features/auth/auth_cubit.dart';
import '../../localization.dart';
import '../../models/event_model.dart';
import '../../theme_notifier.dart';
import 'calendar_cubit.dart';
import 'calendar_state.dart';
import '../../widgets/shake_detector.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;
  late DateTime _historyStart;
  late DateTime _historyEnd;
  EventType? _selectedHistoryType;
  bool _isCreatingReport = false;

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = _focusedDay;
    _historyStart = DateTime(_focusedDay.year, _focusedDay.month);
    _historyEnd = DateTime(_focusedDay.year, _focusedDay.month + 1, 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final cubit = context.read<CalendarCubit>();
        cubit.fetchEventsForMonth(_focusedDay);
        cubit.fetchEventsBetween(
          start: _historyStart,
          end: _historyEnd.add(const Duration(days: 1)),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CalendarCubit, CalendarState>(
      listener: (context, state) {
        if (state is CalendarError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (context, isDark, _) {
          return Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.white,
            appBar: AppBar(
              title: Text(AppLocalizations.translate('calendar')),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  tooltip: isDark
                      ? AppLocalizations.translate('light_mode')
                      : AppLocalizations.translate('dark_mode'),
                  icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                  onPressed: widget.onToggleTheme,
                ),
              ],
            ),
            body: ShakeDetector(
              onShake: () => _showAddEventSheet(),
              child: SafeArea(
              child: BlocBuilder<CalendarCubit, CalendarState>(
                builder: (context, state) {
                  final events = _eventsFromState(state);
                  return Column(
                    children: [
                      if (state is CalendarLoading)
                        const LinearProgressIndicator(
                          color: AppColors.primary,
                        ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                          children: [
                            Card(
                              clipBehavior: Clip.antiAlias,
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: TableCalendar<EventModel>(
                                  firstDay: DateTime.utc(2010, 1, 1),
                                  lastDay: DateTime.utc(2100, 12, 31),
                                  focusedDay: _focusedDay,
                                  selectedDayPredicate: (day) =>
                                      isSameDay(_selectedDay, day),
                                  eventLoader: (day) => events
                                      .where(
                                          (event) => isSameDay(event.date, day))
                                      .toList(growable: false),
                                  onDaySelected: (selectedDay, focusedDay) {
                                    final monthChanged = focusedDay.year !=
                                            _focusedDay.year ||
                                        focusedDay.month != _focusedDay.month;
                                    setState(() {
                                      _selectedDay = selectedDay;
                                      _focusedDay = focusedDay;
                                    });
                                    if (monthChanged) {
                                      context
                                          .read<CalendarCubit>()
                                          .fetchEventsForMonth(focusedDay);
                                    }
                                  },
                                  onPageChanged: (focusedDay) {
                                    setState(() {
                                      _focusedDay = focusedDay;
                                      _selectedDay = focusedDay;
                                    });
                                    context
                                        .read<CalendarCubit>()
                                        .fetchEventsForMonth(focusedDay);
                                  },
                                  calendarBuilders:
                                      CalendarBuilders<EventModel>(
                                    markerBuilder: (context, day, dayEvents) {
                                      if (dayEvents.isEmpty) return null;
                                      final visibleEvents =
                                          dayEvents.take(3).toList();
                                      return Positioned(
                                        bottom: 3,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: visibleEvents
                                              .map(
                                                (event) => Container(
                                                  width: 6,
                                                  height: 6,
                                                  margin: const EdgeInsets
                                                      .symmetric(horizontal: 1),
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: _eventColor(
                                                      event.type,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(growable: false),
                                        ),
                                      );
                                    },
                                  ),
                                  calendarStyle: CalendarStyle(
                                    outsideDaysVisible: false,
                                    todayDecoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.35),
                                      shape: BoxShape.circle,
                                    ),
                                    selectedDecoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  headerStyle: const HeaderStyle(
                                    formatButtonVisible: false,
                                    titleCentered: true,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              DateFormat.yMMMMd().format(
                                _selectedDay ?? _focusedDay,
                              ),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            if (state is CalendarInitial)
                              const Center(
                                child: CircularProgressIndicator(),
                              )
                            else
                              _buildSelectedDayEvents(
                                context,
                                events,
                                _selectedDay ?? _focusedDay,
                              ),
                            const SizedBox(height: 20),
                            const Divider(),
                            const SizedBox(height: 8),
                            _buildEventHistory(context, state),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              tooltip: AppLocalizations.translate('shake_to_add_event'),
              onPressed: _showAddEventSheet,
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.translate('add_event')),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
          );
        },
      ),
    );
  }

  Widget _buildSelectedDayEvents(
    BuildContext context,
    List<EventModel> events,
    DateTime selectedDay,
  ) {
    final selectedEvents = events
        .where((event) => isSameDay(event.date, selectedDay))
        .toList(growable: false);
    if (selectedEvents.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: Text(AppLocalizations.translate('no_events')),
        ),
      );
    }

    return Column(
      children: selectedEvents
          .map((event) => _buildEventTile(context, event))
          .toList(growable: false),
    );
  }

  Widget _buildEventTile(
    BuildContext context,
    EventModel event, {
    bool showDate = false,
  }) {
    final eventType = AppLocalizations.translate(event.type.name);
    final subtitle = showDate
        ? '$eventType • ${DateFormat.yMMMd().format(event.date)}'
        : eventType;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _eventColor(event.type).withValues(alpha: 0.15),
          child: Icon(_eventIcon(event.type), color: _eventColor(event.type)),
        ),
        title: Text(
          event.title,
          style: TextStyle(
            decoration: event.isCompleted ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: _eventColor(event.type)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (event.type == EventType.task)
              Checkbox(
                visualDensity: VisualDensity.compact,
                value: event.isCompleted,
                activeColor: _eventColor(event.type),
                onChanged: (_) =>
                    context.read<CalendarCubit>().toggleStatus(event),
              ),
            IconButton(
              tooltip: AppLocalizations.translate('edit'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed:
                  event.id == null ? null : () => _showAddEventSheet(event: event),
            ),
            IconButton(
              tooltip: AppLocalizations.translate('delete'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.delete_outline),
              onPressed: event.id == null
                  ? null
                  : () => _confirmMoveEventToTrash(context, event),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventHistory(BuildContext context, CalendarState state) {
    final events = _historyEventsFromState(state);
    final visibleEvents = _visibleHistoryEvents(events);
    final isLoaded = _historyLoadedFromState(state);
    final isLoading = _historyLoadingFromState(state);
    final error = _historyErrorFromState(state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.translate('event_history'),
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _selectHistoryRange,
            icon: const Icon(Icons.date_range),
            label: Text(
              '${DateFormat.yMMMd().format(_historyStart)} – '
              '${DateFormat.yMMMd().format(_historyEnd)}',
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              label: Text(
                '${AppLocalizations.translate('all_events')} (${events.length})',
              ),
              selected: _selectedHistoryType == null,
              onSelected: (_) => setState(() => _selectedHistoryType = null),
            ),
            ...EventType.values.map((type) {
              final count =
                  events.where((event) => event.type == type).length;
              return ChoiceChip(
                label: Text(
                  '${AppLocalizations.translate(type.name)} ($count)',
                ),
                selected: _selectedHistoryType == type,
                onSelected: (_) =>
                    setState(() => _selectedHistoryType = type),
              );
            }),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: visibleEvents.isEmpty ||
                        _isCreatingReport ||
                        error != null
                    ? null
                    : () => _createEventReport(shouldPrint: false),
                icon: const Icon(Icons.download_outlined),
                label: Text(AppLocalizations.translate('download_pdf')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: visibleEvents.isEmpty ||
                        _isCreatingReport ||
                        error != null
                    ? null
                    : () => _createEventReport(shouldPrint: true),
                icon: const Icon(Icons.print_outlined),
                label: Text(AppLocalizations.translate('print_report')),
              ),
            ),
          ],
        ),
        if (_isCreatingReport)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.translate('event_history_load_error'),
                    style: TextStyle(color: Colors.red.shade700),
                  ),
                ),
                IconButton(
                  tooltip: AppLocalizations.translate('retry'),
                  onPressed: _reloadHistory,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          )
        else if (isLoading || !isLoaded)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (visibleEvents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(AppLocalizations.translate('no_events_in_range')),
            ),
          )
        else
          ...visibleEvents.map(
            (event) => _buildEventTile(context, event, showDate: true),
          ),
      ],
    );
  }

  List<EventModel> _visibleHistoryEvents(List<EventModel> events) {
    final selectedType = _selectedHistoryType;
    if (selectedType == null) return events;
    return events
        .where((event) => event.type == selectedType)
        .toList(growable: false);
  }

  Future<void> _selectHistoryRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: DateTimeRange(
        start: _historyStart,
        end: _historyEnd,
      ),
      helpText: AppLocalizations.translate('select_history_range'),
    );
    if (range == null || !mounted) return;

    setState(() {
      _historyStart = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      _historyEnd = DateTime(range.end.year, range.end.month, range.end.day);
    });
    await _reloadHistory();
  }

  Future<void> _reloadHistory() {
    return context.read<CalendarCubit>().fetchEventsBetween(
          start: _historyStart,
          end: _historyEnd.add(const Duration(days: 1)),
        );
  }

  Future<void> _createEventReport({required bool shouldPrint}) async {
    final state = context.read<CalendarCubit>().state;
    final events = _visibleHistoryEvents(_historyEventsFromState(state));
    if (events.isEmpty) return;

    setState(() => _isCreatingReport = true);
    try {
      final document = pw.Document();
      final category = _selectedHistoryType == null
          ? AppLocalizations.translate('all_events')
          : AppLocalizations.translate(_selectedHistoryType!.name);
      document.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            pw.Text(
              AppLocalizations.translate('event_history'),
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text(
              '${DateFormat.yMMMd().format(_historyStart)} – '
              '${DateFormat.yMMMd().format(_historyEnd)}',
            ),
            pw.Text(
              '${AppLocalizations.translate('event_type')}: $category',
            ),
            pw.SizedBox(height: 16),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey400),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.3),
                1: pw.FlexColumnWidth(1),
                2: pw.FlexColumnWidth(2),
                3: pw.FlexColumnWidth(1),
              },
              children: [
                _reportRow([
                  AppLocalizations.translate('event_date'),
                  AppLocalizations.translate('event_type'),
                  AppLocalizations.translate('event_title'),
                  AppLocalizations.translate('status'),
                ], header: true),
                ...events.map(
                  (event) => _reportRow([
                    DateFormat.yMMMd().format(event.date),
                    AppLocalizations.translate(event.type.name),
                    event.title,
                    event.type == EventType.task
                        ? AppLocalizations.translate(
                            event.isCompleted ? 'completed' : 'pending',
                          )
                        : '-',
                  ]),
                ),
              ],
            ),
          ],
        ),
      );
      final bytes = await document.save();
      if (shouldPrint) {
        await Printing.layoutPdf(onLayout: (_) async => bytes);
      } else {
        await Printing.sharePdf(
          bytes: bytes,
          filename:
              'diary-events-${DateFormat('yyyyMMdd').format(_historyStart)}-'
              '${DateFormat('yyyyMMdd').format(_historyEnd)}.pdf',
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.translate('report_failed')}: $error',
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreatingReport = false);
    }
  }

  pw.TableRow _reportRow(List<String> cells, {bool header = false}) {
    return pw.TableRow(
      decoration:
          header ? const pw.BoxDecoration(color: PdfColors.deepPurple100) : null,
      children: cells
          .map(
            (cell) => pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                cell,
                style: header
                    ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
                    : const pw.TextStyle(),
              ),
            ),
          )
          .toList(growable: false),
    );
  }

  Future<void> _showAddEventSheet({EventModel? event}) async {
    final userId = context.read<AuthCubit>().currentUser?.uid;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.translate('login_again'))),
      );
      return;
    }

    final savedDate = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => BlocProvider.value(
        value: context.read<CalendarCubit>(),
        child: _AddEventSheet(
          userId: userId,
          initialDate: event?.date ?? _selectedDay ?? _focusedDay,
          initialEvent: event,
        ),
      ),
    );
    if (savedDate != null && mounted) {
      setState(() {
        _selectedDay = savedDate;
        _focusedDay = savedDate;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.translate(
              event == null ? 'event_added' : 'event_updated',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _confirmMoveEventToTrash(
    BuildContext context,
    EventModel event,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.translate('delete_title')),
        content: Text(
          AppLocalizations.translate('event_trash_confirm'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.translate('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppLocalizations.translate('move_to_trash')),
          ),
        ],
      ),
    );
    if (confirmed != true || event.id == null || !context.mounted) return;

    final moved = await context.read<CalendarCubit>().deleteEvent(event.id!);
    if (!moved || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.translate('event_moved_to_trash')),
      ),
    );
  }

  static List<EventModel> _eventsFromState(CalendarState state) =>
      switch (state) {
        CalendarLoaded(:final events) => events,
        CalendarLoading(:final previousEvents) => previousEvents,
        CalendarError(:final previousEvents) => previousEvents,
        _ => const <EventModel>[],
      };

  static List<EventModel> _historyEventsFromState(CalendarState state) =>
      switch (state) {
        CalendarInitial(:final historyEvents) => historyEvents,
        CalendarLoaded(:final historyEvents) => historyEvents,
        CalendarLoading(:final historyEvents) => historyEvents,
        CalendarError(:final historyEvents) => historyEvents,
        _ => const <EventModel>[],
      };

  static bool _historyLoadingFromState(CalendarState state) => switch (state) {
        CalendarInitial(:final historyLoading) => historyLoading,
        CalendarLoaded(:final historyLoading) => historyLoading,
        CalendarLoading(:final historyLoading) => historyLoading,
        CalendarError(:final historyLoading) => historyLoading,
        _ => false,
      };

  static bool _historyLoadedFromState(CalendarState state) => switch (state) {
        CalendarInitial(:final historyLoaded) => historyLoaded,
        CalendarLoaded(:final historyLoaded) => historyLoaded,
        CalendarLoading(:final historyLoaded) => historyLoaded,
        CalendarError(:final historyLoaded) => historyLoaded,
        _ => false,
      };

  static String? _historyErrorFromState(CalendarState state) => switch (state) {
        CalendarInitial(:final historyError) => historyError,
        CalendarLoaded(:final historyError) => historyError,
        CalendarLoading(:final historyError) => historyError,
        CalendarError(:final historyError) => historyError,
        _ => null,
      };

  static Color _eventColor(EventType type) => switch (type) {
        EventType.task => Colors.blue,
        EventType.period => Colors.pink,
        EventType.birthday => Colors.amber,
      };

  static IconData _eventIcon(EventType type) => switch (type) {
        EventType.task => Icons.task_alt,
        EventType.period => Icons.favorite,
        EventType.birthday => Icons.cake,
      };
}

class _AddEventSheet extends StatefulWidget {
  const _AddEventSheet({
    required this.userId,
    required this.initialDate,
    this.initialEvent,
  });

  final String userId;
  final DateTime initialDate;
  final EventModel? initialEvent;

  @override
  State<_AddEventSheet> createState() => _AddEventSheetState();
}

class _AddEventSheetState extends State<_AddEventSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  late DateTime _date;
  EventType _type = EventType.task;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController.text = widget.initialEvent?.title ?? '';
    _type = widget.initialEvent?.type ?? EventType.task;
    _date = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppLocalizations.translate(
                  widget.initialEvent == null ? 'add_event' : 'edit_event',
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: AppLocalizations.translate('event_title'),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? AppLocalizations.translate('please_enter_description')
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<EventType>(
                initialValue: _type,
                decoration: InputDecoration(
                  labelText: AppLocalizations.translate('event_type'),
                  border: const OutlineInputBorder(),
                ),
                items: EventType.values
                    .map(
                      (type) => DropdownMenuItem(
                        value: type,
                        child: Text(AppLocalizations.translate(type.name)),
                      ),
                    )
                    .toList(growable: false),
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value != null) setState(() => _type = value);
                      },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _selectDate,
                icon: const Icon(Icons.calendar_today),
                label: Text(
                  '${AppLocalizations.translate('event_date')}: '
                  '${DateFormat.yMMMd().format(_date)}',
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveEvent,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    AppLocalizations.translate(
                      widget.initialEvent == null ? 'save_event' : 'update',
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  Future<void> _saveEvent() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    final initialEvent = widget.initialEvent;
    final event = EventModel(
      id: initialEvent?.id,
      userId: widget.userId,
      title: _titleController.text.trim(),
      date: _date,
      type: _type,
      isCompleted: _type == EventType.task &&
          initialEvent?.type == EventType.task &&
          (initialEvent?.isCompleted ?? false),
    );
    final cubit = context.read<CalendarCubit>();
    final success = initialEvent == null
        ? await cubit.addNewEvent(event)
        : await cubit.updateEvent(event);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(_date);
    } else {
      setState(() => _isSaving = false);
    }
  }
}
