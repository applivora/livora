import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:buddy/config/livora_tokens.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/services/verification_service.dart';
import 'package:buddy/widgets/email_code_sheet.dart';
import 'package:buddy/widgets/phone_code_sheet.dart';
import 'package:buddy/services/firebase_storage_service.dart';

class VerificationSheet extends StatefulWidget {
  const VerificationSheet({super.key});

  @override
  State<VerificationSheet> createState() => _VerificationSheetState();
}

class _VerificationSheetState extends State<VerificationSheet> {
  final VerificationService _verificationService = VerificationService();
  bool _isUploading = false;
  String _selectedIdType = 'College / Student ID';

  final List<String> _idTypes = [
    'College / Student ID',
    'Aadhaar Card',
    'Passport',
    'Driver License',
  ];

  String? _rejectReason;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      // Google accounts and opened links are verified already
      await _verificationService.markEmailVerified();
    } catch (e) {
      debugPrint('Could not check email: $e');
    }
    try {
      final reason =
          (await _verificationService.idSubmission())?['rejectReason'];
      if (mounted && reason is String) setState(() => _rejectReason = reason);
    } catch (e) {
      debugPrint('Could not load ID review: $e');
    }
  }

  Future<void> _uploadDocument(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 70);
    if (picked == null) return;

    setState(() => _isUploading = true);
    try {
      final downloadUrl = await FirebaseStorageService.uploadImage(
        kIsWeb ? picked : picked.path,
        folder: 'id_documents/${FirebaseAuth.instance.currentUser!.uid}',
      );
      await _verificationService.submitIdVerification(
        _selectedIdType,
        FirebaseStorage.instance.refFromURL(downloadUrl).fullPath,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Submitted. Your ID badge appears after review.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to upload document: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<VerificationStatus>(
      stream: _verificationService.getVerificationStatusStream(),
      builder: (context, snapshot) {
        final status = snapshot.data ?? const VerificationStatus();

        return Container(
          decoration: BoxDecoration(
            color: context.tokens.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            top: 20,
            left: 20,
            right: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.tokens.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: BuddyTheme.primaryColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: BuddyTheme.primaryColor,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Profile Verification',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              color: context.tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'A verified badge helps people trust you',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.tokens.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildVerificationTile(
                  icon: Icons.email_outlined,
                  title: 'Email Verification',
                  subtitle: user?.email ?? 'No email linked',
                  isVerified: status.emailVerified,
                  onAction: () async {
                    if (!await showEmailCodeSheet(context)) return;
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Email verified.')),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildVerificationTile(
                  icon: Icons.phone_outlined,
                  title: 'Phone Number',
                  subtitle:
                      user?.phoneNumber?.isNotEmpty == true
                          ? user!.phoneNumber!
                          : 'Add your number with a code by SMS',
                  isVerified: status.phoneVerified,
                  onAction: () async {
                    if (!await showPhoneCodeSheet(context)) return;
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Phone verified.')),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildVerificationTile(
                  icon: Icons.badge_outlined,
                  title: 'ID Verification',
                  subtitle: switch ((status.idVerified, status.idStatus)) {
                    (true, _) => status.badgeBasis,
                    (false, 'pending') => 'Our team is checking your photo',
                    (false, 'rejected') =>
                      'Not accepted: ${_rejectReason ?? 'upload again'}',
                    _ => 'Upload ID proof to earn verified shield',
                  },
                  isVerified: status.idVerified,
                  customTrailing:
                      !status.idVerified && status.idStatus != 'pending'
                          ? TextButton(
                            onPressed: _isUploading ? null : _showUploadDialog,
                            child:
                                _isUploading
                                    ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Text('Verify ID'),
                          )
                          : null,
                  onAction: () {},
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: BuddyTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showUploadDialog() {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            backgroundColor: context.tokens.surface,
            title: Text(
              'Submit ID Proof',
              style: TextStyle(color: context.tokens.textPrimary),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A Livora team member checks this photo by hand. Other users '
                  'never see it. For Aadhaar, cover the first 8 digits.',
                  style: context.tokens.label,
                ),
                const SizedBox(height: 12),
                Text(
                  'Select document type:',
                  style: TextStyle(
                    color: context.tokens.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedIdType,
                  dropdownColor: context.tokens.surface,
                  style: TextStyle(color: context.tokens.textPrimary),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: context.tokens.bg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  items:
                      _idTypes
                          .map(
                            (t) => DropdownMenuItem(value: t, child: Text(t)),
                          )
                          .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedIdType = val);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Cancel',
                  style: TextStyle(color: context.tokens.textSecondary),
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _uploadDocument(ImageSource.gallery);
                },
                child: const Text('Gallery'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _uploadDocument(ImageSource.camera);
                },
                child: const Text('Take photo'),
              ),
            ],
          ),
    );
  }

  Widget _buildVerificationTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isVerified,
    required VoidCallback onAction,
    Widget? customTrailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.tokens.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isVerified
                  ? context.tokens.success.withOpacity(0.3)
                  : context.tokens.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color:
                isVerified
                    ? context.tokens.success
                    : context.tokens.textSecondary,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: context.tokens.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.check_circle_rounded,
                        color: context.tokens.success,
                        size: 15,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.tokens.textSecondary,
                    fontSize: 11,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (customTrailing != null)
            customTrailing
          else if (!isVerified && title != 'ID Verification')
            TextButton(
              onPressed: onAction,
              child: const Text('Verify', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
