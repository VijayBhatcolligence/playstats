import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:playstats/core/auth/auth_service.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthState {
  final AuthStatus status;
  final String? userId;
  final String? errorMessage;

  const AuthState({
    this.status = AuthStatus.initial,
    this.userId,
    this.errorMessage,
  });

  AuthState copyWith({
    AuthStatus? status,
    String? userId,
    String? errorMessage,
  }) {
    return AuthState(
      status: status ?? this.status,
      userId: userId ?? this.userId,
      errorMessage: errorMessage,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthService _authService;
  final FirebaseAuth _firebaseAuth;

  AuthNotifier(this._authService, {FirebaseAuth? firebaseAuth})
      : _firebaseAuth = firebaseAuth ?? FirebaseAuth.instance,
        super(const AuthState());

  Future<void> checkAuthStatus() async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      // 1. Check if we have a stored JWT (proves user signed in through our app)
      final hasStoredToken = await _authService.isLoggedIn();
      final wasLoggedOut = await _authService.wasLoggedOut();

      if (wasLoggedOut) {
        // User explicitly logged out — don't auto-login
        debugPrint('[AUTH] User explicitly logged out, showing login');
        await _firebaseAuth.signOut(); // also kill Firebase session
        state = state.copyWith(status: AuthStatus.unauthenticated);
        return;
      }

      if (hasStoredToken) {
        // We have a valid stored JWT — try to refresh via Firebase for freshness
        final firebaseUser = _firebaseAuth.currentUser;
        if (firebaseUser != null) {
          debugPrint('[AUTH] Stored JWT + Firebase session, refreshing...');
          final idToken = await firebaseUser.getIdToken(true);
          if (idToken != null) {
            final result = await _authService.exchangeToken(idToken);
            debugPrint('[AUTH] Fresh JWT OK, userId=${result.userId}');
            state = state.copyWith(
              status: AuthStatus.authenticated,
              userId: result.userId,
            );
            return;
          }
        }
        // Firebase gone but stored JWT still valid — use it
        final userId = await _authService.getUserId();
        debugPrint('[AUTH] Using stored JWT, userId=$userId');
        state = state.copyWith(
          status: AuthStatus.authenticated,
          userId: userId,
        );
        return;
      }

      // No stored token = user never signed in through our app (or cleared data)
      // Even if Firebase has a stale session, don't auto-login
      debugPrint('[AUTH] No stored token, showing login');
      await _firebaseAuth.signOut(); // clean up stale Firebase session
      state = state.copyWith(status: AuthStatus.unauthenticated);
    } catch (e) {
      debugPrint('[AUTH] checkAuthStatus error: $e');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
      );
    }
  }

  /// Sign up with email/password, then exchange for Nhost JWT
  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String mobileNumber,
  }) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      // 1. Create user in Firebase
      final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // 2. Get Firebase ID token
      final idToken = await userCredential.user?.getIdToken();
      if (idToken == null) throw AuthException('Failed to get Firebase token');

      // 3. Exchange for Nhost JWT (with name + mobile)
      final result = await _authService.exchangeToken(
        idToken,
        name: name,
        mobileNumber: mobileNumber,
      );

      await _authService.clearLoggedOutFlag();
      state = state.copyWith(
        status: AuthStatus.authenticated,
        userId: result.userId,
      );
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _firebaseErrorMessage(e.code),
      );
    } on AuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  /// Sign in with email/password, then exchange for Nhost JWT
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      // 1. Sign in with Firebase
      debugPrint('[AUTH] Signing in with Firebase...');
      final userCredential = await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      debugPrint('[AUTH] Firebase sign-in OK, uid=${userCredential.user?.uid}');

      // 2. Get Firebase ID token
      final idToken = await userCredential.user?.getIdToken(true);
      if (idToken == null) throw AuthException('Failed to get Firebase token');
      debugPrint('[AUTH] Got Firebase ID token (${idToken.length} chars)');

      // 3. Exchange for Nhost JWT
      debugPrint('[AUTH] Exchanging token with Vercel...');
      final result = await _authService.exchangeToken(idToken);
      await _authService.clearLoggedOutFlag();
      debugPrint('[AUTH] Exchange OK, userId=${result.userId}');

      debugPrint('[AUTH] Setting state to AUTHENTICATED...');
      state = state.copyWith(
        status: AuthStatus.authenticated,
        userId: result.userId,
      );
      debugPrint('[AUTH] State is now: ${state.status}');
    } on FirebaseAuthException catch (e) {
      debugPrint('[AUTH] Firebase error: ${e.code} - ${e.message}');
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _firebaseErrorMessage(e.code),
      );
    } on AuthException catch (e) {
      debugPrint('[AUTH] AuthException: ${e.message}');
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: e.message,
      );
    } catch (e) {
      debugPrint('[AUTH] Unknown error: $e');
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> forgotPassword(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  Future<void> logout() async {
    await _firebaseAuth.signOut();
    await _authService.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  String _firebaseErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'An account with this email already exists';
      case 'invalid-email':
        return 'Invalid email address';
      case 'weak-password':
        return 'Password must be at least 6 characters';
      case 'user-not-found':
        return 'No account found with this email';
      case 'wrong-password':
        return 'Incorrect password';
      case 'invalid-credential':
        return 'Invalid email or password';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later';
      default:
        return 'Authentication failed. Please try again';
    }
  }
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authStateProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final authService = ref.watch(authServiceProvider);
  return AuthNotifier(authService);
});
