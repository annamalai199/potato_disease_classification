import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

class ProfilePage extends StatefulWidget {
  final bool isDarkMode;
  final VoidCallback toggleDarkMode;

  const ProfilePage({
    super.key,
    required this.isDarkMode,
    required this.toggleDarkMode,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final User? user = FirebaseAuth.instance.currentUser;
  final TextEditingController _nameController = TextEditingController();
  bool _isUpdating = false;
  bool _isPicLoading = false;
  String? _localImageBase64;

  // Colors for dark theme with black background
  final Color _backgroundColor = Colors.black;
  final Color _cardColor = const Color(0xFF1E1E1E);
  final Color _primaryColor = const Color(0xFF4CAF50);
  final Color _textColor = Colors.white;
  final Color _subtitleColor = Colors.white70;

  @override
  void initState() {
    super.initState();
    _nameController.text = user?.displayName ?? '';
    _loadProfileImage();
  }

  Future<void> _loadProfileImage() async {
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .get();

      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        setState(() {
          _localImageBase64 = data['profileImageBase64'];
        });
      }
    } catch (e) {
      debugPrint('Error loading profile image: $e');
      // Silently fail for read operations
    }
  }

  Future<bool> _checkFirestoreAccess() async {
    try {
      await FirebaseFirestore.instance
          .collection('test')
          .doc('test')
          .set({'test': true}, SetOptions(merge: true));
      return true;
    } catch (e) {
      debugPrint('Firestore access denied: $e');
      return false;
    }
  }

  Future<void> _updateProfile() async {
    if (_nameController.text.trim().isEmpty) {
      _showSnackBar("Please enter a name", Colors.orange);
      return;
    }

    setState(() => _isUpdating = true);
    try {
      // Update in Firebase Auth (this should always work)
      await user?.updateDisplayName(_nameController.text.trim());
      await user?.reload();

      // Try to save to Firestore, but don't fail if it doesn't work
      final hasFirestoreAccess = await _checkFirestoreAccess();
      if (hasFirestoreAccess) {
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user!.uid)
              .set({
            'displayName': _nameController.text.trim(),
            'email': user!.email,
            'lastUpdated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } catch (e) {
          debugPrint('Firestore update failed, but Auth update succeeded: $e');
        }
      }

      _showSnackBar("✅ Profile updated successfully!", _primaryColor);
    } catch (e) {
      _showSnackBar("❌ Error updating profile: ${e.toString()}", Colors.red);
    }
    setState(() => _isUpdating = false);
  }

  Future<void> _uploadProfilePicture() async {
    final hasFirestoreAccess = await _checkFirestoreAccess();
    if (!hasFirestoreAccess) {
      _showSnackBar("❌ Cannot save profile picture. Please check Firestore rules.", Colors.red);
      return;
    }

    final ImagePicker picker = ImagePicker();
    final XFile? pickedImage = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 250,
      maxHeight: 250,
      imageQuality: 60,
    );

