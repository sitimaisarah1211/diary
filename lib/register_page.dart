import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'app_colors.dart';
import 'data/repositories/auth_repository.dart';
import 'di/service_locator.dart';
import 'features/calendar/calendar_cubit.dart';
import 'features/diary/diary_cubit.dart';
import 'homepage.dart';
import 'localization.dart';
import 'theme_notifier.dart';

class RegisterPage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  const RegisterPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final AuthRepository _auth = getIt<AuthRepository>();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  String _errorMessage = "";
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  Future<void> _register() async {
    if (_passCtrl.text.trim() != _confirmCtrl.text.trim()) {
      setState(() =>
          _errorMessage = AppLocalizations.translate('passwords_do_not_match'));
      return;
    }
    if (_passCtrl.text.trim().length < 6) {
      setState(() =>
          _errorMessage = AppLocalizations.translate('password_min_length'));
      return;
    }
    try {
      await _auth.createAccount(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => MultiBlocProvider(
            providers: [
              BlocProvider<DiaryCubit>(
                create: (_) => getIt<DiaryCubit>()..fetchDiaries(),
              ),
              BlocProvider<CalendarCubit>(
                create: (_) => getIt<CalendarCubit>()..fetchUpcomingEvents(),
              ),
            ],
            child: HomePage(
              onToggleTheme: widget.onToggleTheme,
              onLanguageChange: widget.onLanguageChange,
            ),
          ),
        ),
      );
    } catch (e) {
      setState(() => _errorMessage =
          "${AppLocalizations.translate('registration_failed')}: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          appBar: AppBar(
            title: Text(AppLocalizations.translate('register')),
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          body: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextField(
                  controller: _emailCtrl,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.translate('email'),
                    labelStyle: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54),
                    prefixIcon: Icon(Icons.email,
                        color: isDark ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passCtrl,
                  obscureText: _obscurePassword,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.translate('password'),
                    labelStyle: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54),
                    prefixIcon: Icon(Icons.lock,
                        color: isDark ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirmPassword,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.translate('confirm_password'),
                    labelStyle: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54),
                    prefixIcon: Icon(Icons.lock_outline,
                        color: isDark ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirmPassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: isDark ? Colors.white70 : Colors.black54,
                      ),
                      onPressed: () => setState(() =>
                          _obscureConfirmPassword = !_obscureConfirmPassword),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _register,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    AppLocalizations.translate('register'),
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    AppLocalizations.translate('already_account'),
                    style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54),
                  ),
                ),
                if (_errorMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(_errorMessage,
                        style: const TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
