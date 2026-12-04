import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'di/service_locator.dart';
import 'features/auth/auth_cubit.dart';
import 'features/auth/auth_state.dart';
import 'features/diary/diary_cubit.dart';
import 'features/diary/diary_state.dart';
import 'localization.dart';
import 'login_page.dart';
import 'models/diary_entry.dart';
import 'profile_page.dart';
import 'settings_page.dart';
import 'theme_notifier.dart';
import 'trash_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
    this.customTitle = 'Diary',
  });

  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;
  final String customTitle;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<DiaryCubit, DiaryState>(
          listener: (context, state) {
            final messenger = ScaffoldMessenger.of(context);
            if (state is DiaryError) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Diary error: ${state.message}'),
                  backgroundColor: Colors.red.shade700,
                ),
              );
            } else if (state is DiaryLoaded && state.message != null) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(state.message!),
                  backgroundColor: Colors.teal,
                ),
              );
            }
          },
        ),
        BlocListener<AuthCubit, AuthState>(
          listener: (context, state) {
            if (state is AuthSuccess && state.user == null) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(
                  builder: (_) => LoginPage(
                    onToggleTheme: onToggleTheme,
                    onLanguageChange: onLanguageChange,
                  ),
                ),
                (route) => false,
              );
            } else if (state is AuthError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.red.shade700,
                ),
              );
            }
          },
        ),
      ],
      child: ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (context, isDark, _) => Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          appBar: AppBar(
            title: Text(customTitle),
            backgroundColor: const Color(0xFF009688),
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                tooltip: AppLocalizations.translate('mood_stats'),
                icon: const Icon(Icons.bar_chart),
                onPressed: () => _showMoodStats(context),
              ),
              IconButton(
                tooltip: isDark
                    ? AppLocalizations.translate('light_mode')
                    : AppLocalizations.translate('dark_mode'),
                icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                onPressed: onToggleTheme,
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'settings') {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SettingsPage(
                          onToggleTheme: onToggleTheme,
                          onLanguageChange: onLanguageChange,
                        ),
                      ),
                    );
                  } else {
                    context.read<AuthCubit>().logout();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'settings',
                    child: Text(AppLocalizations.translate('settings')),
                  ),
                  PopupMenuItem(
                    value: 'logout',
                    child: Text(AppLocalizations.translate('logout')),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                const _WeatherBanner(),
                Expanded(
                  child: BlocBuilder<DiaryCubit, DiaryState>(
                    builder: (context, state) {
                      if (state is DiaryInitial ||
                          (state is DiaryLoading &&
                              state.previousEntries == null)) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF009688),
                          ),
                        );
                      }

                      if (state is DiaryError &&
                          state.previousEntries == null) {
                        return _LoadError(
                          message: state.message,
                          onRetry: context.read<DiaryCubit>().fetchDiaries,
                        );
                      }

                      final entries = switch (state) {
                        DiaryLoaded(:final entries) => entries,
                        DiaryLoading(:final previousEntries) =>
                          previousEntries ?? const <DiaryEntry>[],
                        DiaryError(:final previousEntries) =>
                          previousEntries ?? const <DiaryEntry>[],
                        _ => const <DiaryEntry>[],
                      };
                      final searchQuery = switch (state) {
                        DiaryLoaded(:final searchQuery) => searchQuery,
                        DiaryLoading(:final searchQuery) => searchQuery,
                        DiaryError(:final searchQuery) => searchQuery,
                        _ => '',
                      };
                      final filteredEntries =
                          _filterEntries(entries, searchQuery);

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                            child: TextField(
                              onChanged: context.read<DiaryCubit>().searchDiary,
                              decoration: InputDecoration(
                                hintText:
                                    AppLocalizations.translate('search_hint'),
                                prefixIcon: const Icon(Icons.search),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          if (state is DiaryLoading)
                            const LinearProgressIndicator(
                              color: Color(0xFF009688),
                            ),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                              children: [
                                Text(
                                  AppLocalizations.translate('create_diary'),
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _DiaryComposer(
                                  userId: context
                                          .read<AuthCubit>()
                                          .currentUser
                                          ?.uid ??
                                      '',
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  AppLocalizations.translate('diary'),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (filteredEntries.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 32,
                                    ),
                                    child: Center(
                                      child: Text(
                                        searchQuery.isEmpty
                                            ? AppLocalizations.translate(
                                                'no_entries',
                                              )
                                            : AppLocalizations.translate(
                                                'no_match',
                                              ),
                                      ),
                                    ),
                                  )
                                else
                                  ...filteredEntries.map(
                                    (entry) => _DiaryCard(
                                      entry: entry,
                                      onView: () => _showEntryDetails(
                                        context,
                                        entry,
                                      ),
                                      onEdit: () => _showEditDialog(
                                        context,
                                        entry,
                                      ),
                                      onDelete: () => _confirmDelete(
                                        context,
                                        entry,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: 0,
            selectedItemColor: const Color(0xFF009688),
            items: [
              BottomNavigationBarItem(
                icon: const Icon(Icons.home),
                label: AppLocalizations.translate('diary'),
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.delete_outline),
                label: AppLocalizations.translate('trash'),
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.person_outline),
                label: AppLocalizations.translate('profile'),
              ),
            ],
            onTap: (index) {
              if (index == 1) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BlocProvider<DiaryCubit>(
                      create: (_) => getIt<DiaryCubit>(),
                      child: TrashPage(
                        onToggleTheme: onToggleTheme,
                        onLanguageChange: onLanguageChange,
                      ),
                    ),
                  ),
                );
              } else if (index == 2) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfilePage(
                      onToggleTheme: onToggleTheme,
                      onLanguageChange: onLanguageChange,
                    ),
                  ),
                );
              }
            },
          ),
        ),
      ),
    );
  }

  List<DiaryEntry> _filterEntries(List<DiaryEntry> entries, String query) {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return entries;
    return entries
        .where(
          (entry) =>
              entry.description.toLowerCase().contains(normalizedQuery) ||
              entry.feeling.toLowerCase().contains(normalizedQuery),
        )
        .toList(growable: false);
  }

  void _showMoodStats(BuildContext context) {
    final state = context.read<DiaryCubit>().state;
    final entries = switch (state) {
      DiaryLoaded(:final entries) => entries,
      DiaryLoading(:final previousEntries) =>
        previousEntries ?? const <DiaryEntry>[],
      DiaryError(:final previousEntries) =>
        previousEntries ?? const <DiaryEntry>[],
      _ => const <DiaryEntry>[],
    };

    if (entries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('no_stats_data')),
        ),
      );
      return;
    }

    final counts = <String, int>{};
    for (final entry in entries) {
      counts.update(entry.feeling, (count) => count + 1, ifAbsent: () => 1);
    }

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('mood_stats')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: counts.entries
              .map(
                (entry) => ListTile(
                  leading: Text(_emojiFor(entry.key)),
                  title: Text(entry.key),
                  trailing: Text(entry.value.toString()),
                ),
              )
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.translate('ok')),
          ),
        ],
      ),
    );
  }

  void _showEntryDetails(BuildContext context, DiaryEntry entry) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${_emojiFor(entry.feeling)} ${entry.feeling}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(entry.description),
              const SizedBox(height: 16),
              if (entry.createdAt != null)
                Text(DateFormat.yMMMd().add_jm().format(entry.createdAt!)),
              if (entry.location.isNotEmpty)
                Text('Location: ${entry.location}'),
              if (entry.weather.isNotEmpty) Text('Weather: ${entry.weather}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppLocalizations.translate('ok')),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditDialog(BuildContext context, DiaryEntry entry) {
    final cubit = context.read<DiaryCubit>();
    return showDialog<void>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: _EditDiaryDialog(entry: entry),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, DiaryEntry entry) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.translate('delete_title')),
        content: Text(AppLocalizations.translate('delete_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.translate('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              AppLocalizations.translate('delete'),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    if (shouldDelete != true || entry.id == null) return;
    if (!context.mounted) return;
    await context.read<DiaryCubit>().deleteDiary(entry.id!);
  }
}

