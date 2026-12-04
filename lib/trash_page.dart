import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'features/auth/auth_cubit.dart';
import 'features/diary/diary_cubit.dart';
import 'localization.dart';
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
              backgroundColor: const Color(0xFF009688),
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

        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          appBar: AppBar(
            title: Text(AppLocalizations.translate('trash')),
            backgroundColor: const Color(0xFF009688),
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
          ),
          body: StreamBuilder(
            stream: context.read<DiaryCubit>().trashEntries,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      '${AppLocalizations.translate('error')}: ${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.red,
                      ),
                    ),
                  ),
                );
              }
              final entries = snapshot.data ?? const [];
              if (entries.isEmpty) {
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
                        AppLocalizations.currentLanguage == 'ms'
                            ? 'Tiada entri dalam tong sampah'
                            : 'No entries in trash',
                        style: TextStyle(
                          fontSize: 16,
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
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
                            icon: const Icon(
                              Icons.restore,
                              color: Colors.green,
                            ),
                            onPressed: id == null
                                ? null
                                : () => _restoreEntry(context, id),
                            tooltip: 'Pulihkan',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_forever,
                              color: Colors.red,
                            ),
                            onPressed: id == null
                                ? null
                                : () => _confirmPermanentDelete(context, id),
                            tooltip: 'Padam kekal',
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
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
}
