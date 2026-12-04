import 'package:equatable/equatable.dart';

import '../../models/diary_entry.dart';

abstract class DiaryState extends Equatable {
  const DiaryState();
}

class DiaryInitial extends DiaryState {
  const DiaryInitial();

  @override
  List<Object?> get props => [];
}

class DiaryLoading extends DiaryState {
  const DiaryLoading({
    this.previousEntries,
    this.searchQuery = '',
  });

  final List<DiaryEntry>? previousEntries;
  final String searchQuery;

  @override
  List<Object?> get props => [previousEntries, searchQuery];
}

class DiaryLoaded extends DiaryState {
  const DiaryLoaded({
    required this.entries,
    this.searchQuery = '',
    this.message,
  });

  final List<DiaryEntry> entries;
  final String searchQuery;
  final String? message;

  List<DiaryEntry> get filteredEntries {
    final query = searchQuery.trim().toLowerCase();
    if (query.isEmpty) return entries;
    return entries
        .where(
          (entry) =>
              entry.description.toLowerCase().contains(query) ||
              entry.feeling.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  @override
  List<Object?> get props => [entries, searchQuery, message];
}

class DiaryError extends DiaryState {
  const DiaryError({
    required this.message,
    this.previousEntries,
    this.searchQuery = '',
  });

  final String message;
  final List<DiaryEntry>? previousEntries;
  final String searchQuery;

  @override
  List<Object?> get props => [message, previousEntries, searchQuery];
}
