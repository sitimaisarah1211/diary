import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/event_repository.dart';
import '../../models/event_model.dart';
import 'calendar_state.dart';

class CalendarCubit extends Cubit<CalendarState> {
  CalendarCubit({required EventRepository eventRepository})
      : _eventRepository = eventRepository,
        super(const CalendarInitial());

  final EventRepository _eventRepository;
  List<EventModel> _events = const [];
  List<EventModel> _upcomingEvents = const [];
  List<EventModel> _historyEvents = const [];
  bool _upcomingLoaded = false;
  bool _historyLoaded = false;
  bool _historyLoading = false;
  String? _historyError;
  DateTime? _historyStart;
  DateTime? _historyEnd;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int _requestVersion = 0;
  int _upcomingRequestVersion = 0;
  int _historyRequestVersion = 0;
  Stream<List<EventModel>>? _deletedEventsStream;

  Stream<List<EventModel>> get deletedEvents =>
      _deletedEventsStream ??= _eventRepository.watchDeletedEvents();

  Future<void> fetchUpcomingEvents() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 8));
    final requestVersion = ++_upcomingRequestVersion;
    emit(CalendarLoading(
      previousEvents: List.unmodifiable(_events),
      upcomingEvents: List.unmodifiable(_upcomingEvents),
      upcomingLoaded: _upcomingLoaded,
      historyEvents: List.unmodifiable(_historyEvents),
      historyLoaded: _historyLoaded,
      historyLoading: _historyLoading,
      historyError: _historyError,
    ));

    try {
      final events = await _eventRepository.getEventsBetween(
        start: start,
        end: end,
      );
      if (isClosed || requestVersion != _upcomingRequestVersion) return;
      _upcomingEvents = events
          .where(
            (event) => event.type != EventType.task || !event.isCompleted,
          )
          .toList(growable: false);
      _upcomingLoaded = true;
      emit(_loaded());
    } catch (error) {
      if (isClosed || requestVersion != _upcomingRequestVersion) return;
      emit(CalendarError(
        message: error.toString(),
        previousEvents: List.unmodifiable(_events),
        upcomingEvents: List.unmodifiable(_upcomingEvents),
        upcomingLoaded: _upcomingLoaded,
        upcomingError: true,
        historyEvents: List.unmodifiable(_historyEvents),
        historyLoaded: _historyLoaded,
        historyLoading: _historyLoading,
        historyError: _historyError,
      ));
    }
  }

  Future<void> fetchEventsForMonth(DateTime month) async {
    _focusedMonth = DateTime(month.year, month.month);
    final requestVersion = ++_requestVersion;
    emit(CalendarLoading(
      previousEvents: List.unmodifiable(_events),
      upcomingEvents: List.unmodifiable(_upcomingEvents),
      upcomingLoaded: _upcomingLoaded,
      historyEvents: List.unmodifiable(_historyEvents),
      historyLoaded: _historyLoaded,
      historyLoading: _historyLoading,
      historyError: _historyError,
    ));
    await _loadMonth(_focusedMonth, requestVersion);
  }

  Future<void> fetchEventsBetween({
    required DateTime start,
    required DateTime end,
  }) async {
    _historyStart = start;
    _historyEnd = end;
    _historyLoading = true;
    _historyError = null;
    final requestVersion = ++_historyRequestVersion;
    emit(_loaded());

    try {
      final events = await _eventRepository.getEventsBetween(
        start: start,
        end: end,
      );
      if (isClosed || requestVersion != _historyRequestVersion) return;
      _historyEvents = events;
      _historyLoaded = true;
      _historyLoading = false;
      emit(_loaded());
    } catch (error) {
      if (isClosed || requestVersion != _historyRequestVersion) return;
      _historyLoading = false;
      _historyError = error.toString();
      emit(_loaded());
    }
  }

  Future<bool> addNewEvent(EventModel event) async {
    try {
      await _eventRepository.addEvent(event);
    } catch (error) {
      _emitError(error);
      return false;
    }

    _focusedMonth = DateTime(event.date.year, event.date.month);
    await _refresh();
    await fetchUpcomingEvents();
    await _refreshHistory();
    return true;
  }

  Future<bool> updateEvent(EventModel event) async {
    try {
      await _eventRepository.updateEvent(event);
    } catch (error) {
      _emitError(error);
      return false;
    }

    _focusedMonth = DateTime(event.date.year, event.date.month);
    await _refresh();
    await fetchUpcomingEvents();
    await _refreshHistory();
    return true;
  }

  Future<void> toggleStatus(EventModel event) async {
    final id = event.id;
    if (id == null || id.isEmpty) {
      _emitError(
          ArgumentError.value(id, 'event.id', 'An event ID is required.'));
      return;
    }

    try {
      await _eventRepository.toggleEventStatus(id, !event.isCompleted);
    } catch (error) {
      _emitError(error);
      return;
    }
    _focusedMonth = DateTime(event.date.year, event.date.month);
    await _refresh();
    await fetchUpcomingEvents();
    await _refreshHistory();
  }

  Future<bool> deleteEvent(String id) async {
    try {
      await _eventRepository.moveEventToTrash(id);
    } catch (error) {
      _emitError(error);
      return false;
    }
    await _refresh();
    await fetchUpcomingEvents();
    await _refreshHistory();
    return true;
  }

  Future<bool> restoreEventFromTrash(String id) async {
    try {
      await _eventRepository.restoreEventFromTrash(id);
    } catch (error) {
      _emitError(error);
      return false;
    }
    await _refresh();
    await fetchUpcomingEvents();
    await _refreshHistory();
    return true;
  }

  Future<bool> permanentlyDeleteEvent(String id) async {
    try {
      await _eventRepository.permanentlyDeleteEvent(id);
    } catch (error) {
      _emitError(error);
      return false;
    }
    return true;
  }

  Future<void> _refreshHistory() async {
    final start = _historyStart;
    final end = _historyEnd;
    if (start == null || end == null) return;
    await fetchEventsBetween(start: start, end: end);
  }

  Future<void> _refresh() async {
    final month = _focusedMonth;
    final requestVersion = ++_requestVersion;
    await _loadMonth(month, requestVersion);
  }

  Future<void> _loadMonth(DateTime month, int requestVersion) async {
    try {
      final events = await _eventRepository.getEventsForMonth(month);
      if (isClosed || requestVersion != _requestVersion) return;
      _events = events;
      emit(_loaded());
    } catch (error) {
      if (isClosed || requestVersion != _requestVersion) return;
      _emitError(error);
    }
  }

  void _emitError(Object error) {
    _requestVersion++;
    emit(CalendarError(
      message: error.toString(),
      previousEvents: List.unmodifiable(_events),
      upcomingEvents: List.unmodifiable(_upcomingEvents),
      upcomingLoaded: _upcomingLoaded,
      historyEvents: List.unmodifiable(_historyEvents),
      historyLoaded: _historyLoaded,
      historyLoading: _historyLoading,
      historyError: _historyError,
    ));
  }

  CalendarLoaded _loaded() => CalendarLoaded(
        events: List.unmodifiable(_events),
        focusedMonth: _focusedMonth,
        upcomingEvents: List.unmodifiable(_upcomingEvents),
        upcomingLoaded: _upcomingLoaded,
        historyEvents: List.unmodifiable(_historyEvents),
        historyLoaded: _historyLoaded,
        historyLoading: _historyLoading,
        historyError: _historyError,
      );
}
