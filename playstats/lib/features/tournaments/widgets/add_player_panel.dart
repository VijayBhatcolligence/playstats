import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

/// Shows the add player panel as a bottom sheet
void showAddPlayerPanel(
    BuildContext context, String teamId, VoidCallback onAdded) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddPlayerPanel(teamId: teamId, onAdded: onAdded),
  );
}

class _AddPlayerPanel extends ConsumerStatefulWidget {
  final String teamId;
  final VoidCallback onAdded;

  const _AddPlayerPanel({required this.teamId, required this.onAdded});

  @override
  ConsumerState<_AddPlayerPanel> createState() => _AddPlayerPanelState();
}

class _AddPlayerPanelState extends ConsumerState<_AddPlayerPanel> {
  final _phoneController = TextEditingController();
  final _nameController = TextEditingController();
  final _jerseyController = TextEditingController();
  bool _isSubmitting = false;
  bool _isSearching = false;
  Timer? _debounceTimer;
  List<Map<String, dynamic>> _searchResults = [];
  String? _selectedUserId;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    _jerseyController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onPhoneChanged(String value) {
    _debounceTimer?.cancel();
    _selectedUserId = null;

    if (value.length < 3) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _searchPlayers(value);
    });
  }

  Future<void> _searchPlayers(String phone) async {
    try {
      final api = VercelApiService();
      debugPrint('[SEARCH] Searching for phone: $phone');
      final result = await api.get('/api/players/search?phone=$phone');
      debugPrint('[SEARCH] Result: $result');
      final players = result['users'] as List? ?? [];
      if (mounted) {
        setState(() {
          _searchResults = players.cast<Map<String, dynamic>>();
          _isSearching = false;
        });
      }
    } catch (e) {
      debugPrint('[SEARCH] Error: $e');
      if (mounted) {
        setState(() {
          _searchResults = [];
          _isSearching = false;
        });
      }
    }
  }

  void _selectUser(Map<String, dynamic> user) {
    setState(() {
      _selectedUserId = user['id'] as String?;
      _nameController.text = user['name'] as String? ?? '';
      _phoneController.text =
          (user['mobile_number'] as String? ?? '').replaceFirst('+91', '');
      _searchResults = [];
    });
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    final api = VercelApiService();

    try {
      debugPrint('[ADD-PLAYER] Submitting: teamId=${widget.teamId}, name=$name, phone=${_phoneController.text.trim()}');
      await api.post('/api/teams/add-player', {
        'teamId': widget.teamId,
        'name': name,
        'phone': _phoneController.text.trim().isNotEmpty
            ? '+91${_phoneController.text.trim()}'
            : '+910000000000',
        'jerseyNumber': _jerseyController.text.trim().isNotEmpty
            ? int.tryParse(_jerseyController.text.trim())
            : null,
      });

      widget.onAdded();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Player "$name" added!'),
            backgroundColor: const Color(0xFF065f46),
          ),
        );
      }
    } catch (e) {
      debugPrint('[ADD-PLAYER] Error: $e');
      if (mounted) {
        String errorMsg = 'Failed to add player';
        if (e is ApiException) {
          try {
            final body = jsonDecode(e.message) as Map<String, dynamic>;
            errorMsg = body['error'] as String? ?? errorMsg;
          } catch (_) {
            errorMsg = e.message;
          }
        }
        setState(() => _errorMessage = errorMsg);
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sportTheme = ref.watch(sportThemeProvider);
    final screenHeight = MediaQuery.of(context).size.height;
    final canSubmit = _nameController.text.trim().isNotEmpty && !_isSubmitting;

    return Container(
      height: screenHeight * 0.75,
      decoration: const BoxDecoration(
        color: AppColors.bgMain,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          // Drag pill
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.bgBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Add Player',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Form
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Error banner
                  if (_errorMessage != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7F1D1D),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Color(0xFFFCA5A5), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: GoogleFonts.inter(
                                color: const Color(0xFFFCA5A5),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => setState(() => _errorMessage = null),
                            child: const Icon(Icons.close, color: Color(0xFFFCA5A5), size: 16),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  _buildLabel('PHONE NUMBER'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _phoneController,
                    hint: 'Search by phone number',
                    sportTheme: sportTheme,
                    keyboardType: TextInputType.phone,
                    onChanged: _onPhoneChanged,
                    suffixIcon: _isSearching
                        ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.textMuted,
                              ),
                            ),
                          )
                        : null,
                  ),

                  // Search results dropdown
                  if (_searchResults.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sportTheme.borderTint),
                      ),
                      child: Column(
                        children: _searchResults.map((user) {
                          final name = user['display_name'] as String? ??
                              user['name'] as String? ??
                              'Unknown';
                          final phone = user['phone_number'] as String? ??
                              user['phone'] as String? ??
                              '';
                          return GestureDetector(
                            onTap: () => _selectUser(user),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: AppColors.bgBorder
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: sportTheme.bgTint,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      Icons.person_outline,
                                      color: sportTheme.primary,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: GoogleFonts.inter(
                                            color: AppColors.textPrimary,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          phone,
                                          style: GoogleFonts.inter(
                                            color: AppColors.textMuted,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.add_circle_outline,
                                    color: sportTheme.primary,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                  if (_selectedUserId != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_rounded,
                              color: AppColors.finishedText, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'User found and linked',
                            style: GoogleFonts.inter(
                              color: AppColors.finishedText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 20),

                  _buildLabel('PLAYER NAME *'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _nameController,
                    hint: 'Full name',
                    sportTheme: sportTheme,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('JERSEY NUMBER'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _jerseyController,
                    hint: 'Optional',
                    sportTheme: sportTheme,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),

          // Submit button
          Container(
            padding: EdgeInsets.fromLTRB(
              24,
              16,
              24,
              MediaQuery.of(context).padding.bottom + 16,
            ),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.bgBorder)),
            ),
            child: GestureDetector(
              onTap: canSubmit ? _submit : null,
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                  gradient: canSubmit ? sportTheme.gradient : null,
                  color: canSubmit ? null : AppColors.bgBorder,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Color(0xFF111111),
                          ),
                        )
                      : Text(
                          'Add Player',
                          style: GoogleFonts.inter(
                            color: canSubmit
                                ? const Color(0xFF111111)
                                : AppColors.textDim,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        color: AppColors.textHint,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required dynamic sportTheme,
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onChanged,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: GoogleFonts.inter(
        color: AppColors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.inter(
          color: AppColors.textHint,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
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
          borderSide: BorderSide(color: sportTheme.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        suffixIcon: suffixIcon,
      ),
    );
  }
}
