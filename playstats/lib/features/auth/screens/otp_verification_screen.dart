import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/auth/auth_provider.dart';
import 'package:playstats/features/auth/providers/auth_providers.dart';

class OtpVerificationScreen extends ConsumerStatefulWidget {
  final String phoneNumber;

  const OtpVerificationScreen({super.key, required this.phoneNumber});

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState
    extends ConsumerState<OtpVerificationScreen> {
  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  Timer? _resendTimer;
  int _resendSeconds = 30;
  bool _canResend = false;
  bool _isVerifying = false;

  @override
  void initState() {
    super.initState();
    _startResendTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodes[0].requestFocus();
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startResendTimer() {
    _canResend = false;
    _resendSeconds = 30;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_resendSeconds > 0) {
          _resendSeconds--;
        } else {
          _canResend = true;
          timer.cancel();
        }
      });
    });
  }

  String get _otpCode =>
      _controllers.map((c) => c.text).join();

  Future<void> _verifyOtp() async {
    final otp = _otpCode;
    if (otp.length != 6) return;

    setState(() => _isVerifying = true);

    // Step 1: Verify OTP with Firebase
    final firebaseIdToken =
        await ref.read(phoneAuthProvider.notifier).verifyOtp(otp);

    if (firebaseIdToken != null && mounted) {
      // Step 2: Exchange Firebase token for Nhost JWT (OTP flow — future use)
      // For now, OTP is not the primary auth method
      // await ref.read(authStateProvider.notifier).signIn(email: '', password: '');

      if (!mounted) return;

      final authState = ref.read(authStateProvider);
      if (authState.status == AuthStatus.authenticated) {
        // Navigate to home — replace entire stack
        Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(authState.errorMessage ?? 'Authentication failed'),
          ),
        );
      }
    } else if (mounted) {
      final phoneState = ref.read(phoneAuthProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(phoneState.errorMessage ?? 'Invalid OTP'),
        ),
      );
    }

    if (mounted) setState(() => _isVerifying = false);
  }

  void _resendOtp() {
    if (!_canResend) return;
    ref.read(phoneAuthProvider.notifier).sendOtp(widget.phoneNumber);
    _startResendTimer();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgAuth,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 24),

                // Back button row
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.bgBorder),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 40),

                // PlayStats logo
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [
                      SportTheme.cricket.primary,
                      SportTheme.cricket.secondary,
                    ],
                  ).createShader(bounds),
                  child: Text(
                    'PlayStats',
                    style: GoogleFonts.inter(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 48),

                // Title
                Text(
                  'Verify OTP',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'We sent a 6-digit code to',
                  style: GoogleFonts.inter(
                    color: AppColors.textMuted,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.phoneNumber,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 40),

                // OTP boxes
                _buildOtpBoxes(),

                const SizedBox(height: 32),

                // Verify button
                _buildVerifyButton(),

                const SizedBox(height: 24),

                // Resend
                _buildResendRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOtpBoxes() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(6, (index) {
        return Container(
          width: 42,
          height: 52,
          margin: EdgeInsets.only(right: index < 5 ? 10 : 0),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _focusNodes[index].hasFocus
                  ? SportTheme.cricket.primary
                  : _controllers[index].text.isNotEmpty
                      ? SportTheme.cricket.borderTint
                      : AppColors.bgBorder,
              width: 1.5,
            ),
          ),
          child: Center(
            child: TextField(
              controller: _controllers[index],
              focusNode: _focusNodes[index],
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 1,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                border: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (value) {
                if (value.isNotEmpty && index < 5) {
                  _focusNodes[index + 1].requestFocus();
                } else if (value.isEmpty && index > 0) {
                  _focusNodes[index - 1].requestFocus();
                }
                setState(() {});
                // Auto-verify when all 6 digits entered
                if (_otpCode.length == 6) {
                  _verifyOtp();
                }
              },
            ),
          ),
        );
      }),
    );
  }

  Widget _buildVerifyButton() {
    final isEnabled = _otpCode.length == 6 && !_isVerifying;

    return GestureDetector(
      onTap: isEnabled ? _verifyOtp : null,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          gradient: isEnabled
              ? LinearGradient(
                  colors: [
                    SportTheme.cricket.primary,
                    SportTheme.cricket.secondary,
                  ],
                )
              : null,
          color: isEnabled ? null : AppColors.bgBorder,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          child: _isVerifying
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Color(0xFF111111),
                  ),
                )
              : Text(
                  'Verify & Continue',
                  style: GoogleFonts.inter(
                    color: isEnabled
                        ? const Color(0xFF111111)
                        : AppColors.textDim,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildResendRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          "Didn't receive the code? ",
          style: GoogleFonts.inter(
            color: AppColors.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        GestureDetector(
          onTap: _canResend ? _resendOtp : null,
          child: Text(
            _canResend ? 'Resend' : 'Resend in ${_resendSeconds}s',
            style: GoogleFonts.inter(
              color: _canResend
                  ? SportTheme.cricket.primary
                  : AppColors.textDim,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
