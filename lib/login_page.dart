import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'homepage.dart';
import 'register_page.dart';
import 'settings_page.dart';
import 'localization.dart';
import 'theme_notifier.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  const LoginPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final LocalAuthentication _localAuth = LocalAuthentication();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  String _errorMessage = "";
  bool _obscurePassword = true;

  static const String biometricEmail = "sitimaisarahyushainey@gmail.com";
  static const String passwordStorageKey = "biometric_password";

  @override
  void initState() {
    super.initState();
    _emailCtrl.text = biometricEmail;
    _loadSavedPassword();
  }

  Future<void> _loadSavedPassword() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPass = prefs.getString(passwordStorageKey);
    if (savedPass != null) {
      _passCtrl.text = savedPass;
    }
  }

  Future<void> _savePassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(passwordStorageKey, password);
  }

  Future<void> _loginWithEmail() async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: _emailCtrl.text.trim(),
        password: _passCtrl.text.trim(),
      );
      await _savePassword(_passCtrl.text.trim());
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => HomePage(
            onToggleTheme: widget.onToggleTheme,
            onLanguageChange: widget.onLanguageChange,
            customTitle: "${_emailCtrl.text.split('@')[0]} Diary",
          ),
        ),
      );
    } catch (e) {
      setState(() => _errorMessage = "Login failed: $e");
    }
  }

  Future<void> _loginWithFingerprint() async {
    try {
      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason:
            'Authenticate with fingerprint to login as $biometricEmail',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      if (!mounted) return;
      if (didAuthenticate) {
        final prefs = await SharedPreferences.getInstance();
        String? savedPass = prefs.getString(passwordStorageKey);
        if (savedPass == null || savedPass.isEmpty) {
          if (!context.mounted) return;
          String? enteredPass = await _promptForPassword();
          if (!context.mounted) return;
          if (enteredPass != null && enteredPass.isNotEmpty) {
            savedPass = enteredPass;
            await _savePassword(savedPass);
          } else {
            if (!mounted) return;
            setState(
                () => _errorMessage = "Password required for biometric login.");
            return;
          }
        }
        try {
          await _auth.signInWithEmailAndPassword(
            email: biometricEmail,
            password: savedPass,
          );
          if (!mounted) return;
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => HomePage(
                onToggleTheme: widget.onToggleTheme,
                onLanguageChange: widget.onLanguageChange,
                customTitle:
                    "${biometricEmail.split('@')[0]} ${AppLocalizations.translate('diary')}",
              ),
            ),
          );
        } catch (e) {
          await _savePassword('');
          setState(() => _errorMessage =
              AppLocalizations.translate('saved_password_incorrect'));
        }
      }
    } catch (e) {
      setState(() => _errorMessage =
          "${AppLocalizations.translate('fingerprint_login_failed')}: $e");
    }
  }

  Future<String?> _promptForPassword() {
    final TextEditingController passCtrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => ValueListenableBuilder<bool>(
        valueListenable: darkModeNotifier,
        builder: (ctx, isDark, _) {
          return AlertDialog(
            backgroundColor: isDark ? Colors.grey[850] : Colors.white,
            title: Text(
              AppLocalizations.translate('enter_password'),
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
            content: TextField(
              controller: passCtrl,
              obscureText: true,
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
              decoration: InputDecoration(
                labelText:
                    AppLocalizations.translate('password_biometric_login'),
                labelStyle:
                    TextStyle(color: isDark ? Colors.white70 : Colors.black54),
                border: const OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: Text(
                  AppLocalizations.translate('cancel'),
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, passCtrl.text.trim()),
                child: Text(AppLocalizations.translate('save')),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: darkModeNotifier,
      builder: (context, isDark, _) {
        return Scaffold(
          backgroundColor: isDark ? Colors.black : Colors.white,
          appBar: AppBar(
            title: Text(AppLocalizations.translate('login')),
            backgroundColor: const Color(0xFF009688),
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
                onPressed: () {
                  widget.onToggleTheme();
                },
                color: Colors.white,
                tooltip: isDark
                    ? AppLocalizations.translate('light_mode')
                    : AppLocalizations.translate('dark_mode'),
              ),
              IconButton(
                icon: const Icon(Icons.translate),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SettingsPage(
                        onToggleTheme: widget.onToggleTheme,
                        onLanguageChange: widget.onLanguageChange,
                      ),
                    ),
                  );
                },
                color: Colors.white,
                tooltip: AppLocalizations.translate('language'),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color.fromRGBO(0, 150, 136, 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.book,
                      size: 60, color: Color(0xFF009688)),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.translate('welcome_back'),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.translate('sign_in'),
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 30),
                TextField(
                  controller: _emailCtrl,
                  style: TextStyle(color: isDark ? Colors.white : Colors.black),
                  decoration: InputDecoration(
                    labelText: AppLocalizations.translate('email'),
                    labelStyle: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54),
                    prefixIcon: Icon(Icons.email,
                        color: isDark ? Colors.white70 : Colors.black54),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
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
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(10)),
                    ),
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
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _loginWithEmail,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009688),
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    AppLocalizations.translate('login'),
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: Icon(Icons.fingerprint,
                      color: isDark ? Colors.white : Colors.black),
                  label: Text(
                    'Login as $biometricEmail',
                    style:
                        TextStyle(color: isDark ? Colors.white : Colors.black),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    side: BorderSide(
                        color: isDark ? Colors.white70 : Colors.grey.shade600),
                  ),
                  onPressed: _loginWithFingerprint,
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => RegisterPage(
                          onToggleTheme: widget.onToggleTheme,
                          onLanguageChange: widget.onLanguageChange,
                        ),
                      ),
                    );
                  },
                  child: Text(
                    AppLocalizations.translate('no_account'),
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
