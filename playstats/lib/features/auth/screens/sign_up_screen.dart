import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/theme/sport_theme.dart';
import 'package:playstats/core/auth/auth_provider.dart';

/// Sign Up screen — name, mobile, email, password
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (name.isEmpty || mobile.isEmpty || email.isEmpty || password.isEmpty) {
      _showError('Please fill in all fields');
      return;
    }
    if (mobile.length < 10) {
      _showError('Please enter a valid 10-digit mobile number');
      return;
    }
    if (password.length < 6) {
      _showError('Password must be at least 6 characters');
      return;
    }

    setState(() => _isLoading = true);

    final fullMobile = '+91$mobile';
    await ref.read(authStateProvider.notifier).signUp(
          email: email,
          password: password,
          name: name,
          mobileNumber: fullMobile,
        );

    if (!mounted) return;
    setState(() => _isLoading = false);

    final authState = ref.read(authStateProvider);
    if (authState.status == AuthStatus.authenticated) {
      // Pop back — AuthGate will handle navigation to home
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else if (authState.status == AuthStatus.error &&
        authState.errorMessage != null) {
      _showError(authState.errorMessage!);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red.shade800),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = SportTheme.cricket;

    return Scaffold(
      backgroundColor: AppColors.bgAuth,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 32),

                // Watermark
                Opacity(
                  opacity: 0.04,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(SportTheme.cricket.emoji,
                          style: const TextStyle(fontSize: 48)),
                      const SizedBox(width: 16),
                      Text(SportTheme.volleyball.emoji,
                          style: const TextStyle(fontSize: 48)),
                      const SizedBox(width: 16),
                      Text(SportTheme.badminton.emoji,
                          style: const TextStyle(fontSize: 48)),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // Logo
                ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    colors: [accent.primary, accent.secondary],
                  ).createShader(bounds),
                  child: Text(
                    'PlayStats',
                    style: GoogleFonts.inter(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: 1,
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  'Join PlayStats',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Create your free account',
                  style: GoogleFonts.inter(
                    color: AppColors.textHint,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 24),

                // Full Name
                _buildLabel('Full Name'),
                const SizedBox(height: 7),
                _buildInput(
                  controller: _nameController,
                  hint: 'e.g. Vijay Narayanan',
                  keyboardType: TextInputType.name,
                ),

                const SizedBox(height: 14),

                // Mobile Number
                _buildLabel('Mobile Number'),
                const SizedBox(height: 7),
                _buildMobileInput(),

                const SizedBox(height: 14),

                // Email
                _buildLabel('Email'),
                const SizedBox(height: 7),
                _buildInput(
                  controller: _emailController,
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                ),

                const SizedBox(height: 14),

                // Password
                _buildLabel('Password'),
                const SizedBox(height: 7),
                _buildPasswordInput(),

                const SizedBox(height: 24),

                // Create Account button
                _buildPrimaryButton('Create Account', _signUp),

                const SizedBox(height: 18),

                // Sign in link
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Already have an account? ',
                      style: GoogleFonts.inter(
                        color: AppColors.textHint,
                        fontSize: 13,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Text(
                        'Sign In',
                        style: GoogleFonts.inter(
                          color: accent.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text.toUpperCase(),
        style: GoogleFonts.inter(
          color: AppColors.textHint,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14),
      decoration: _inputDecoration(hint),
    );
  }

  Widget _buildMobileInput() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.bgBorder, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: const BoxDecoration(
              border: Border(
                  right: BorderSide(color: AppColors.bgBorder, width: 1)),
            ),
            child: Text(
              '+91',
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _mobileController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 14),
              decoration: InputDecoration(
                hintText: '98765 43210',
                hintStyle:
                    GoogleFonts.inter(color: AppColors.textDim, fontSize: 14),
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordInput() {
    return TextField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 14),
      decoration: _inputDecoration('Create a password').copyWith(
        suffixIcon: GestureDetector(
          onTap: () => setState(() => _obscurePassword = !_obscurePassword),
          child: Icon(
            _obscurePassword ? Icons.visibility_off : Icons.visibility,
            color: AppColors.textDim,
            size: 20,
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(color: AppColors.textDim, fontSize: 14),
      filled: true,
      fillColor: AppColors.bgCard,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.bgBorder, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
            BorderSide(color: SportTheme.cricket.primary, width: 1.5),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    );
  }

  Widget _buildPrimaryButton(String label, VoidCallback onTap) {
    final accent = SportTheme.cricket;
    return GestureDetector(
      onTap: _isLoading ? null : onTap,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [accent.primary, accent.secondary],
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          child: _isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Color(0xFF111111),
                  ),
                )
              : Text(
                  label,
                  style: GoogleFonts.inter(
                    color: const Color(0xFF111111),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }
}
