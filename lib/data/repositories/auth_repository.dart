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
  static const _biometricEmailKey = 'bio_email';
  static const _biometricPasswordKey = 'bio_password';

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

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await _secureStorage.write(key: _biometricEmailKey, value: email.trim());
    await _secureStorage.write(
      key: _biometricPasswordKey,
      value: password,
    );
    return credential;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return signInWithEmail(email: email, password: password);
  }

  Future<UserCredential> signInWithBiometric() async {
    final authenticated = await _localAuthentication.authenticate(
      localizedReason: 'Verify your identity to sign in.',
      options: const AuthenticationOptions(
        biometricOnly: true,
        stickyAuth: true,
      ),
    );
    if (!authenticated) {
      throw StateError('Biometric verification was not completed.');
    }

    final savedEmail = await _secureStorage.read(key: _biometricEmailKey);
    final savedPass = await _secureStorage.read(key: _biometricPasswordKey);
    if (savedEmail == null ||
        savedEmail.isEmpty ||
        savedPass == null ||
        savedPass.isEmpty) {
      throw const BiometricCredentialsMissingException();
    }

    return _firebaseAuth.signInWithEmailAndPassword(
      email: savedEmail,
      password: savedPass,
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

  Future<void> disableBiometricUnlock() async {
    await Future.wait([
      _secureStorage.delete(key: _biometricUnlockKey),
      _secureStorage.delete(key: _biometricEmailKey),
      _secureStorage.delete(key: _biometricPasswordKey),
    ]);
  }
}

class BiometricCredentialsMissingException implements Exception {
  const BiometricCredentialsMissingException();

  @override
  String toString() =>
      'Please sign in with your email and password first to enable '
      'fingerprint login.';
}