    if (pickedImage != null) {
      setState(() => _isPicLoading = true);

      try {
        final File imageFile = File(pickedImage.path);
        final List<int> imageBytes = await imageFile.readAsBytes();
        final String base64Image = base64Encode(imageBytes);

        if (base64Image.length > 1000000) {
          _showSnackBar("❌ Image too large. Please choose a smaller image.", Colors.red);
          return;
        }

        await FirebaseFirestore.instance
            .collection('users')
            .doc(user!.uid)
            .set({
          'profileImageBase64': base64Image,
          'lastUpdated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        setState(() {
          _localImageBase64 = base64Image;
        });

        _showSnackBar("✅ Profile picture saved!", _primaryColor);
      } catch (e) {
        _showSnackBar("❌ Error saving picture: ${e.toString()}", Colors.red);
      } finally {
        setState(() => _isPicLoading = false);
      }
    }
  }

  Future<void> _removeProfilePicture() async {
    final hasFirestoreAccess = await _checkFirestoreAccess();
    if (!hasFirestoreAccess) {
      _showSnackBar("❌ Cannot remove profile picture. Please check Firestore rules.", Colors.red);
      return;
    }

    setState(() => _isPicLoading = true);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .set({
        'profileImageBase64': FieldValue.delete(),
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      setState(() {
        _localImageBase64 = null;
      });

      _showSnackBar("✅ Profile picture removed!", _primaryColor);
    } catch (e) {
      _showSnackBar("❌ Error removing picture: ${e.toString()}", Colors.red);
    } finally {
      setState(() => _isPicLoading = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ... (rest of the build methods remain the same as previous version)
  Widget _buildProfileImage() {
    if (_isPicLoading) {
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.grey[900],
        ),
        child: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
          ),
        ),
      );
    }

    if (_localImageBase64 != null) {
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: _primaryColor.withOpacity(0.5),
            width: 3,
          ),
        ),
        child: ClipOval(
          child: Image.memory(
            base64Decode(_localImageBase64!),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return _buildDefaultProfileIcon();
            },
          ),
        ),
      );
    }

    if (user?.photoURL != null && user!.photoURL!.isNotEmpty) {
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: _primaryColor.withOpacity(0.5),
            width: 3,
          ),
        ),
        child: ClipOval(
          child: Image.network(
            user!.photoURL!,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return _buildDefaultProfileIcon();
            },
          ),
        ),
      );
    }

    return _buildDefaultProfileIcon();
  }

  Widget _buildDefaultProfileIcon() {
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _primaryColor.withOpacity(0.3),
            Colors.teal.withOpacity(0.3),
          ],
        ),
        border: Border.all(
          color: _primaryColor.withOpacity(0.5),
          width: 3,
        ),
      ),
      child: Icon(
        Icons.person,
        size: 50,
        color: _subtitleColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: Text(
          "Profile",
          style: TextStyle(
            color: _textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: _cardColor,
        elevation: 2,
        centerTitle: true,
        iconTheme: IconThemeData(color: _textColor),
        actions: [
          IconButton(
            icon: Icon(
              widget.isDarkMode ? Icons.light_mode : Icons.dark_mode,
              color: _textColor,
            ),
            onPressed: widget.toggleDarkMode,
            tooltip: 'Toggle Theme',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Profile Picture Section
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      _buildProfileImage(),
                      if (!_isPicLoading)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: _uploadProfilePicture,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: _primaryColor,
                                shape: BoxShape.circle,
                                border: Border.all(color: _cardColor, width: 2),
                              ),
                              child: Icon(
                                Icons.camera_alt,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 15),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _isPicLoading ? null : _uploadProfilePicture,
                        icon: const Icon(Icons.photo_library, size: 18),
                        label: const Text("Change Photo"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        ),
                      ),
                      if (_localImageBase64 != null || (user?.photoURL != null && user!.photoURL!.isNotEmpty)) ...[
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: _isPicLoading ? null : _removeProfilePicture,
                          icon: const Icon(Icons.delete, size: 18),
                          label: const Text("Remove"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 10),
                  Text(
                    _localImageBase64 != null
                        ? "Photo stored in Firestore"
                        : "Choose a profile picture",
                    style: TextStyle(
                      fontSize: 12,
                      color: _subtitleColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),

            // Profile Information Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Profile Information",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _textColor,
                    ),
                  ),
                  const SizedBox(height: 20),

                  TextField(
                    controller: _nameController,
                    style: TextStyle(color: _textColor),
                    decoration: InputDecoration(
                      labelText: "Display Name",
                      labelStyle: TextStyle(color: _subtitleColor),
                      prefixIcon: Icon(Icons.person, color: _primaryColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _subtitleColor.withOpacity(0.3)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _subtitleColor.withOpacity(0.3)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _primaryColor),
                      ),
                      filled: true,
                      fillColor: Colors.grey[900]!.withOpacity(0.5),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[900]!.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _subtitleColor.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.email, color: _primaryColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Email",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _subtitleColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.email ?? "No email found",
                                style: TextStyle(
                                  fontSize: 16,
                                  color: _textColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isUpdating ? null : _updateProfile,
                      icon: _isUpdating
                          ? SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Icon(Icons.save),
                      label: Text(
                        _isUpdating ? "Updating..." : "Save Changes",
                        style: const TextStyle(fontSize: 16),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                        shadowColor: Colors.black.withOpacity(0.3),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            // Account Actions Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Account Actions",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _textColor,
                    ),
                  ),
                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final shouldLogout = await showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            backgroundColor: _cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            title: Text(
                              "Logout",
                              style: TextStyle(
                                color: _textColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            content: Text(
                              "Are you sure you want to logout?",
                              style: TextStyle(color: _subtitleColor),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: Text(
                                  "Cancel",
                                  style: TextStyle(color: _subtitleColor),
                                ),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(context, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text("Logout"),
                              ),
                            ],
                          ),
                        );

                        if (shouldLogout == true) {
                          await FirebaseAuth.instance.signOut();
                          Navigator.pushReplacementNamed(context, '/');
                        }
                      },
                      icon: const Icon(Icons.logout),
                      label: const Text("Logout"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.withOpacity(0.9),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                        shadowColor: Colors.black.withOpacity(0.3),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}