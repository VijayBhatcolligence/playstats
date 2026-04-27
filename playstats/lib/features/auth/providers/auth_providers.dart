import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firebase Phone Auth state
enum PhoneAuthStatus {
  initial,
  codeSent,
  verifying,
  verified,
  error,
}

class PhoneAuthState {
  final PhoneAuthStatus status;
  final String? verificationId;
  final int? resendToken;
  final String? errorMessage;
  final String? phoneNumber;

  const PhoneAuthState({
    this.status = PhoneAuthStatus.initial,
    this.verificationId,
    this.resendToken,
    this.errorMessage,
    this.phoneNumber,
  });

  PhoneAuthState copyWith({
    PhoneAuthStatus? status,
    String? verificationId,
    int? resendToken,
    String? errorMessage,
    String? phoneNumber,
  }) {
    return PhoneAuthState(
      status: status ?? this.status,
      verificationId: verificationId ?? this.verificationId,
      resendToken: resendToken ?? this.resendToken,
      errorMessage: errorMessage ?? this.errorMessage,
      phoneNumber: phoneNumber ?? this.phoneNumber,
    );
  }
}

class PhoneAuthNotifier extends StateNotifier<PhoneAuthState> {
  final FirebaseAuth _auth;

  PhoneAuthNotifier({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance,
        super(const PhoneAuthState());

  Future<void> sendOtp(String phoneNumber) async {
    state = PhoneAuthState(
      status: PhoneAuthStatus.initial,
      phoneNumber: phoneNumber,
    );

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Auto-verification on Android
        await _auth.signInWithCredential(credential);
        state = state.copyWith(status: PhoneAuthStatus.verified);
      },
      verificationFailed: (FirebaseAuthException e) {
        state = state.copyWith(
          status: PhoneAuthStatus.error,
          errorMessage: e.message ?? 'Verification failed',
        );
      },
      codeSent: (String verificationId, int? resendToken) {
        state = state.copyWith(
          status: PhoneAuthStatus.codeSent,
          verificationId: verificationId,
          resendToken: resendToken,
        );
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        state = state.copyWith(verificationId: verificationId);
      },
      forceResendingToken: state.resendToken,
    );
  }

  Future<String?> verifyOtp(String smsCode) async {
    final verificationId = state.verificationId;
    if (verificationId == null) {
      state = state.copyWith(
        status: PhoneAuthStatus.error,
        errorMessage: 'No verification ID found',
      );
      return null;
    }

    state = state.copyWith(status: PhoneAuthStatus.verifying);

    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      state = state.copyWith(status: PhoneAuthStatus.verified);

      // Return the Firebase ID token for exchange
      final idToken = await userCredential.user?.getIdToken();
      return idToken;
    } on FirebaseAuthException catch (e) {
      state = state.copyWith(
        status: PhoneAuthStatus.error,
        errorMessage: e.message ?? 'Invalid OTP',
      );
      return null;
    }
  }

  void reset() {
    state = const PhoneAuthState();
  }
}

final phoneAuthProvider =
    StateNotifierProvider<PhoneAuthNotifier, PhoneAuthState>(
  (ref) => PhoneAuthNotifier(),
);
