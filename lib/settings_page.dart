import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'auth_navigation.dart';
import 'localization.dart';
import 'theme_notifier.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  const SettingsPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _selectedLanguage = AppLocalizations.currentLanguage;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          appBar: AppBar(
            title: Text(AppLocalizations.translate('settings')),
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                leading: Icon(Icons.language, color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('language'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                trailing: DropdownButton<String>(
                  value: _selectedLanguage,
                  dropdownColor: isDark ? Colors.grey[900] : Colors.white,
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English 🇬🇧')),
                    DropdownMenuItem(value: 'ms', child: Text('Malay 🇲🇾')),
                  ],
                  onChanged: (value) async {
                    if (value != null) {
                      setState(() => _selectedLanguage = value);
                      await AppLocalizations.setLanguage(value);
                      widget.onLanguageChange();
                    }
                  },
                ),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.info, color: isDark ? Colors.white : Colors.black),
                title: Text(
                  AppLocalizations.translate('about'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      backgroundColor: isDark ? Colors.grey[850] : Colors.white,
                      title: Text(
                        AppLocalizations.translate('about'),
                        style: TextStyle(color: isDark ? Colors.white : Colors.black),
                      ),
                      content: Text(
                        AppLocalizations.translate('version'),
                        style: TextStyle(color: isDark ? Colors.white70 : Colors.black87),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            AppLocalizations.translate('ok'),
                            style: TextStyle(color: isDark ? Colors.white : Colors.black),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: Text(
                  AppLocalizations.translate('logout'),
                  style: const TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () => logoutAndNavigateToLogin(
                  context,
                  onToggleTheme: widget.onToggleTheme,
                  onLanguageChange: widget.onLanguageChange,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
