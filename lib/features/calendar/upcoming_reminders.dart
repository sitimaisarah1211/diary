import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../localization.dart';
import '../../models/event_model.dart';
import 'calendar_cubit.dart';
import 'calendar_state.dart';

class UpcomingRemindersSection extends StatelessWidget {
  const UpcomingRemindersSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CalendarCubit, CalendarState>(
      builder: (context, state) {
        final events = _upcomingEventsFromState(state);
        final upcomingLoaded = _upcomingLoadedFromState(state);
        final upcomingError = state is CalendarError && state.upcomingError;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AppLocalizations.translate('upcoming_reminders')} '
              '(${events.length})',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (upcomingError && events.isEmpty)
              SizedBox(
                height: 64,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppLocalizations.translate('upcoming_load_error'),
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                    IconButton(
                      tooltip: AppLocalizations.translate('retry'),
                      onPressed:
                          context.read<CalendarCubit>().fetchUpcomingEvents,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
              )
            else if (!upcomingLoaded && events.isEmpty)
              const SizedBox(
                height: 96,
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (events.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Text(
                  AppLocalizations.translate('no_upcoming_events'),
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              )
            else
              SizedBox(
                height: 122,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: events.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) =>
                      _ReminderCard(event: events[index]),
                ),
              ),
          ],
        );
      },
    );
  }

  static List<EventModel> _upcomingEventsFromState(CalendarState state) =>
      switch (state) {
        CalendarLoaded(:final upcomingEvents) => upcomingEvents,
        CalendarLoading(:final upcomingEvents) => upcomingEvents,
        CalendarError(:final upcomingEvents) => upcomingEvents,
        _ => const <EventModel>[],
      };

  static bool _upcomingLoadedFromState(CalendarState state) => switch (state) {
        CalendarLoaded(:final upcomingLoaded) => upcomingLoaded,
        CalendarLoading(:final upcomingLoaded) => upcomingLoaded,
        CalendarError(:final upcomingLoaded) => upcomingLoaded,
        _ => false,
      };
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.event});

  final EventModel event;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(event.type);
    return Container(
      width: 190,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(_iconFor(event.type), color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppLocalizations.translate(event.type.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          Text(
            event.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Row(
            children: [
              Icon(Icons.event, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                DateFormat.MMMd().format(event.date),
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Color _colorFor(EventType type) => switch (type) {
        EventType.task => Colors.blue,
        EventType.period => Colors.pink,
        EventType.birthday => Colors.amber.shade800,
      };

  static IconData _iconFor(EventType type) => switch (type) {
        EventType.task => Icons.task_alt,
        EventType.period => Icons.favorite,
        EventType.birthday => Icons.cake,
      };
}
