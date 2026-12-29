import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:buddy/config/theme.dart';
import 'package:buddy/services/verification_service.dart';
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

  Future<void> _uploadDocument() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked == null) return;

    setState(() => _isUploading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw Exception('Please sign in again');
      final downloadUrl = await FirebaseStorageService.uploadImage(
        picked.path,
        folder: 'id_documents/$uid',
      );
      // Download links skip the storage rules and profiles are readable by any
      // signed-in user, so save only the path.
      await _verificationService.submitIdVerification(
        _selectedIdType,
        FirebaseStorage.instance.refFromURL(downloadUrl).fullPath,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Verification submitted successfully! Badge activated.',
            ),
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
            color: isDark ? const Color(0xFF1F222A) : Colors.white,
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
                      color: Colors.grey.withOpacity(0.3),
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
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Verified badges boost responses by up to 3x',
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  isDark ? Colors.grey[400] : Colors.grey[600],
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
                    if (user != null && !status.emailVerified) {
                      await user.sendEmailVerification();
                      await _verificationService.markEmailVerified();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Verification updated for email.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    }
                  },
                ),
                const SizedBox(height: 12),
                _buildVerificationTile(
                  icon: Icons.phone_outlined,
                  title: 'Phone Number',
                  subtitle:
                      user?.phoneNumber?.isNotEmpty == true
                          ? user!.phoneNumber!
                          : 'Verified through account signup',
                  isVerified: status.phoneVerified,
                  onAction: () {},
                ),
                const SizedBox(height: 12),
                _buildVerificationTile(
                  icon: Icons.badge_outlined,
                  title: 'ID Verification',
                  subtitle:
                      status.idVerified
                          ? 'Government / Student ID verified'
                          : 'Upload ID proof to earn verified shield',
                  isVerified: status.idVerified,
                  customTrailing:
                      !status.idVerified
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
            backgroundColor: const Color(0xFF23262F),
            title: const Text(
              'Submit ID Proof',
              style: TextStyle(color: Colors.white),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select document type:',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedIdType,
                  dropdownColor: const Color(0xFF23262F),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.black26,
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
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _uploadDocument();
                },
                child: const Text('Choose Photo'),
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
        color: const Color(0xFF2A2E39).withOpacity(0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              isVerified
                  ? Colors.green.withOpacity(0.3)
                  : Colors.white.withOpacity(0.06),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: isVerified ? Colors.green : Colors.grey, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.check_circle_rounded,
                        color: Colors.green,
                        size: 15,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: Colors.grey[400], fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (customTrailing != null)
            customTrailing
          else if (!isVerified)
            TextButton(
              onPressed: onAction,
              child: const Text('Verify', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
