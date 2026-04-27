import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:playstats/core/theme/app_theme.dart';
import 'package:playstats/core/api/vercel_api_service.dart';
import 'package:playstats/shared/providers/sport_provider.dart';

/// Shows the add team panel as a bottom sheet
void showAddTeamPanel(
    BuildContext context, String tournamentId, VoidCallback onAdded) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddTeamPanel(
      tournamentId: tournamentId,
      onAdded: onAdded,
    ),
  );
}

class _AddTeamPanel extends ConsumerStatefulWidget {
  final String tournamentId;
  final VoidCallback onAdded;

  const _AddTeamPanel({
    required this.tournamentId,
    required this.onAdded,
  });

  @override
  ConsumerState<_AddTeamPanel> createState() => _AddTeamPanelState();
}

class _AddTeamPanelState extends ConsumerState<_AddTeamPanel> {
  final _nameController = TextEditingController();
  final _captainNameController = TextEditingController();
  final _captainPhoneController = TextEditingController();
  File? _selectedImage;
  bool _isSubmitting = false;

  // Captain phone search
  Timer? _captainSearchTimer;
  List<Map<String, dynamic>> _captainSearchResults = [];
  bool _isSearchingCaptain = false;

  @override
  void dispose() {
    _nameController.dispose();
    _captainNameController.dispose();
    _captainPhoneController.dispose();
    _captainSearchTimer?.cancel();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (picked != null) {
        setState(() => _selectedImage = File(picked.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick image: $e'),
            backgroundColor: AppColors.liveRed,
          ),
        );
      }
    }
  }

  void _showImageSourceDialog() {
    final sportTheme = ref.read(sportThemeProvider);
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Choose Image Source',
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        _pickImage(ImageSource.camera);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: sportTheme.bgTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sportTheme.borderTint),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.camera_alt_rounded,
                                color: sportTheme.primary, size: 28),
                            const SizedBox(height: 8),
                            Text(
                              'Camera',
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(context);
                        _pickImage(ImageSource.gallery);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: sportTheme.bgTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sportTheme.borderTint),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.photo_library_rounded,
                                color: sportTheme.primary, size: 28),
                            const SizedBox(height: 8),
                            Text(
                              'Gallery',
                              style: GoogleFonts.inter(
                                color: AppColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onCaptainPhoneChanged(String value) {
    _captainSearchTimer?.cancel();
    if (value.length < 3) {
      setState(() {
        _captainSearchResults = [];
        _isSearchingCaptain = false;
      });
      return;
    }
    setState(() => _isSearchingCaptain = true);
    _captainSearchTimer = Timer(const Duration(milliseconds: 500), () {
      _searchCaptain(value);
    });
  }

  Future<void> _searchCaptain(String phone) async {
    try {
      final api = VercelApiService();
      final result = await api.get('/api/players/search?phone=$phone');
      final users = result['users'] as List? ?? [];
      if (mounted) {
        setState(() {
          _captainSearchResults = users.cast<Map<String, dynamic>>();
          _isSearchingCaptain = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() { _captainSearchResults = []; _isSearchingCaptain = false; });
    }
  }

  void _selectCaptain(Map<String, dynamic> user) {
    setState(() {
      _captainNameController.text = user['name'] as String? ?? '';
      _captainPhoneController.text =
          (user['mobile_number'] as String? ?? '').replaceFirst('+91', '');
      _captainSearchResults = [];
    });
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    setState(() => _isSubmitting = true);
    final api = VercelApiService();

    try {
      debugPrint('[ADD-TEAM] Submitting: tournamentId=${widget.tournamentId}, name=$name');
      final result = await api.post('/api/teams/create', {
        'tournamentId': widget.tournamentId,
        'name': name,
        'captainPhone': _captainPhoneController.text.trim().isNotEmpty
            ? '+91${_captainPhoneController.text.trim()}'
            : null,
      });
      debugPrint('[ADD-TEAM] Result: $result');

      // If image selected and team created, upload logo
      if (_selectedImage != null && result['teamId'] != null) {
        try {
          // Upload the logo to Nhost storage and update team
          // For now, the image picker is a placeholder
          // In production, upload to Nhost Storage then call:
          // api.post('/api/teams/update-logo', { 'team_id': ..., 'logo_url': ... })
        } catch (_) {
          // Logo upload failure shouldn't block team creation
        }
      }

      widget.onAdded();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Team "$name" added!'),
            backgroundColor: const Color(0xFF065f46),
          ),
        );
      }
    } catch (e) {
      debugPrint('[ADD-TEAM] Error: $e');
      if (mounted) {
        String errorMsg = 'Failed to add team';
        if (e is ApiException) {
          try {
            final body = jsonDecode(e.message) as Map<String, dynamic>;
            errorMsg = body['error'] as String? ?? errorMsg;
          } catch (_) {
            errorMsg = e.message;
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: AppColors.liveRed,
          ),
        );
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
                'Add Team',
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
                  _buildLabel('TEAM NAME *'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _nameController,
                    hint: 'e.g. Warriors XI',
                    sportTheme: sportTheme,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('CAPTAIN NAME'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _captainNameController,
                    hint: 'e.g. John Doe',
                    sportTheme: sportTheme,
                  ),
                  const SizedBox(height: 20),

                  _buildLabel('CAPTAIN PHONE'),
                  const SizedBox(height: 8),
                  _buildInput(
                    controller: _captainPhoneController,
                    hint: 'Search by phone number',
                    sportTheme: sportTheme,
                    keyboardType: TextInputType.phone,
                    onChanged: _onCaptainPhoneChanged,
                  ),
                  // Search results dropdown
                  if (_isSearchingCaptain)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  if (_captainSearchResults.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.bgBorder),
                      ),
                      child: Column(
                        children: _captainSearchResults.map((user) {
                          return GestureDetector(
                            onTap: () => _selectCaptain(user),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                      color: AppColors.bgBorder, width: 0.5),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user['name'] as String? ?? 'Unknown',
                                          style: GoogleFonts.inter(
                                            color: AppColors.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          user['mobile_number'] as String? ??
                                              '',
                                          style: GoogleFonts.inter(
                                            color: AppColors.textHint,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.add_circle_outline,
                                      color: sportTheme.primary, size: 20),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 20),

                  _buildLabel('TEAM LOGO'),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _showImageSourceDialog,
                    child: Container(
                      height: 100,
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.bgBorder, width: 1.5),
                      ),
                      child: _selectedImage != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: Image.file(
                                _selectedImage!,
                                width: double.infinity,
                                height: 100,
                                fit: BoxFit.cover,
                              ),
                            )
                          : Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo_outlined,
                                      color: AppColors.textHint, size: 28),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tap to select logo',
                                    style: GoogleFonts.inter(
                                      color: AppColors.textHint,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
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
                          'Add Team',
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
    void Function(String)? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: (v) {
        setState(() {});
        onChanged?.call(v);
      },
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
      ),
    );
  }
}
