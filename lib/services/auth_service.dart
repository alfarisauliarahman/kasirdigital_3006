import 'package:firebase_auth/firebase_auth.dart';

import '../config/app_config.dart';
import '../models/user_session.dart';

/// User-facing authentication error.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Authentication contract supporting both Firebase Auth and test fakes.
abstract class AuthService {
  bool get isFirebaseConfigured;
  Stream<UserSession?> authStateChanges();
  Future<UserSession> signIn(String email, String password);
  Future<UserSession> register(String email, String password);
  Future<void> signOut();
}

/// Firebase Authentication implementation of [AuthService].
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, this._isConfiguredOverride})
    : _authOverride = auth;

  final FirebaseAuth? _authOverride;
  final bool? _isConfiguredOverride;

  @override
  bool get isFirebaseConfigured =>
      _isConfiguredOverride ?? AppConfig.firebase.isConfigured;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  UserSession _mapUser(User user) {
    return UserSession(uid: user.uid, email: user.email);
  }

  AuthFailure _mapFirebaseException(FirebaseAuthException e) {
    final message = switch (e.code) {
      'invalid-email' => 'Masukkan alamat email yang valid.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Email atau kata sandi tidak cocok.',
      'email-already-in-use' =>
        'Email ini sudah terdaftar. Gunakan halaman masuk.',
      'weak-password' =>
        'Kata sandi belum memenuhi ketentuan keamanan akun.',
      'user-disabled' => 'Akun ini tidak dapat digunakan.',
      'too-many-requests' =>
        'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi.',
      'network-request-failed' =>
        'Tidak dapat terhubung. Periksa koneksi internet dan coba lagi.',
      'operation-not-allowed' =>
        'Metode masuk email/kata sandi belum diaktifkan di proyek Firebase.',
      _ => 'Proses autentikasi belum berhasil. Coba lagi.',
    };
    return AuthFailure(message);
  }

  @override
  Stream<UserSession?> authStateChanges() {
    if (!isFirebaseConfigured && _authOverride == null) {
      return Stream<UserSession?>.value(null);
    }
    return _auth.authStateChanges().map(
      (user) => user == null ? null : _mapUser(user),
    );
  }

  @override
  Future<UserSession> signIn(String email, String password) async {
    if (!isFirebaseConfigured && _authOverride == null) {
      throw const AuthFailure('Konfigurasi Firebase belum tersedia.');
    }
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Proses masuk belum berhasil. Coba lagi.');
      }
      return _mapUser(user);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    }
  }

  @override
  Future<UserSession> register(String email, String password) async {
    if (!isFirebaseConfigured && _authOverride == null) {
      throw const AuthFailure('Konfigurasi Firebase belum tersedia.');
    }
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthFailure('Pendaftaran akun belum berhasil. Coba lagi.');
      }
      return _mapUser(user);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    }
  }

  @override
  Future<void> signOut() async {
    if (!isFirebaseConfigured && _authOverride == null) {
      return;
    }
    await _auth.signOut();
  }
}
