import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/admin_profile_controller.dart';

class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key, required this.profile});

  final AdminProfileController profile;

  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  static const Color peach = Color(0xFFFBE3D5);
  static const Color orange = Color(0xFFE96B32);
  static const Color darkBrown = Color(0xFF3D3029);
  static const Color muted = Color(0xFF8A7B72);

  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    widget.profile.addListener(_profileChanged);
  }

  @override
  void didUpdateWidget(covariant AdminProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) {
      oldWidget.profile.removeListener(_profileChanged);
      widget.profile.addListener(_profileChanged);
    }
  }

  @override
  void dispose() {
    widget.profile.removeListener(_profileChanged);
    super.dispose();
  }

  void _profileChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _pickProfilePhoto() async {
    if (_isUploadingPhoto) return;

    try {
      final pickedFile = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (pickedFile == null) return;

      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null) {
        throw Exception('Please log in again.');
      }

      final extension = pickedFile.name.split('.').last.toLowerCase();

      if (!['jpg', 'jpeg', 'png', 'webp'].contains(extension)) {
        throw Exception('Only JPG, PNG, and WebP images are allowed.');
      }

      final bytes = await pickedFile.readAsBytes();

      if (bytes.length > 2 * 1024 * 1024) {
        throw Exception('Profile picture must not exceed 2 MB.');
      }

      final normalizedExtension = extension == 'jpeg' ? 'jpg' : extension;

      final contentType = switch (normalizedExtension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };

      if (!mounted) return;

      setState(() => _isUploadingPhoto = true);

      final photoPath =
          '${user.id}/profile_${DateTime.now().microsecondsSinceEpoch}.$normalizedExtension';

      await client.storage
          .from('avatars')
          .uploadBinary(
            photoPath,
            bytes,
            fileOptions: FileOptions(contentType: contentType, upsert: false),
          );

      await widget.profile.updatePhotoPath(photoPath);

      if (!mounted) return;
      _showMessage('Profile picture updated successfully!');
    } catch (e) {
      if (!mounted) return;
      _showMessage('Failed to upload profile picture: $e');
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: widget.profile.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update full name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: orange,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    try {
      await widget.profile.updateName(name);
      if (mounted) _showMessage('Full name updated successfully.');
    } catch (e) {
      if (mounted) _showMessage('Failed to update full name: $e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _profileAvatar() {
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: peach,
        border: Border.all(color: orange.withValues(alpha: 0.3), width: 3),
      ),
      child: ClipOval(
        child: widget.profile.photoUrl != null
            ? Image.network(
                widget.profile.photoUrl!,
                key: ValueKey(widget.profile.photoUrl),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.person, size: 65, color: orange),
              )
            : const Icon(Icons.person, size: 65, color: orange),
      ),
    );
  }

  Widget _informationCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0E2DA)),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: peach,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: orange),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: muted, fontSize: 13)),
                const SizedBox(height: 5),
                SelectableText(
                  value,
                  style: const TextStyle(
                    color: darkBrown,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;

    final name = widget.profile.name;
    final email = widget.profile.email;

    if (widget.profile.isLoading) {
      return const Center(child: CircularProgressIndicator(color: orange));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'My Account',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: darkBrown,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Manage your administrator profile and account details.',
            style: TextStyle(color: muted, fontSize: 14),
          ),
          const SizedBox(height: 30),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF0E2DA)),
            ),
            child: Column(
              children: [
                _profileAvatar(),
                const SizedBox(height: 16),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: darkBrown,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit full name',
                  onPressed: _editName,
                  icon: const Icon(Icons.edit_outlined, color: orange),
                ),
                const SizedBox(height: 6),
                Text(
                  email.isNotEmpty
                      ? email
                      : (user?.email ?? 'No email available'),
                  style: const TextStyle(color: muted, fontSize: 14),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _isUploadingPhoto ? null : _pickProfilePhoto,
                  icon: _isUploadingPhoto
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: orange,
                          ),
                        )
                      : const Icon(Icons.camera_alt_outlined),
                  label: Text(
                    _isUploadingPhoto ? 'Uploading...' : 'Change Profile Photo',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: orange,
                    side: const BorderSide(color: orange),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'JPG, PNG, or WebP • Maximum size: 2 MB',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),
          const Text(
            'Account Details',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: darkBrown,
            ),
          ),
          const SizedBox(height: 15),

          _informationCard(
            icon: Icons.person_outline,
            label: 'Full Name',
            value: name,
          ),
          const SizedBox(height: 12),
          _informationCard(
            icon: Icons.email_outlined,
            label: 'Email Address',
            value: email.isNotEmpty
                ? email
                : (user?.email ?? 'No email available'),
          ),
          const SizedBox(height: 12),
          _informationCard(
            icon: Icons.admin_panel_settings_outlined,
            label: 'Account Role',
            value: widget.profile.role,
          ),
        ],
      ),
    );
  }
}
