import 'package:bloc_test/bloc_test.dart';
import 'package:diary_app/data/repositories/event_repository.dart';
import 'package:diary_app/features/calendar/calendar_cubit.dart';
import 'package:diary_app/features/calendar/calendar_state.dart';
import 'package:diary_app/models/event_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockEventRepository extends Mock implements EventRepository {}

final event = EventModel(
  id: 'event-1',
  userId: 'user-1',
  title: 'Pay rent',
  date: DateTime(2026, 12, 4),
  type: EventType.task,
);

void main() {
  late MockEventRepository repository;

  setUpAll(() {
    registerFallbackValue(DateTime(2000));
  });

  setUp(() {
    repository = MockEventRepository();
  });

  blocTest<CalendarCubit, CalendarState>(
    'fetches upcoming events and excludes completed tasks',
    build: () {
      when(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).thenAnswer(
        (_) async => [
          event,
          event.copyWith(isCompleted: true),
        ],
      );
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.fetchUpcomingEvents(),
    expect: () => [
      const CalendarLoading(),
      CalendarLoaded(
        events: const [],
        focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
        upcomingEvents: [event],
        upcomingLoaded: true,
      ),
    ],
    verify: (_) {
      verify(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).called(1);
    },
  );

  blocTest<CalendarCubit, CalendarState>(
    'reports an empty upcoming list as successfully loaded',
    build: () {
      when(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).thenAnswer((_) async => []);
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.fetchUpcomingEvents(),
    expect: () => [
      const CalendarLoading(),
      CalendarLoaded(
        events: const [],
        focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
        upcomingLoaded: true,
      ),
    ],
  );

  blocTest<CalendarCubit, CalendarState>(
    'loads events for a custom date range',
    build: () {
      when(() => repository.getEventsBetween(
            start: DateTime(2026, 12, 1),
            end: DateTime(2026, 12, 11),
          )).thenAnswer((_) async => [event]);
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.fetchEventsBetween(
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 11),
    ),
    expect: () => [
      CalendarLoaded(
        events: const [],
        focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
        historyLoading: true,
      ),
      CalendarLoaded(
        events: const [],
        focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
        historyEvents: [event],
        historyLoaded: true,
      ),
    ],
    verify: (_) {
      verify(() => repository.getEventsBetween(
            start: DateTime(2026, 12, 1),
            end: DateTime(2026, 12, 11),
          )).called(1);
    },
  );

  blocTest<CalendarCubit, CalendarState>(
    'fetches events for the focused month',
    build: () {
      when(() => repository.getEventsForMonth(any()))
          .thenAnswer((_) async => [event]);
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.fetchEventsForMonth(DateTime(2026, 12, 1)),
    expect: () => [
      const CalendarLoading(),
      CalendarLoaded(
        events: [event],
        focusedMonth: DateTime(2026, 12),
      ),
    ],
    verify: (_) {
      verify(() => repository.getEventsForMonth(DateTime(2026, 12))).called(1);
    },
  );

  blocTest<CalendarCubit, CalendarState>(
    'adds an event and refreshes the current month',
    build: () {
      when(() => repository.addEvent(event)).thenAnswer((_) async => 'event-1');
      when(() => repository.getEventsForMonth(any()))
          .thenAnswer((_) async => [event]);
      when(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).thenAnswer((_) async => []);
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.addNewEvent(event),
    expect: () => [
      CalendarLoaded(
        events: [event],
        focusedMonth: DateTime(2026, 12),
      ),
      CalendarLoading(previousEvents: [event]),
      CalendarLoaded(
        events: [event],
        focusedMonth: DateTime(2026, 12),
        upcomingLoaded: true,
      ),
    ],
    verify: (_) {
      verify(() => repository.addEvent(event)).called(1);
      verify(() => repository.getEventsForMonth(any())).called(1);
      verify(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).called(1);
    },
  );

  blocTest<CalendarCubit, CalendarState>(
    'toggles a task and reloads the month',
    build: () {
      when(() => repository.toggleEventStatus('event-1', true))
          .thenAnswer((_) async {});
      when(() => repository.getEventsForMonth(any()))
          .thenAnswer((_) async => [event.copyWith(isCompleted: true)]);
      when(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).thenAnswer((_) async => []);
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.toggleStatus(event),
    expect: () => [
      CalendarLoaded(
        events: [event.copyWith(isCompleted: true)],
        focusedMonth: DateTime(2026, 12),
      ),
      CalendarLoading(previousEvents: [event.copyWith(isCompleted: true)]),
      CalendarLoaded(
        events: [event.copyWith(isCompleted: true)],
        focusedMonth: DateTime(2026, 12),
        upcomingLoaded: true,
      ),
    ],
    verify: (_) {
      verify(() => repository.toggleEventStatus('event-1', true)).called(1);
      verify(() => repository.getEventsForMonth(any())).called(1);
      verify(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).called(1);
    },
  );

  blocTest<CalendarCubit, CalendarState>(
    'updates an event and refreshes the month and upcoming reminders',
    build: () {
      final updatedEvent = event.copyWith(title: 'Rent paid');
      when(() => repository.updateEvent(updatedEvent)).thenAnswer((_) async {});
      when(() => repository.getEventsForMonth(any()))
          .thenAnswer((_) async => [updatedEvent]);
      when(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).thenAnswer((_) async => []);
      return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.updateEvent(event.copyWith(title: 'Rent paid')),
    expect: () => [
      CalendarLoaded(
        events: [event.copyWith(title: 'Rent paid')],
        focusedMonth: DateTime(2026, 12),
      ),
      CalendarLoading(previousEvents: [event.copyWith(title: 'Rent paid')]),
      CalendarLoaded(
        events: [event.copyWith(title: 'Rent paid')],
        focusedMonth: DateTime(2026, 12),
        upcomingLoaded: true,
      ),
    ],
    verify: (_) {
      verify(() => repository.updateEvent(event.copyWith(title: 'Rent paid')))
          .called(1);
      verify(() => repository.getEventsForMonth(any())).called(1);
      verify(() => repository.getEventsBetween(
            start: any(named: 'start'),
            end: any(named: 'end'),
          )).called(1);
    },
  );

  blocTest<CalendarCubit, CalendarState>(
    'moves an event to trash instead of deleting it permanently',
    build: () {
          when(() => repository.moveEventToTrash('event-1'))
              .thenAnswer((_) async {});
          when(() => repository.getEventsForMonth(any()))
              .thenAnswer((_) async => []);
          when(() => repository.getEventsBetween(
                start: any(named: 'start'),
                end: any(named: 'end'),
              )).thenAnswer((_) async => []);
          return CalendarCubit(eventRepository: repository);
    },
    act: (cubit) => cubit.deleteEvent('event-1'),
    expect: () => [
          CalendarLoaded(
            events: const [],
            focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
          ),
          const CalendarLoading(),
          CalendarLoaded(
            events: const [],
            focusedMonth: DateTime(DateTime.now().year, DateTime.now().month),
            upcomingLoaded: true,
          ),
    ],
    verify: (_) {
          verify(() => repository.moveEventToTrash('event-1')).called(1);
          verifyNever(() => repository.permanentlyDeleteEvent(any()));
    },
  );
}
