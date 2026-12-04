import 'package:bloc_test/bloc_test.dart';
import 'package:diary_app/data/repositories/auth_repository.dart';
import 'package:diary_app/features/auth/auth_cubit.dart';
import 'package:diary_app/features/auth/auth_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

class MockUser extends Mock implements User {}

class MockUserCredential extends Mock implements UserCredential {}

void main() {
  late MockAuthRepository repository;
  late MockUser user;
  late MockUserCredential credential;

  setUp(() {
    repository = MockAuthRepository();
    user = MockUser();
    credential = MockUserCredential();
    when(() => credential.user).thenReturn(user);
  });

  blocTest<AuthCubit, AuthState>(
    'signs in with saved credentials after biometric authentication',
    build: () {
      when(() => repository.isBiometricUnlockEnabled())
          .thenAnswer((_) async => true);
      when(() => repository.signInWithBiometric())
          .thenAnswer((_) async => credential);
      return AuthCubit(authRepository: repository);
    },
    act: (cubit) => cubit.loginWithBiometric(),
    expect: () => [const AuthLoading(), AuthSuccess(user: user)],
    verify: (_) {
      verify(() => repository.isBiometricUnlockEnabled()).called(1);
      verify(() => repository.signInWithBiometric()).called(1);
    },
  );

  blocTest<AuthCubit, AuthState>(
    'asks the user to enable biometrics when they are not set up',
    build: () {
      when(() => repository.isBiometricUnlockEnabled())
          .thenAnswer((_) async => false);
      return AuthCubit(authRepository: repository);
    },
    act: (cubit) => cubit.loginWithBiometric(),
    expect: () => const [
      AuthLoading(),
      AuthError(
        'Please sign in with your password first to set up biometrics.',
      ),
    ],
    verify: (_) {
      verify(() => repository.isBiometricUnlockEnabled()).called(1);
      verifyNever(() => repository.signInWithBiometric());
    },
  );

  blocTest<AuthCubit, AuthState>(
    'shows the missing saved credentials message',
    build: () {
      when(() => repository.isBiometricUnlockEnabled())
          .thenAnswer((_) async => true);
      when(() => repository.signInWithBiometric())
          .thenThrow(const BiometricCredentialsMissingException());
      return AuthCubit(authRepository: repository);
    },
    act: (cubit) => cubit.loginWithBiometric(),
    expect: () => const [
      AuthLoading(),
      AuthError('Please sign in with your email and password first to enable '
          'fingerprint login.'),
    ],
    verify: (_) {
      verify(() => repository.isBiometricUnlockEnabled()).called(1);
      verify(() => repository.signInWithBiometric()).called(1);
    },
  );
}
