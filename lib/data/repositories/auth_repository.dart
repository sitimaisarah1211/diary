import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class AuthRepository {
  AuthRepository({
    required FirebaseAuth firebaseAuth,
    required FlutterSecureStorage secureStorage,
    required LocalAuthentication localAuthentication,
  })  : _firebaseAuth = firebaseAuth,
        _secureStorage = secureStorage,
        _localAuthentication = localAuthentication;

  static const _biometricUnlockKey = 'biometric_unlock_enabled';

  final FirebaseAuth _firebaseAuth;
  final FlutterSecureStorage _secureStorage;
  final LocalAuthentication _localAuthentication;

  User? get currentUser => _firebaseAuth.currentUser;

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  Future<User?> restoreSession() async {
    final user = currentUser;
    if (user != null) return user;
    return authStateChanges.first;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> createAccount({
    required String email,
    required String password,
  }) {
    return _firebaseAuth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() async {
    await disableBiometricUnlock();
    await _firebaseAuth.signOut();
  }

  Future<bool> isBiometricUnlockEnabled() async {
    return await _secureStorage.read(key: _biometricUnlockKey) == 'true';
  }

  Future<bool> canUseBiometrics() async {
    final supported = await _localAuthentication.isDeviceSupported();
    if (!supported || !await _localAuthentication.canCheckBiometrics) {
      return false;
    }
    return (await _localAuthentication.getAvailableBiometrics()).isNotEmpty;
  }

  Future<bool> enableBiometricUnlock() async {
    if (_firebaseAuth.currentUser == null) {
      throw StateError('Sign in before enabling biometric unlock.');
    }
    if (!await canUseBiometrics()) return false;

    final authenticated = await _localAuthentication.authenticate(
      localizedReason: 'Verify your identity to enable biometric unlock.',
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
    if (!authenticated) return false;

    await _secureStorage.write(key: _biometricUnlockKey, value: 'true');
    return true;
  }

  Future<bool> authenticateBiometricUnlock() async {
    if (await restoreSession() == null ||
        !await isBiometricUnlockEnabled() ||
        !await canUseBiometrics()) {
      return false;
    }

    return _localAuthentication.authenticate(
      localizedReason: 'Verify your identity to unlock your diary.',
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
  }

  Future<void> disableBiometricUnlock() {
    return _secureStorage.delete(key: _biometricUnlockKey);
  }
}
