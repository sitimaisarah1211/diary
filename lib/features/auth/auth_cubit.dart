import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({required AuthRepository authRepository})
      : _authRepository = authRepository,
        super(const AuthInitial());

  final AuthRepository _authRepository;

  User? get currentUser => _authRepository.currentUser;

  Future<bool> isBiometricUnlockEnabled() =>
      _authRepository.isBiometricUnlockEnabled();

  Future<void> loginWithEmail({
    required String email,
    required String password,
    bool enableBiometricUnlock = false,
  }) async {
    emit(const AuthLoading());

    late final UserCredential credential;
    try {
      credential = await _authRepository.signInWithEmail(
        email: email,
        password: password,
      );
    } catch (error) {
      emit(AuthError(error.toString()));
      return;
    }

    String? message;
    try {
      if (enableBiometricUnlock) {
        final enabled = await _authRepository.enableBiometricUnlock();
        if (!enabled) message = 'Biometric unlock was not enabled.';
      } else {
        await _authRepository.disableBiometricUnlock();
      }
    } catch (error) {
      message = 'Biometric setup failed: $error';
    }

    emit(AuthSuccess(user: credential.user, message: message));
  }

  Future<void> loginWithBiometric() async {
    emit(const AuthLoading());
    try {
      if (!await _authRepository.isBiometricUnlockEnabled()) {
        emit(const AuthError(
          'Please sign in with your password first to set up biometrics.',
        ));
        return;
      }

      final credential = await _authRepository.signInWithBiometric();
      final user = credential.user;
      if (user == null) {
        emit(const AuthError(
          'Biometric sign-in did not return a user. Please sign in manually.',
        ));
        return;
      }

      emit(AuthSuccess(user: user));
    } catch (error) {
      emit(AuthError(error.toString()));
    }
  }

  Future<void> logout() async {
    emit(const AuthLoading());
    try {
      await _authRepository.signOut();
      emit(const AuthSuccess(user: null));
    } catch (error) {
      emit(AuthError(error.toString()));
    }
  }
}
