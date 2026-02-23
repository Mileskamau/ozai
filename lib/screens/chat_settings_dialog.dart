// chat_settings_dialog.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class ChatSettingsDialog extends StatefulWidget {
  final bool isEncryptionEnabled;
  final bool showPhoneNumbers;
  final String? profilePicture;
  final String? chatBackground;
  final ValueChanged<bool> onEncryptionChanged;
  final ValueChanged<bool> onShowPhoneChanged;
  final ValueChanged<String?> onProfilePictureChanged;
  final ValueChanged<String?> onBackgroundChanged;

  const ChatSettingsDialog({
    super.key,
    required this.isEncryptionEnabled,
    required this.showPhoneNumbers,
    required this.profilePicture,
    required this.chatBackground,
    required this.onEncryptionChanged,
    required this.onShowPhoneChanged,
    required this.onProfilePictureChanged,
    required this.onBackgroundChanged,
  });

  @override
  State<ChatSettingsDialog> createState() => _ChatSettingsDialogState();
}

class _ChatSettingsDialogState extends State<ChatSettingsDialog> {
  final ImagePicker _imagePicker = ImagePicker();
  late bool _isEncryptionEnabled;
  late bool _showPhoneNumbers;

  @override
  void initState() {
    super.initState();
    _isEncryptionEnabled = widget.isEncryptionEnabled;
    _showPhoneNumbers = widget.showPhoneNumbers;
  }

  Future<void> _pickImage(ImageSource source, bool isProfile) async {
    try {
      final pickedFile = await _imagePicker.pickImage(source: source);
      if (pickedFile != null) {
        // In a real app, you would upload this to Firebase Storage
        // and get the download URL
        final imagePath = pickedFile.path;
        if (isProfile) {
          widget.onProfilePictureChanged(imagePath);
        } else {
          widget.onBackgroundChanged(imagePath);
        }
        setState(() {});
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error picking image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showImageSourceDialog(bool isProfile) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[800],
        title: Text(
          isProfile ? 'Profile Picture' : 'Background Image',
          style: GoogleFonts.poppins(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.white),
              title: Text(
                'Take Photo',
                style: GoogleFonts.poppins(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera, isProfile);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.white),
              title: Text(
                'Choose from Gallery',
                style: GoogleFonts.poppins(color: Colors.white),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery, isProfile);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.grey[800],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chat Settings',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 24),

            // Profile Picture
            _buildSettingSection(
              title: 'Profile Picture',
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundImage: widget.profilePicture != null
                        ? FileImage(File(widget.profilePicture!))
                        : null,
                    child: widget.profilePicture == null
                        ? const Icon(Icons.person, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _showImageSourceDialog(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey[700],
                      ),
                      child: Text(
                        'Change Picture',
                        style: GoogleFonts.poppins(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Background Image
            _buildSettingSection(
              title: 'Chat Background',
              child: Column(
                children: [
                  if (widget.chatBackground != null)
                    Container(
                      height: 100,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        image: DecorationImage(
                          image: FileImage(File(widget.chatBackground!)),
                          fit: BoxFit.cover,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _showImageSourceDialog(false),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey[700],
                          ),
                          child: Text(
                            'Set Background',
                            style: GoogleFonts.poppins(color: Colors.white),
                          ),
                        ),
                      ),
                      if (widget.chatBackground != null) ...[
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () {
                            widget.onBackgroundChanged(null);
                            setState(() {});
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade600,
                          ),
                          child: Text(
                            'Remove',
                            style: GoogleFonts.poppins(color: Colors.white),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Privacy Settings
            _buildSettingSection(
              title: 'Privacy Settings',
              child: Column(
                children: [
                  SwitchListTile(
                    title: Text(
                      'Enable Encryption',
                      style: GoogleFonts.poppins(color: Colors.white),
                    ),
                    subtitle: Text(
                      'Encrypt all chat messages for security',
                      style: GoogleFonts.poppins(color: Colors.white54),
                    ),
                    value: _isEncryptionEnabled,
                    onChanged: (value) {
                      setState(() => _isEncryptionEnabled = value);
                      widget.onEncryptionChanged(value);
                    },
                    activeColor: Colors.orange.shade600,
                  ),
                  SwitchListTile(
                    title: Text(
                      'Show Phone Number',
                      style: GoogleFonts.poppins(color: Colors.white),
                    ),
                    subtitle: Text(
                      'Display your phone number in profile',
                      style: GoogleFonts.poppins(color: Colors.white54),
                    ),
                    value: _showPhoneNumbers,
                    onChanged: (value) {
                      setState(() => _showPhoneNumbers = value);
                      widget.onShowPhoneChanged(value);
                    },
                    activeColor: Colors.orange.shade600,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white70,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text('Cancel', style: GoogleFonts.poppins()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange.shade600,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(
                      'Save',
                      style: GoogleFonts.poppins(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingSection({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}
