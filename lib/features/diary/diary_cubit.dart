import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/diary_repository.dart';
import '../../models/diary_entry.dart';
import 'diary_state.dart';

class DiaryCubit extends Cubit<DiaryState> {
  DiaryCubit({required DiaryRepository diaryRepository})
      : _diaryRepository = diaryRepository,
        super(const DiaryInitial());

  final DiaryRepository _diaryRepository;
  List<DiaryEntry> _entries = const [];
  String _searchQuery = '';
  bool _hasFetched = false;
  StreamSubscription<List<DiaryEntry>>? _entriesSubscription;
  Stream<List<DiaryEntry>>? _trashEntriesStream;

  Stream<List<DiaryEntry>> get trashEntries =>
      _trashEntriesStream ??= _diaryRepository.watchDeletedEntries();

  Future<void> fetchDiaries() async {
    _emitLoading();
    await _entriesSubscription?.cancel();
    try {
      _entriesSubscription = _diaryRepository.watchEntries().listen(
        (entries) {
          _entries = entries;
          _hasFetched = true;
          emit(_loaded());
        },
        onError: (Object error) => _emitError(error),
      );
    } catch (error) {
      _emitError(error);
    }
  }

  Future<void> stopWatchingEntries() async {
    await _entriesSubscription?.cancel();
    _entriesSubscription = null;
  }

  Future<bool> addDiary(DiaryEntry entry) async {
    _emitLoading();
    try {
      final id = await _diaryRepository.createEntry(entry);
      final savedEntry = DiaryEntry(
        id: id,
        userId: entry.userId,
        feeling: entry.feeling,
        description: entry.description,
        createdAt: entry.createdAt,
        location: entry.location,
        weather: entry.weather,
      );
      _entries = [
        savedEntry,
        ..._entries.where((existing) => existing.id != id),
      ];
      _hasFetched = true;
      emit(_loaded(message: 'Diary entry saved.'));
      return true;
    } catch (error) {
      _emitError(error);
      return false;
    }
  }

  Future<void> deleteDiary(String id) {
    return _mutate(
      () => _diaryRepository.moveToTrash(id),
      'Diary entry moved to trash.',
    );
  }

  Future<void> updateDiary(DiaryEntry entry) {
    return _mutate(
      () => _diaryRepository.updateEntry(entry),
      'Diary entry updated.',
    );
  }

  Future<void> restoreDiary(String id) => _diaryRepository.restoreFromTrash(id);

  Future<void> permanentlyDeleteDiary(String id) =>
      _diaryRepository.permanentlyDelete(id);

  void searchDiary(String query) {
    _searchQuery = query;
    if (_hasFetched) emit(_loaded());
  }

  Future<void> _mutate(
    Future<void> Function() operation,
    String successMessage,
  ) async {
    _emitLoading();
    try {
      await operation();
      _entries = await _diaryRepository.watchEntries().first;
      _hasFetched = true;
      emit(_loaded(message: successMessage));
    } catch (error) {
      _emitError(error);
    }
  }

  void _emitLoading() {
    emit(DiaryLoading(
      previousEntries: _hasFetched ? List.unmodifiable(_entries) : null,
      searchQuery: _searchQuery,
    ));
  }

  void _emitError(Object error) {
    emit(DiaryError(
      message: error.toString(),
      previousEntries: _hasFetched ? List.unmodifiable(_entries) : null,
      searchQuery: _searchQuery,
    ));
  }

  DiaryLoaded _loaded({String? message}) => DiaryLoaded(
        entries: List.unmodifiable(_entries),
        searchQuery: _searchQuery,
        message: message,
      );

  @override
  Future<void> close() async {
    await _entriesSubscription?.cancel();
    await super.close();
  }
}
