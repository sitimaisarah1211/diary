import 'dart:async';
import 'dart:typed_data';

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
  bool? addResult;
  const entry = DiaryEntry(
    id: 'entry-1',
    userId: 'user-1',
    feeling: 'Happy',
    description: 'A good day',
  );

  setUp(() {
    repository = MockDiaryRepository();
    addResult = null;
  });

  blocTest<DiaryCubit, DiaryState>(
    'emits loaded state when adding a diary succeeds',
    build: () {
      when(() => repository.createEntry(any())).thenAnswer((_) async => entry);
      return DiaryCubit(diaryRepository: repository);
    },
    act: (cubit) async {
      addResult = await cubit.addDiary(entry);
    },
    expect: () => const [
      DiaryLoading(),
      DiaryLoaded(
        entries: [entry],
        message: 'Diary entry saved.',
      ),
    ],
    verify: (_) {
      expect(addResult, isTrue);
      verify(() => repository.createEntry(entry)).called(1);
      verifyNever(() => repository.watchEntries());
    },
  );

  blocTest<DiaryCubit, DiaryState>(
    'emits error state when adding a diary fails',
    build: () {
      when(() => repository.createEntry(any()))
          .thenThrow(StateError('Firestore write failed'));
      return DiaryCubit(diaryRepository: repository);
    },
    act: (cubit) async {
      addResult = await cubit.addDiary(entry);
    },
    expect: () => const [
      DiaryLoading(),
      DiaryError(message: 'Bad state: Firestore write failed'),
    ],
    verify: (_) {
      expect(addResult, isFalse);
      verify(() => repository.createEntry(entry)).called(1);
      verifyNever(() => repository.watchEntries());
    },
  );

  blocTest<DiaryCubit, DiaryState>(
    'saves compressed photo data with the diary entry',
    build: () {
      when(
        () => repository.createEntry(
          any(),
          imageBytes: any(named: 'imageBytes'),
        ),
      ).thenAnswer(
        (_) async => entry.copyWith(photoData: 'compressed-photo-data'),
      );
      return DiaryCubit(diaryRepository: repository);
    },
    act: (cubit) async {
      addResult = await cubit.addDiary(
        entry,
        imageBytes: Uint8List.fromList([1, 2, 3]),
      );
    },
    expect: () => [
      const DiaryLoading(),
      DiaryLoaded(
        entries: [
          entry.copyWith(photoData: 'compressed-photo-data'),
        ],
        message: 'Diary entry saved.',
      ),
    ],
    verify: (_) {
      expect(addResult, isTrue);
      verify(
        () => repository.createEntry(
          entry,
          imageBytes: any(named: 'imageBytes'),
        ),
      ).called(1);
    },
  );

  test('stops listening to diary snapshots before signing out', () async {
    final snapshots = StreamController<List<DiaryEntry>>();
    when(() => repository.watchEntries()).thenAnswer((_) => snapshots.stream);
    final cubit = DiaryCubit(diaryRepository: repository);

    await cubit.fetchDiaries();
    snapshots.add(const [entry]);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state, const DiaryLoaded(entries: [entry]));

    await cubit.stopWatchingEntries();
    snapshots.add(const []);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state, const DiaryLoaded(entries: [entry]));

    await cubit.close();
    await snapshots.close();
  });
}
