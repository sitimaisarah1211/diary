import 'package:bloc_test/bloc_test.dart';
import 'package:diary_app/data/repositories/auth_repository.dart';
import 'package:diary_app/features/auth/auth_cubit.dart';
import 'package:diary_app/features/auth/auth_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockUser extends Mock implements User {}

void main() {
  late MockAuthRepository repository;
  late MockUser user;

  setUp(() {
    repository = MockAuthRepository();
    user = MockUser();
  });

  blocTest<AuthCubit, AuthState>(
    'restores Firebase session before biometric unlock',
    build: () {
      when(() => repository.restoreSession()).thenAnswer((_) async => user);
      when(() => repository.authenticateBiometricUnlock())
          .thenAnswer((_) async => true);
      return AuthCubit(authRepository: repository);
    },
    act: (cubit) => cubit.loginWithBiometric(),
    expect: () => [const AuthLoading(), AuthSuccess(user: user)],
    verify: (_) {
      verify(() => repository.restoreSession()).called(1);
      verify(() => repository.authenticateBiometricUnlock()).called(1);
    },
  );

  blocTest<AuthCubit, AuthState>(
    'asks for password when no Firebase session exists',
    build: () {
      when(() => repository.restoreSession()).thenAnswer((_) async => null);
      return AuthCubit(authRepository: repository);
    },
    act: (cubit) => cubit.loginWithBiometric(),
    expect: () => const [
      AuthLoading(),
      AuthError(
        'No active Firebase session was found. Sign in with email and '
        'password to restore access.',
      ),
    ],
    verify: (_) {
      verify(() => repository.restoreSession()).called(1);
      verifyNever(() => repository.authenticateBiometricUnlock());
    },
  );
}
