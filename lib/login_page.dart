import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_colors.dart';
import 'di/service_locator.dart';
import 'features/auth/auth_cubit.dart';
import 'features/auth/auth_state.dart';
import 'features/calendar/calendar_cubit.dart';
import 'features/diary/diary_cubit.dart';
import 'homepage.dart';
import 'localization.dart';
import 'register_page.dart';
import 'settings_page.dart';
import 'theme_notifier.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({
    super.key,
    required this.onToggleTheme,
    required this.onLanguageChange,
  });

  final VoidCallback onToggleTheme;
  final VoidCallback onLanguageChange;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        } else if (state is AuthSuccess && state.user != null) {
          final message = state.message;
          if (message != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(message)),
            );
          }
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => MultiBlocProvider(
                providers: [
                  BlocProvider<DiaryCubit>(
                    create: (_) => getIt<DiaryCubit>()..fetchDiaries(),
                  ),
                  BlocProvider<CalendarCubit>(
                    create: (_) =>
                        getIt<CalendarCubit>()..fetchUpcomingEvents(),
                  ),
                ],
                child: HomePage(
                  onToggleTheme: onToggleTheme,
                  onLanguageChange: onLanguageChange,
                ),
              ),
            ),
          );
        }
      },
      child: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          final isLoading = state is AuthLoading;
          return ValueListenableBuilder<bool>(
            valueListenable: darkModeNotifier,
            builder: (context, isDark, _) {
              return Scaffold(
                backgroundColor: isDark ? Colors.black : Colors.white,
                appBar: AppBar(
                  title: Text(AppLocalizations.translate('login')),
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
                    IconButton(
                      icon: const Icon(Icons.translate),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SettingsPage(
                            onToggleTheme: onToggleTheme,
                            onLanguageChange: onLanguageChange,
                          ),
                        ),
                      ),
                      tooltip: AppLocalizations.translate('language'),
                    ),
                  ],
                ),
                body: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.book,
                              size: 72,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: 24),
                            _LoginForm(isLoading: isLoading),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: isLoading
                                  ? null
                                  : context
                                      .read<AuthCubit>()
                                      .loginWithBiometric,
                              icon: const Icon(Icons.fingerprint),
                              label: const Text('Unlock with biometrics'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 48),
                              ),
                            ),
                            TextButton(
                              onPressed: isLoading
                                  ? null
                                  : () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => RegisterPage(
                                            onToggleTheme: onToggleTheme,
                                            onLanguageChange: onLanguageChange,
                                          ),
                                        ),
                                      ),
                              child: Text(
                                AppLocalizations.translate('no_account'),
                              ),
                            ),
                            if (state is AuthError)
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  state.message,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({required this.isLoading});

  final bool isLoading;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _obscurePassword = ValueNotifier<bool>(true);
  final _enableBiometricUnlock = ValueNotifier<bool>(false);
  bool _isLoadingBiometricPreference = true;
  String? _biometricPreferenceError;

  @override
  void initState() {
    super.initState();
    _loadBiometricPreference();
  }

  Future<void> _loadBiometricPreference() async {
    bool? enabled;
    String? error;
    try {
      enabled = await context.read<AuthCubit>().isBiometricUnlockEnabled();
    } catch (caught) {
      error = 'Could not load biometric setting: $caught';
    }
    if (!mounted) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (enabled != null) _enableBiometricUnlock.value = enabled;
      setState(() {
        _biometricPreferenceError = error;
        _isLoadingBiometricPreference = false;
      });
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _obscurePassword.dispose();
    _enableBiometricUnlock.dispose();
    super.dispose();
  }

  void _submit(BuildContext context) {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    context.read<AuthCubit>().loginWithEmail(
          email: _emailController.text,
          password: _passwordController.text,
          enableBiometricUnlock: _enableBiometricUnlock.value,
        );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = widget.isLoading || _isLoadingBiometricPreference;
    return Form(
      key: _formKey,
      child: Column(
        children: [
          TextFormField(
            controller: _emailController,
            enabled: !isLoading,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(
              labelText: AppLocalizations.translate('email'),
              prefixIcon: const Icon(Icons.email_outlined),
              border: const OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your email.'
                : null,
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder<bool>(
            valueListenable: _obscurePassword,
            builder: (context, obscure, _) => TextFormField(
              controller: _passwordController,
              enabled: !isLoading,
              obscureText: obscure,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: AppLocalizations.translate('password'),
                prefixIcon: const Icon(Icons.lock_outline),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () => _obscurePassword.value = !obscure,
                  icon: Icon(
                    obscure ? Icons.visibility : Icons.visibility_off,
                  ),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'Enter your password.'
                  : null,
              onFieldSubmitted: (_) => _submit(context),
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<bool>(
            valueListenable: _enableBiometricUnlock,
            builder: (context, enabled, _) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: enabled,
              activeColor: AppColors.primary,
              title: const Text('Enable biometric unlock on this device'),
              onChanged: isLoading
                  ? null
                  : (value) => _enableBiometricUnlock.value = value ?? false,
            ),
          ),
          if (_biometricPreferenceError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _biometricPreferenceError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: isLoading ? null : () => _submit(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
              ),
              child: isLoading
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(AppLocalizations.translate('login')),
            ),
          ),
        ],
      ),
    );
  }
}
