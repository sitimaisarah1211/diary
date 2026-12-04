import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'features/auth/auth_cubit.dart';
import 'features/auth/auth_state.dart';
import 'login_page.dart';

Future<void> logoutAndNavigateToLogin(
  BuildContext context, {
  required VoidCallback onToggleTheme,
  required VoidCallback onLanguageChange,
  Future<void> Function()? beforeLogout,
}) async {
  await beforeLogout?.call();
  if (!context.mounted) return;
  final authCubit = context.read<AuthCubit>();
  await authCubit.logout();
  if (!context.mounted) return;

  final state = authCubit.state;
  if (state is AuthSuccess && state.user == null) {
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute(
        builder: (_) => LoginPage(
          onToggleTheme: onToggleTheme,
          onLanguageChange: onLanguageChange,
        ),
      ),
      (_) => false,
    );
  } else if (state is AuthError) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(state.message),
        backgroundColor: Colors.red.shade700,
      ),
    );
  }
}
