import 'package:equatable/equatable.dart';

import '../../models/event_model.dart';

abstract class CalendarState extends Equatable {
  const CalendarState();
}

class CalendarInitial extends CalendarState {
  const CalendarInitial({
    this.historyEvents = const [],
    this.historyLoaded = false,
    this.historyLoading = false,
    this.historyError,
  });

  final List<EventModel> historyEvents;
  final bool historyLoaded;
  final bool historyLoading;
  final String? historyError;

  @override
  List<Object?> get props =>
      [historyEvents, historyLoaded, historyLoading, historyError];
}

class CalendarLoading extends CalendarState {
  const CalendarLoading({
    this.previousEvents = const [],
    this.upcomingEvents = const [],
    this.upcomingLoaded = false,
    this.historyEvents = const [],
    this.historyLoaded = false,
    this.historyLoading = false,
    this.historyError,
  });

  final List<EventModel> previousEvents;
  final List<EventModel> upcomingEvents;
  final bool upcomingLoaded;
  final List<EventModel> historyEvents;
  final bool historyLoaded;
  final bool historyLoading;
  final String? historyError;

  @override
  List<Object?> get props => [
        previousEvents,
        upcomingEvents,
        upcomingLoaded,
        historyEvents,
        historyLoaded,
        historyLoading,
        historyError,
      ];
}

class CalendarLoaded extends CalendarState {
  const CalendarLoaded({
    required this.events,
    required this.focusedMonth,
    this.upcomingEvents = const [],
    this.upcomingLoaded = false,
    this.historyEvents = const [],
    this.historyLoaded = false,
    this.historyLoading = false,
    this.historyError,
  });

  final List<EventModel> events;
  final DateTime focusedMonth;
  final List<EventModel> upcomingEvents;
  final bool upcomingLoaded;
  final List<EventModel> historyEvents;
  final bool historyLoaded;
  final bool historyLoading;
  final String? historyError;

  @override
  List<Object?> get props =>
      [
        events,
        focusedMonth,
        upcomingEvents,
        upcomingLoaded,
        historyEvents,
        historyLoaded,
        historyLoading,
        historyError,
      ];
}

class CalendarError extends CalendarState {
  const CalendarError({
    required this.message,
    this.previousEvents = const [],
    this.upcomingEvents = const [],
    this.upcomingLoaded = false,
    this.upcomingError = false,
    this.historyEvents = const [],
    this.historyLoaded = false,
    this.historyLoading = false,
    this.historyError,
  });

  final String message;
  final List<EventModel> previousEvents;
  final List<EventModel> upcomingEvents;
  final bool upcomingLoaded;
  final bool upcomingError;
  final List<EventModel> historyEvents;
  final bool historyLoaded;
  final bool historyLoading;
  final String? historyError;

  @override
  List<Object?> get props => [
        message,
        previousEvents,
        upcomingEvents,
        upcomingLoaded,
        upcomingError,
        historyEvents,
        historyLoaded,
        historyLoading,
        historyError,
      ];
}
