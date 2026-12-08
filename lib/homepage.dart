import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:confetti/confetti.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'app_colors.dart';
import 'di/service_locator.dart';
import 'auth_navigation.dart';
import 'features/auth/auth_cubit.dart';
import 'features/calendar/calendar_cubit.dart';
import 'features/calendar/calendar_page.dart';
import 'features/calendar/upcoming_reminders.dart';
import 'features/diary/diary_cubit.dart';
import 'features/diary/diary_state.dart';
import 'localization.dart';
import 'models/diary_entry.dart';
import 'profile_page.dart';
import 'settings_page.dart';
import 'theme_notifier.dart';
import 'trash_page.dart';
import 'widgets/shake_detector.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  @override
  Widget build(BuildContext context) {
    final firebaseDisplayName =
        FirebaseAuth.instance.currentUser?.displayName?.trim();
    final displayName =
        firebaseDisplayName == null || firebaseDisplayName.isEmpty
            ? 'User'
            : firebaseDisplayName;
    return BlocListener<DiaryCubit, DiaryState>(
      listener: (context, state) {
        final messenger = ScaffoldMessenger.of(context);
        if (state is DiaryError) {
          if (context.read<AuthCubit>().currentUser == null) return;
          messenger.showSnackBar(
            SnackBar(
              content: Text('Diary error: ${state.message}'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        } else if (state is DiaryLoaded &&
            state.message != null &&
            state.message != 'Diary entry saved.') {
          messenger.showSnackBar(
            SnackBar(
              content: Text(state.message!),
              backgroundColor: AppColors.primary,
            ),
          );
        }
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (context, isDark, _) => Stack(
          fit: StackFit.expand,
          children: [
            Scaffold(
              backgroundColor: isDark ? Colors.black : Colors.white,
              drawer: _buildDrawer(context, isDark),
              appBar: AppBar(
                title: Text("$displayName's Diary"),
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                actions: [
                  IconButton(
                    tooltip: AppLocalizations.translate('logout'),
                    icon: const Icon(Icons.logout),
                    onPressed: () => logoutAndNavigateToLogin(
                      context,
                      onToggleTheme: onToggleTheme,
                      onLanguageChange: onLanguageChange,
                      beforeLogout: () =>
                          context.read<DiaryCubit>().stopWatchingEntries(),
                    ),
                  ),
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
                ],
              ),
              body: ShakeDetector(
                onShake: () => _showAddDiarySheet(context),
                child: SafeArea(
                child: Column(
                  children: [
                    const _WeatherBanner(),
                    Expanded(
                      child: BlocBuilder<DiaryCubit, DiaryState>(
                        builder: (context, state) {
                          if (state is DiaryInitial ||
                              (state is DiaryLoading &&
                                  state.previousEntries == null)) {
                            return const _DiarySkeletonList();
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
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 8),
                                child: TextField(
                                  onChanged:
                                      context.read<DiaryCubit>().searchDiary,
                                  decoration: InputDecoration(
                                    hintText: AppLocalizations.translate(
                                        'search_hint'),
                                    prefixIcon: const Icon(Icons.search),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              if (state is DiaryLoading)
                                const LinearProgressIndicator(
                                  color: AppColors.primary,
                                ),
                              Expanded(
                                child: ListView(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 8, 16, 16),
                                  children: [
                                    const UpcomingRemindersSection(),
                                    const SizedBox(height: 16),
                                    Text(
                                      AppLocalizations.translate(
                                          'create_diary'),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        AppLocalizations.translate(
                                          'shake_to_add_diary',
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    _DiaryComposer(
                                      userId: context
                                              .read<AuthCubit>()
                                              .currentUser
                                              ?.uid ??
                                          '',
                                      initialFeeling: 'Happy',
                                    ),
                                    const SizedBox(height: 20),
                                    Text(
                                      '${AppLocalizations.translate('diary')} '
                                      '(${filteredEntries.length})',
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
                                        (entry) => Slidable(
                                          key: ValueKey(
                                            entry.id ?? entry.hashCode,
                                          ),
                                          startActionPane: ActionPane(
                                            motion: const ScrollMotion(),
                                            extentRatio: 0.25,
                                            children: [
                                              SlidableAction(
                                                onPressed: (_) =>
                                                    _showEditDialog(
                                                        context, entry),
                                                backgroundColor: Colors.blue,
                                                foregroundColor: Colors.white,
                                                icon: Icons.edit,
                                                label:
                                                    AppLocalizations.translate(
                                                  'edit',
                                                ),
                                              ),
                                            ],
                                          ),
                                          endActionPane: ActionPane(
                                            motion: const ScrollMotion(),
                                            extentRatio: 0.25,
                                            children: [
                                              SlidableAction(
                                                onPressed: (_) =>
                                                    _confirmDelete(
                                                        context, entry),
                                                backgroundColor: Colors.red,
                                                foregroundColor: Colors.white,
                                                icon: Icons.delete,
                                                label:
                                                    AppLocalizations.translate(
                                                  'delete',
                                                ),
                                              ),
                                            ],
                                          ),
                                          child: _DiaryCard(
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
              ),
              bottomNavigationBar: BottomNavigationBar(
                currentIndex: 0,
                selectedItemColor: AppColors.primary,
                items: [
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.home),
                    label: AppLocalizations.translate('diary'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.calendar_month),
                    label: AppLocalizations.translate('calendar'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.person),
                    label: AppLocalizations.translate('profile'),
                  ),
                ],
                onTap: (index) {
                  if (index == 1) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => BlocProvider<CalendarCubit>.value(
                          value: context.read<CalendarCubit>(),
                          child: CalendarPage(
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
            const _DiaryConfettiOverlay(),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddDiarySheet(BuildContext context) async {
    final userId = context.read<AuthCubit>().currentUser?.uid;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.translate('login_again'))),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => BlocProvider.value(
        value: context.read<DiaryCubit>(),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppLocalizations.translate('create_diary'),
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                _DiaryComposer(
                  userId: userId,
                  initialFeeling: 'Happy',
                  closeOnSave: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, bool isDark) {
    final user = FirebaseAuth.instance.currentUser;
    final accountName = user?.displayName?.trim();
    return Drawer(
      backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(
                accountName == null || accountName.isEmpty
                    ? 'User'
                    : accountName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              accountEmail: Text(
                user?.email ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(
                  Icons.person,
                  color: AppColors.primary,
                  size: 32,
                ),
              ),
              decoration: const BoxDecoration(color: AppColors.primary),
            ),
            ListTile(
              leading: const Icon(Icons.home),
              title: Text(AppLocalizations.translate('diary')),
              onTap: () => Navigator.of(context).pop(),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month),
              title: Text(AppLocalizations.translate('calendar')),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BlocProvider<CalendarCubit>.value(
                      value: context.read<CalendarCubit>(),
                      child: CalendarPage(
                        onToggleTheme: onToggleTheme,
                        onLanguageChange: onLanguageChange,
                      ),
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(AppLocalizations.translate('trash')),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MultiBlocProvider(
                      providers: [
                        BlocProvider<DiaryCubit>(
                          create: (_) => getIt<DiaryCubit>(),
                        ),
                        BlocProvider<CalendarCubit>.value(
                          value: context.read<CalendarCubit>(),
                        ),
                      ],
                      child: TrashPage(
                        onToggleTheme: onToggleTheme,
                        onLanguageChange: onLanguageChange,
                      ),
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: Text(AppLocalizations.translate('profile')),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfilePage(
                      onToggleTheme: onToggleTheme,
                      onLanguageChange: onLanguageChange,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: Text(AppLocalizations.translate('settings')),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SettingsPage(
                      onToggleTheme: onToggleTheme,
                      onLanguageChange: onLanguageChange,
                    ),
                  ),
                );
              },
            ),
            SwitchListTile(
              secondary: Icon(
                isDark ? Icons.dark_mode : Icons.light_mode,
              ),
              title: Text(AppLocalizations.translate('dark_mode')),
              value: isDark,
              onChanged: (_) => onToggleTheme(),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(
                AppLocalizations.translate('logout'),
                style: const TextStyle(color: Colors.red),
              ),
              onTap: () => logoutAndNavigateToLogin(
                context,
                onToggleTheme: onToggleTheme,
                onLanguageChange: onLanguageChange,
                beforeLogout: () =>
                    context.read<DiaryCubit>().stopWatchingEntries(),
              ),
            ),
          ],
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

    final moods = counts.entries.toList(growable: false);
    final total = entries.length;
    final colors = moods.map((entry) => _moodChartColor(entry.key)).toList();
    var touchedIndex = -1;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final sections = List.generate(moods.length, (index) {
            final mood = moods[index];
            final percentage = mood.value / total * 100;
            final isTouched = index == touchedIndex;
            return PieChartSectionData(
              value: mood.value.toDouble(),
              color: colors[index],
              radius: isTouched ? 108 : 96,
              title: '${percentage.toStringAsFixed(0)}%',
              titleStyle: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
              badgeWidget: isTouched
                  ? Text(_emojiFor(mood.key),
                      style: const TextStyle(fontSize: 24))
                  : null,
              badgePositionPercentageOffset: 1.12,
            );
          });

          return AlertDialog(
            title: Text(AppLocalizations.translate('mood_stats')),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 250,
                    child: PieChart(
                      PieChartData(
                        sections: sections,
                        centerSpaceRadius: 28,
                        sectionsSpace: 3,
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            setDialogState(() {
                              touchedIndex = response
                                      ?.touchedSection?.touchedSectionIndex ??
                                  -1;
                            });
                          },
                        ),
                      ),
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...List.generate(moods.length, (index) {
                    final mood = moods[index];
                    final percentage = mood.value / total * 100;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: colors[index],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${_emojiFor(mood.key)} ${mood.key}'),
                          const Spacer(),
                          Text(
                            '${mood.value} (${percentage.toStringAsFixed(1)}%)',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(AppLocalizations.translate('ok')),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEntryDetails(BuildContext context, DiaryEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _buildEntryDetailPage(entry),
      ),
    );
  }

  Widget _buildEntryDetailPage(DiaryEntry diary) {
    final textColor = getMoodTextColor(diary.feeling);
    return Scaffold(
      appBar: AppBar(title: Text(diary.feeling)),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(gradient: getMoodGradient(diary.feeling)),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Hero(
                    tag: _diaryHeroTag(diary),
                    child: Material(
                      color: Colors.transparent,
                      child: Text(
                        _emojiFor(diary.feeling),
                        style: const TextStyle(fontSize: 88),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                if (diary.photoData != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _DiaryPhoto(
                      photoData: diary.photoData!,
                      height: 280,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                Text(
                  diary.description,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 20,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                if (diary.createdAt != null)
                  _DetailMetadata(
                    icon: Icons.schedule,
                    text: DateFormat.yMMMd().add_jm().format(diary.createdAt!),
                    color: textColor,
                  ),
                if (diary.location.isNotEmpty)
                  _DetailMetadata(
                    icon: Icons.location_on_outlined,
                    text: diary.location,
                    color: textColor,
                  ),
                if (diary.weather.isNotEmpty)
                  _DetailMetadata(
                    icon: Icons.wb_cloudy_outlined,
                    text: diary.weather,
                    color: textColor,
                  ),
              ],
            ),
          ),
        ),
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

class _DiaryConfettiOverlay extends StatefulWidget {
  const _DiaryConfettiOverlay();

  @override
  State<_DiaryConfettiOverlay> createState() => _DiaryConfettiOverlayState();
}

class _DiaryConfettiOverlayState extends State<_DiaryConfettiOverlay> {
  late final ConfettiController _controller = ConfettiController(
    duration: const Duration(seconds: 2),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: BlocListener<DiaryCubit, DiaryState>(
        listenWhen: (_, state) =>
            state is DiaryLoaded && state.message == 'Diary entry saved.',
        listener: (_, __) => _controller.play(),
        child: IgnorePointer(
          child: ConfettiWidget(
            confettiController: _controller,
            blastDirectionality: BlastDirectionality.directional,
            blastDirection: math.pi / 2,
            emissionFrequency: 0.06,
            numberOfParticles: 24,
            maxBlastForce: 18,
            minBlastForce: 6,
            gravity: 0.12,
            colors: const [
              AppColors.accent,
              Color(0xFFFFC107),
              Color(0xFF7E57C2),
              Color(0xFF42A5F5),
              Color(0xFFEF5350),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiarySkeletonList extends StatelessWidget {
  const _DiarySkeletonList();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade300,
      highlightColor: Colors.grey.shade100,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 5,
        itemBuilder: (context, index) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const CircleAvatar(radius: 23, backgroundColor: Colors.white),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 120,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: 170,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailMetadata extends StatelessWidget {
  const _DetailMetadata({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: color))),
        ],
      ),
    );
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
    final textColor = getMoodTextColor(entry.feeling);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        gradient: getMoodGradient(entry.feeling),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          onTap: onView,
          isThreeLine: entry.photoData != null,
          leading: Hero(
            tag: _diaryHeroTag(entry),
            child: Material(
              color: Colors.transparent,
              child: Text(
                _emojiFor(entry.feeling),
                style: const TextStyle(fontSize: 30),
              ),
            ),
          ),
          title: Text(
            entry.feeling,
            style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: textColor),
              ),
              if (entry.photoData != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _DiaryPhoto(
                    photoData: entry.photoData!,
                    height: 120,
                  ),
                ),
              ],
              if (date.isNotEmpty)
                Text(date,
                    style: TextStyle(color: textColor.withValues(alpha: 0.8))),
            ],
          ),
          trailing: PopupMenuButton<String>(
            iconColor: textColor,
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
      ),
    );
  }
}

class _DiaryComposer extends StatefulWidget {
  const _DiaryComposer({
    required this.userId,
    required this.initialFeeling,
    this.closeOnSave = false,
  });

  final String userId;
  final String initialFeeling;
  final bool closeOnSave;

  @override
  State<_DiaryComposer> createState() => _DiaryComposerState();
}

class _DiaryComposerState extends State<_DiaryComposer> {
  static const _feelings = ['Happy', 'Sad', 'Angry', 'Excited', 'Amazed'];
  final _descriptionController = TextEditingController();
  final _imagePicker = ImagePicker();
  late final ValueNotifier<String> _selectedFeeling;
  final _isListening = ValueNotifier<bool>(false);
  final _speech = stt.SpeechToText();
  Uint8List? _selectedPhotoBytes;
  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _selectedFeeling = ValueNotifier<String>(widget.initialFeeling);
  }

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

  Future<void> _pickPhoto() async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (photo == null) return;

      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedPhotoBytes = bytes;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.translate('photo_pick_failed')}: $error',
          ),
        ),
      );
    }
  }

  Future<void> _submitDiaryEntry({
    required String location,
    required String weather,
  }) async {
    if (_isSaving) return;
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

    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    try {
      final cubit = context.read<DiaryCubit>();
      final saved = await cubit.addDiary(
        DiaryEntry(
          userId: widget.userId,
          feeling: _selectedFeeling.value,
          description: description,
          createdAt: DateTime.now(),
          location: location,
          weather: weather,
        ),
        imageBytes: _selectedPhotoBytes,
      );
      if (!mounted) return;
      final state = cubit.state;
      if (saved) {
        _descriptionController.clear();
        setState(() {
          _selectedPhotoBytes = null;
        });
        if (widget.closeOnSave) Navigator.of(context).pop();
      } else if (state is DiaryError) {
        setState(() => _saveError = state.message);
      } else {
        setState(() => _saveError = 'The diary could not be saved.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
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
              builder: (context, feeling, _) => Column(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                    child: Text(
                      _emojiFor(feeling),
                      key: ValueKey(feeling),
                      style: const TextStyle(fontSize: 48),
                    ),
                  ),
                  DropdownButtonFormField<String>(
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
                ],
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
                      color: listening ? Colors.red : AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _isSaving ? null : _pickPhoto,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(
                  AppLocalizations.translate(
                    _selectedPhotoBytes == null ? 'add_photo' : 'change_photo',
                  ),
                ),
              ),
            ),
            if (_selectedPhotoBytes != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  _selectedPhotoBytes!,
                  width: double.infinity,
                  height: 160,
                  fit: BoxFit.cover,
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _isSaving
                      ? null
                      : () => setState(() {
                            _selectedPhotoBytes = null;
                          }),
                  icon: const Icon(Icons.close),
                  label: Text(AppLocalizations.translate('remove_photo')),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (_saveError != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Unable to save diary: $_saveError',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isSaving
                    ? null
                    : () => _submitDiaryEntry(
                          location: location,
                          weather: weather,
                        ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                ),
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  _isSaving
                      ? 'Saving...'
                      : AppLocalizations.translate('create_diary'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiaryPhoto extends StatelessWidget {
  const _DiaryPhoto({
    required this.photoData,
    required this.height,
    this.fit = BoxFit.cover,
  });

  final String photoData;
  final double height;
  final BoxFit fit;

  Widget _errorWidget(BuildContext context, Object error) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: Text(
        '${AppLocalizations.translate('photo_load_failed')}: $error',
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    late final Uint8List bytes;
    try {
      bytes = base64Decode(photoData);
    } on FormatException catch (error) {
      return _errorWidget(context, error);
    }

    return SizedBox(
      width: double.infinity,
      height: height,
      child: Image.memory(
        bytes,
        width: double.infinity,
        height: height,
        fit: fit,
        errorBuilder: (context, error, _) => _errorWidget(context, error),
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
            color: AppColors.primary.withValues(alpha: 0.1),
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

Color _moodChartColor(String feeling) {
  switch (feeling) {
    case 'Happy':
      return Colors.orange;
    case 'Sad':
      return Colors.blue;
    case 'Angry':
      return Colors.red;
    case 'Excited':
      return Colors.deepPurple;
    case 'Amazed':
      return AppColors.primary;
    default:
      return Colors.blueGrey;
  }
}

LinearGradient getMoodGradient(String feeling) {
  switch (feeling) {
    case 'Happy':
      return LinearGradient(
        colors: [Colors.yellow.shade300, Colors.orange.shade300],
      );
    case 'Sad':
      return LinearGradient(
        colors: [Colors.lightBlue.shade200, Colors.blue.shade400],
      );
    case 'Angry':
      return LinearGradient(
        colors: [Colors.red.shade700, Colors.deepOrange.shade900],
      );
    case 'Excited':
      return LinearGradient(
        colors: [Colors.deepPurple.shade500, Colors.purple.shade800],
      );
    case 'Amazed':
      return LinearGradient(
        colors: [AppColors.primaryLight, AppColors.primary],
      );
    default:
      return LinearGradient(
        colors: [Colors.grey.shade200, Colors.blueGrey.shade300],
      );
  }
}

Color getMoodTextColor(String feeling) {
  switch (feeling) {
    case 'Angry':
    case 'Excited':
      return Colors.white;
    default:
      return Colors.black87;
  }
}

Object _diaryHeroTag(DiaryEntry entry) => entry.id ?? entry;

String _weatherIcon(int code) {
  if (code == 0) return '☀️';
  if (code <= 3) return '⛅';
  if (code <= 49) return '🌫️';
  if (code <= 69) return '🌧️';
  if (code <= 79) return '❄️';
  if (code <= 99) return '⛈️';
  return '🌤️';
}