class _DiaryCard extends StatelessWidget {
  const _DiaryCard({
    required this.entry,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  final DiaryEntry entry;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final date = entry.createdAt == null
        ? ''
        : DateFormat.yMMMd().add_jm().format(entry.createdAt!);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onView,
        leading: Text(
          _emojiFor(entry.feeling),
          style: const TextStyle(fontSize: 30),
        ),
        title: Text(entry.feeling),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (date.isNotEmpty) Text(date),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'edit',
              child: Text(AppLocalizations.translate('edit')),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(AppLocalizations.translate('delete')),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiaryComposer extends StatefulWidget {
  const _DiaryComposer({required this.userId});

  final String userId;

  @override
  State<_DiaryComposer> createState() => _DiaryComposerState();
}

class _DiaryComposerState extends State<_DiaryComposer> {
  static const _feelings = ['Happy', 'Sad', 'Angry', 'Excited', 'Amazed'];
  final _descriptionController = TextEditingController();
  final _selectedFeeling = ValueNotifier<String>('Happy');
  final _isListening = ValueNotifier<bool>(false);
  final _speech = stt.SpeechToText();

  @override
  void dispose() {
    _descriptionController.dispose();
    _selectedFeeling.dispose();
    _isListening.dispose();
    _speech.cancel();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening.value) {
      await _speech.stop();
      _isListening.value = false;
      return;
    }

    final available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          _isListening.value = false;
        }
      },
    );
    if (!mounted) return;
    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('speech_unavailable')),
        ),
      );
      return;
    }

    _isListening.value = true;
    await _speech.listen(
      onResult: (result) {
        _descriptionController.value = TextEditingValue(
          text: result.recognizedWords,
          selection: TextSelection.collapsed(
            offset: result.recognizedWords.length,
          ),
        );
      },
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        cancelOnError: true,
      ),
    );
  }

  Future<void> _saveDiary({
    required String location,
    required String weather,
  }) async {
    final description = _descriptionController.text.trim();
    if (description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.translate('please_enter_description')),
        ),
      );
      return;
    }
    if (widget.userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in before saving a diary entry.')),
      );
      return;
    }

    final cubit = context.read<DiaryCubit>();
    await cubit.addDiary(
      DiaryEntry(
        userId: widget.userId,
        feeling: _selectedFeeling.value,
        description: description,
        createdAt: DateTime.now(),
        location: location,
        weather: weather,
      ),
    );
    if (!mounted || cubit.state is! DiaryLoaded) return;
    _descriptionController.clear();
    _selectedFeeling.value = 'Happy';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_WeatherData>(
      future: _WeatherBanner._weather,
      builder: (context, snapshot) => _buildComposer(
        context,
        location: snapshot.data?.location ?? '',
        weather: snapshot.data == null
            ? ''
            : '${snapshot.data!.icon} ${snapshot.data!.temperature}',
      ),
    );
  }

  Widget _buildComposer(
    BuildContext context, {
    required String location,
    required String weather,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            ValueListenableBuilder<String>(
              valueListenable: _selectedFeeling,
              builder: (context, feeling, _) => DropdownButtonFormField<String>(
                initialValue: feeling,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'How are you feeling?',
                ),
                items: _feelings
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text('${_emojiFor(value)}  $value'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) _selectedFeeling.value = value;
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: AppLocalizations.translate('whats_mind'),
                border: const OutlineInputBorder(),
                suffixIcon: ValueListenableBuilder<bool>(
                  valueListenable: _isListening,
                  builder: (context, listening, _) => IconButton(
                    tooltip: listening ? 'Stop voice input' : 'Voice input',
                    onPressed: _toggleListening,
                    icon: Icon(
                      listening ? Icons.mic : Icons.mic_none,
                      color: listening ? Colors.red : const Color(0xFF009688),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _saveDiary(
                  location: location,
                  weather: weather,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF009688),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.save_outlined),
                label: Text(AppLocalizations.translate('save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditDiaryDialog extends StatefulWidget {
  const _EditDiaryDialog({required this.entry});

  final DiaryEntry entry;

  @override
  State<_EditDiaryDialog> createState() => _EditDiaryDialogState();
}

class _EditDiaryDialogState extends State<_EditDiaryDialog> {
  late final TextEditingController _descriptionController =
      TextEditingController(text: widget.entry.description);
  late final ValueNotifier<String> _feeling =
      ValueNotifier<String>(widget.entry.feeling);

  @override
  void dispose() {
    _descriptionController.dispose();
    _feeling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const feelings = ['Happy', 'Sad', 'Angry', 'Excited', 'Amazed'];
    return AlertDialog(
      title: Text(AppLocalizations.translate('edit_diary')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<String>(
            valueListenable: _feeling,
            builder: (context, value, _) => DropdownButtonFormField<String>(
              initialValue: feelings.contains(value) ? value : feelings.first,
              items: feelings
                  .map(
                    (feeling) => DropdownMenuItem(
                      value: feeling,
                      child: Text('${_emojiFor(feeling)}  $feeling'),
                    ),
                  )
                  .toList(),
              onChanged: (feeling) {
                if (feeling != null) _feeling.value = feeling;
              },
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: AppLocalizations.translate('whats_mind'),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.translate('cancel')),
        ),
        ElevatedButton(
          onPressed: () {
            final id = widget.entry.id;
            if (id == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('This diary entry has no ID.')),
              );
              return;
            }
            context.read<DiaryCubit>().updateDiary(
                  widget.entry.copyWith(
                    feeling: _feeling.value,
                    description: _descriptionController.text.trim(),
                  ),
                );
            Navigator.pop(context);
          },
          child: Text(AppLocalizations.translate('save')),
        ),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 56, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: onRetry,
              child: Text(AppLocalizations.translate('retry')),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherBanner extends StatelessWidget {
  const _WeatherBanner();

  static final Future<_WeatherData> _weather = _loadWeather();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_WeatherData>(
      future: _weather,
      builder: (context, snapshot) {
        final content = snapshot.hasData
            ? Row(
                children: [
                  Text(
                    snapshot.data!.icon,
                    style: const TextStyle(fontSize: 28),
                  ),
                  const SizedBox(width: 8),
                  Text(snapshot.data!.temperature),
                  const SizedBox(width: 16),
                  const Icon(Icons.location_on_outlined, size: 18),
                  const SizedBox(width: 4),
                  Expanded(child: Text(snapshot.data!.location)),
                ],
              )
            : snapshot.hasError
                ? Text('Weather/location unavailable: ${snapshot.error}')
                : const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF009688).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: content,
        );
      },
    );
  }

  static Future<_WeatherData> _loadWeather() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Location services are disabled.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Location permission was not granted.');
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.best,
    );
    final uri = Uri.https(
      'api.open-meteo.com',
      '/v1/forecast',
      {
        'latitude': '${position.latitude}',
        'longitude': '${position.longitude}',
        'current_weather': 'true',
      },
    );
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw StateError('Weather service returned ${response.statusCode}.');
    }
    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> ||
        body['current_weather'] is! Map<String, dynamic>) {
      throw const FormatException('Weather service returned invalid data.');
    }

    final current = body['current_weather'] as Map<String, dynamic>;
    final temperature = current['temperature'];
    final code = current['weathercode'];
    if (temperature is! num || code is! num) {
      throw const FormatException(
          'Weather response is missing current values.');
    }
    return _WeatherData(
      temperature: '${temperature.round()}°C',
      icon: _weatherIcon(code.toInt()),
      location:
          '${position.latitude.toStringAsFixed(2)}, ${position.longitude.toStringAsFixed(2)}',
    );
  }
}

class _WeatherData {
  const _WeatherData({
    required this.temperature,
    required this.icon,
    required this.location,
  });

  final String temperature;
  final String icon;
  final String location;
}

String _emojiFor(String feeling) =>
    const {
      'Happy': '😊',
      'Sad': '😭',
      'Angry': '🤬',
      'Excited': '🤩',
      'Amazed': '😲',
    }[feeling] ??
    '😊';

String _weatherIcon(int code) {
  if (code == 0) return '☀️';
  if (code <= 3) return '⛅';
  if (code <= 49) return '🌫️';
  if (code <= 69) return '🌧️';
  if (code <= 79) return '❄️';
  if (code <= 99) return '⛈️';
  return '🌤️';
}
