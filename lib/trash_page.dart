import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'app_colors.dart';
import 'features/auth/auth_cubit.dart';
import 'features/calendar/calendar_cubit.dart';
import 'features/calendar/calendar_state.dart';
import 'features/diary/diary_cubit.dart';
import 'localization.dart';
import 'models/event_model.dart';
import 'theme_notifier.dart';

class TrashPage extends StatelessWidget {
  const TrashPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        if (context.read<AuthCubit>().currentUser == null) {
          return Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.white,
            appBar: AppBar(
              title: Text(AppLocalizations.translate('trash')),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            body: Center(
              child: Text(
                AppLocalizations.translate('login_again'),
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),
            ),
          );
        }

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            backgroundColor: isDark ? Colors.black : Colors.white,
            appBar: AppBar(
              title: Text(AppLocalizations.translate('trash')),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                  onPressed: onToggleTheme,
                  tooltip: isDark
                      ? AppLocalizations.translate('light_mode')
                      : AppLocalizations.translate('dark_mode'),
                ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(
                    icon: const Icon(Icons.book_outlined),
                    text: AppLocalizations.translate('diary_trash'),
                  ),
                  Tab(
                    icon: const Icon(Icons.event_busy_outlined),
                    text: AppLocalizations.translate('calendar_trash'),
                  ),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _buildDiaryTrash(context, isDark),
                _buildCalendarTrash(context, isDark),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDiaryTrash(BuildContext context, bool isDark) {
    return StreamBuilder(
      stream: context.read<DiaryCubit>().trashEntries,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _trashError(snapshot.error!, isDark);
        }
        final entries = snapshot.data ?? const [];
        if (entries.isEmpty) {
          return _emptyTrash(
            isDark,
            AppLocalizations.currentLanguage == 'ms'
                ? 'Tiada entri dalam tong sampah'
                : 'No entries in trash',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final date = entry.deletedAt ?? DateTime.now();
            final id = entry.id;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: isDark ? Colors.grey[850] : Colors.white,
              child: ListTile(
                leading: Text(
                  _emojiForFeeling(entry.feeling),
                  style: const TextStyle(fontSize: 30),
                ),
                title: Text(
                  entry.feeling,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    Text(
                      'Dipadam: ${DateFormat('dd MMM yyyy, HH:mm').format(date)}',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.restore, color: Colors.green),
                      onPressed:
                          id == null ? null : () => _restoreEntry(context, id),
                      tooltip: AppLocalizations.translate('restore'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      onPressed: id == null
                          ? null
                          : () => _confirmPermanentDelete(context, id),
                      tooltip:
                          AppLocalizations.translate('delete_permanent'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCalendarTrash(BuildContext context, bool isDark) {
    return StreamBuilder<List<EventModel>>(
      stream: context.read<CalendarCubit>().deletedEvents,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _trashError(snapshot.error!, isDark);
        }
        final events = snapshot.data ?? const <EventModel>[];
        if (events.isEmpty) {
          return _emptyTrash(
            isDark,
            AppLocalizations.translate('no_calendar_events_in_trash'),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: events.length,
          itemBuilder: (context, index) {
            final event = events[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: isDark ? Colors.grey[850] : Colors.white,
              child: ListTile(
                leading: Icon(
                  _eventIcon(event.type),
                  color: _eventColor(event.type),
                ),
                title: Text(
                  event.title,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                subtitle: Text(
                  '${AppLocalizations.translate(event.type.name)} • '
                  '${DateFormat.yMMMd().format(event.date)}',
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.restore, color: Colors.green),
                      tooltip: AppLocalizations.translate('restore'),
                      onPressed: event.id == null
                          ? null
                          : () => _restoreCalendarEvent(context, event.id!),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_forever, color: Colors.red),
                      tooltip:
                          AppLocalizations.translate('delete_permanent'),
                      onPressed: event.id == null
                          ? null
                          : () => _confirmPermanentDeleteCalendarEvent(
                                context,
                                event.id!,
                              ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _emptyTrash(bool isDark, String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.delete_outline,
            size: 60,
            color: isDark ? Colors.grey.shade600 : Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 16,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _trashError(Object error, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '${AppLocalizations.translate('error')}: $error',
          textAlign: TextAlign.center,
          style: TextStyle(color: isDark ? Colors.white70 : Colors.red),
        ),
      ),
    );
  }

  Future<void> _restoreEntry(BuildContext context, String id) async {
    try {
      await context.read<DiaryCubit>().restoreDiary(id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('entry_restored')),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppLocalizations.translate('error')}: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _restoreCalendarEvent(BuildContext context, String id) async {
    final cubit = context.read<CalendarCubit>();
    final restored = await cubit.restoreEventFromTrash(id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          restored
              ? AppLocalizations.translate('event_restored')
              : '${AppLocalizations.translate('error')}: '
                  '${_calendarError(cubit)}',
        ),
        backgroundColor: restored ? Colors.green : Colors.red,
      ),
    );
  }

  Future<void> _confirmPermanentDeleteCalendarEvent(
    BuildContext context,
    String id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (dialogContext, isDark, _) => AlertDialog(
          backgroundColor: isDark ? Colors.grey[850] : Colors.white,
          title: Text(
            AppLocalizations.translate('delete_title'),
            style: TextStyle(color: isDark ? Colors.white : Colors.black),
          ),
          content: Text(
            AppLocalizations.translate('event_delete_confirm_perm'),
            style: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppLocalizations.translate('cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                AppLocalizations.translate('delete_permanent'),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final cubit = context.read<CalendarCubit>();
    final deleted = await cubit.permanentlyDeleteEvent(id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleted
              ? AppLocalizations.translate('event_deleted_perm')
              : '${AppLocalizations.translate('error')}: '
                  '${_calendarError(cubit)}',
        ),
        backgroundColor: deleted ? Colors.red : Colors.red.shade700,
      ),
    );
  }

  String _calendarError(CalendarCubit cubit) {
    final state = cubit.state;
    return state is CalendarError
        ? state.message
        : AppLocalizations.translate('error');
  }

  Future<void> _confirmPermanentDelete(
    BuildContext context,
    String id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (dialogContext, isDark, _) => AlertDialog(
          backgroundColor: isDark ? Colors.grey[850] : Colors.white,
          title: Text(
            AppLocalizations.translate('delete_title'),
            style: TextStyle(color: isDark ? Colors.white : Colors.black),
          ),
          content: Text(
            AppLocalizations.translate('delete_confirm_perm'),
            style: TextStyle(
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppLocalizations.translate('cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                AppLocalizations.translate('delete_permanent'),
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await context.read<DiaryCubit>().permanentlyDeleteDiary(id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('entry_deleted_perm')),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppLocalizations.translate('error')}: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _emojiForFeeling(String feeling) =>
      const {
        'Happy': '😊',
        'Sad': '😭',
        'Angry': '🤬',
        'Excited': '🤩',
        'Amazed': '😲',
      }[feeling] ??
      '😐';

  IconData _eventIcon(EventType type) => switch (type) {
        EventType.task => Icons.task_alt,
        EventType.birthday => Icons.cake,
        EventType.period => Icons.favorite,
      };

  Color _eventColor(EventType type) => switch (type) {
        EventType.task => Colors.blue,
        EventType.birthday => Colors.amber,
        EventType.period => Colors.pink,
      };
}
