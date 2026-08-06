import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

const Color kNavy       = Color(0xFF1A2B6D);
const Color kBlue       = Color(0xFF2563EB);
const Color kPink       = Color(0xFFEC4899);
const Color kBackground = Color(0xFFF5F7FF);
const Color kCardWhite  = Color(0xFFFFFFFF);
const Color kTextMuted  = Color(0xFF6B7280);
const Color kGreen      = Color(0xFF10B981);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController  = TextEditingController();
  final _phoneController = TextEditingController();

  final User? _user = FirebaseAuth.instance.currentUser;

  bool _isEditing = false;
  bool _isLoading = true;
  bool _isSaving  = false;

  String? _photoUrl;
  File? _pickedImage;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  DocumentReference<Map<String, dynamic>>? get _userDoc {
    if (_user == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(_user.uid);
  }

  Future<void> _loadProfile() async {
    try {
      final doc = await _userDoc?.get();
      final data = doc?.data();

      _nameController.text  = data?['name'] as String? ?? _user?.displayName ?? '';
      _phoneController.text = data?['phone'] as String? ?? '';
      _photoUrl              = data?['photoUrl'] as String? ?? _user?.photoURL;
    } catch (e) {
      _showSnackBar('Error loading profile: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() => _pickedImage = File(picked.path));
    }
  }

  Future<String?> _uploadPhoto() async {
    if (_pickedImage == null || _user == null) return _photoUrl;

    final ref = FirebaseStorage.instance
        .ref()
        .child('profile_photos')
        .child('${_user.uid}.jpg');

    await ref.putFile(_pickedImage!);
    return await ref.getDownloadURL();
  }

  Future<void> _saveProfile() async {
    if (_nameController.text.trim().isEmpty) {
      _showSnackBar('Name cannot be empty', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    try {
      final newPhotoUrl = await _uploadPhoto();

      await _userDoc?.set({
        'name':     _nameController.text.trim(),
        'phone':    _phoneController.text.trim(),
        'photoUrl': newPhotoUrl,
      }, SetOptions(merge: true));

      // Keep Firebase Auth profile in sync too
      await _user?.updateDisplayName(_nameController.text.trim());
      if (newPhotoUrl != null) {
        await _user?.updatePhotoURL(newPhotoUrl);
      }

      setState(() {
        _photoUrl = newPhotoUrl;
        _pickedImage = null;
        _isEditing = false;
      });

      _showSnackBar('Profile updated successfully');
    } catch (e) {
      _showSnackBar('Error saving profile: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError ? kPink : kGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(message, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: kBackground,
        body: Center(child: CircularProgressIndicator(color: kBlue)),
      );
    }

    return Scaffold(
      backgroundColor: kBackground,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: const Text(
          "Profile",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [kNavy, kBlue, kPink],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          if (!_isEditing)
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.white),
              onPressed: () => setState(() => _isEditing = true),
            )
          else
            TextButton(
              onPressed: () {
                setState(() {
                  _isEditing = false;
                  _pickedImage = null;
                });
                _loadProfile(); // revert unsaved changes
              },
              child: const Text("Cancel", style: TextStyle(color: Colors.white)),
            ),
        ],
      ),

      body: ListView(
        children: [
          // ── Header ──────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(25),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [kNavy, kBlue, kPink],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 45,
                      backgroundColor: Colors.white,
                      backgroundImage: _pickedImage != null
                          ? FileImage(_pickedImage!) as ImageProvider
                          : (_photoUrl != null ? NetworkImage(_photoUrl!) : null),
                      child: (_pickedImage == null && _photoUrl == null)
                          ? const Icon(Icons.person, size: 50, color: kBlue)
                          : null,
                    ),
                    if (_isEditing)
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: kBlue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.camera_alt,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!_isEditing) ...[
                  Text(
                    _nameController.text.isNotEmpty
                        ? _nameController.text
                        : "BSafe User",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _user?.email ?? "No email",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                  ),
                ] else
                  Text(
                    _user?.email ?? "No email",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Editable fields or read-only cards ──────────────────
          if (_isEditing) ...[
            _editField(
              label: "Full Name",
              controller: _nameController,
              icon: Icons.person_outline,
              inputType: TextInputType.name,
            ),
            _editField(
              label: "Phone Number",
              controller: _phoneController,
              icon: Icons.phone_outlined,
              inputType: TextInputType.phone,
            ),
          ] else ...[
            _infoCard(Icons.email, "Email", _user?.email ?? "Not available"),
            _infoCard(Icons.phone, "Phone",
                _phoneController.text.isNotEmpty ? _phoneController.text : "Not set"),
            _infoCard(Icons.fingerprint, "User ID", _user?.uid ?? ""),
          ],

          const SizedBox(height: 20),

          // ── Save button (edit mode only) ────────────────────────
          if (_isEditing)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveProfile,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2.5),
                        )
                      : const Text(
                          "Save Changes",
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),

          const SizedBox(height: 20),

          // ── Logout ───────────────────────────────────────────────
          if (!_isEditing)
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPink,
                    padding: const EdgeInsets.all(14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () async {
                    await FirebaseAuth.instance.signOut();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.logout, color: Colors.white),
                  label: const Text("Logout", style: TextStyle(color: Colors.white)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _editField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required TextInputType inputType,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: kCardWhite,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: controller,
          keyboardType: inputType,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon, color: kBlue),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  Widget _infoCard(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: kCardWhite,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: kBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: kBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: kTextMuted, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: kNavy),
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}