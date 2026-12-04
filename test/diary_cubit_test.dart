import 'package:bloc_test/bloc_test.dart';
import 'package:diary_app/data/repositories/diary_repository.dart';
import 'package:diary_app/features/diary/diary_cubit.dart';
import 'package:diary_app/features/diary/diary_state.dart';
import 'package:diary_app/models/diary_entry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDiaryRepository extends Mock implements DiaryRepository {}

class FakeDiaryEntry extends Fake implements DiaryEntry {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeDiaryEntry());
  });

  late MockDiaryRepository repository;
  const entry = DiaryEntry(
    id: 'entry-1',
    userId: 'user-1',
    feeling: 'Happy',
    description: 'A good day',
  );

  setUp(() {
    repository = MockDiaryRepository();
  });

  blocTest<DiaryCubit, DiaryState>(
    'emits loaded state when adding a diary succeeds',
    build: () {
      when(() => repository.createEntry(any()))
          .thenAnswer((_) async => 'entry-1');
      when(() => repository.watchEntries())
          .thenAnswer((_) => Stream.value(const [entry]));
      return DiaryCubit(diaryRepository: repository);
    },
    act: (cubit) => cubit.addDiary(entry),
    expect: () => const [
      DiaryLoading(),
      DiaryLoaded(
        entries: [entry],
        message: 'Diary entry saved.',
      ),
    ],
    verify: (_) {
      verify(() => repository.createEntry(entry)).called(1);
      verify(() => repository.watchEntries()).called(1);
    },
  );

  blocTest<DiaryCubit, DiaryState>(
    'emits error state when adding a diary fails',
    build: () {
      when(() => repository.createEntry(any()))
          .thenThrow(StateError('Firestore write failed'));
      return DiaryCubit(diaryRepository: repository);
    },
    act: (cubit) => cubit.addDiary(entry),
    expect: () => const [
      DiaryLoading(),
      DiaryError(message: 'Bad state: Firestore write failed'),
    ],
    verify: (_) {
      verify(() => repository.createEntry(entry)).called(1);
      verifyNever(() => repository.watchEntries());
    },
  );
}
