import 'package:diary_app/data/repositories/auth_repository.dart';
import 'package:diary_app/features/auth/auth_cubit.dart';
import 'package:diary_app/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  testWidgets('login page renders with an AuthCubit', (tester) async {
    final authRepository = MockAuthRepository();
    when(() => authRepository.isBiometricUnlockEnabled())
        .thenAnswer((_) async => false);

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<AuthCubit>(
          create: (_) => AuthCubit(authRepository: authRepository),
          child: LoginPage(
            onToggleTheme: () {},
            onLanguageChange: () {},
          ),
        ),
      ),
    );

    expect(find.text('Unlock with biometrics'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
