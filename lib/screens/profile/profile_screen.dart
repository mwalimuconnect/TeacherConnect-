import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:teacherconnect/utils/constants.dart';
import 'package:teacherconnect/utils/kenya_data.dart';

// ==========================================
// PROFILE SCREEN WITH DROPDOWN SELECTORS & ADMIN PERMISSION GATING
// ==========================================
class ProfileScreen extends StatefulWidget {
  final String userId;

  const ProfileScreen({Key? key, required this.userId}) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  // Cloudinary Configuration
  final String _cloudinaryCloudName = kCloudinaryCloudName;
  final String _cloudinaryUploadPreset = kCloudinaryUploadPreset;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;

  // Identity Permission State (Controls both National ID and TSC Number fields)
  bool _canEditTsc = false;

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _schoolController = TextEditingController();
  final TextEditingController _tscNumberController = TextEditingController();
  final TextEditingController _nationalIdController = TextEditingController();

  // Dropdown Selection States
  String? _selectedSubject;
  String? _selectedCounty;
  String? _selectedSubCounty;

  List<String> _subjects = List<String>.from(kSubjectCombinations);

  final Map<String, List<String>> _countySubCountyData = kCountySubCounties;

  String _role = '';
  String _profilePhotoUrl = '';

  @override
  void initState() {
    super.initState();
    _fetchUserProfile();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _schoolController.dispose();
    _tscNumberController.dispose();
    _nationalIdController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserProfile() async {
    try {
      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/auth/profile?userId=${widget.userId}'),
        headers: {'Content-Type': 'application/json'},
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        final user = data['user'];
        setState(() {
          _fullNameController.text = user['fullName'] ?? user['name'] ?? '';
          _phoneController.text = user['phone'] ?? user['phoneNumber'] ?? '';
          _schoolController.text = user['currentSchool'] ?? user['schoolName'] ?? '';
          
          // Robust boolean parsing for identity edit permission flag
          final rawCanEdit = user['canEditTsc'];
          _canEditTsc = rawCanEdit == true || rawCanEdit.toString().toLowerCase() == 'true' || rawCanEdit == 1 || rawCanEdit == '1';
          
          // Safe County and Sub-County dropdown value matching
          final fetchedCounty = user['county'] ?? user['currentCounty'];
          if (fetchedCounty != null && _countySubCountyData.containsKey(fetchedCounty)) {
            _selectedCounty = fetchedCounty;
          }
          
          final fetchedSubCounty = user['subCounty'];
          if (_selectedCounty != null && (_countySubCountyData[_selectedCounty!]?.contains(fetchedSubCounty) ?? false)) {
            _selectedSubCounty = fetchedSubCounty;
          }

          // Safe Subject dropdown value matching
          final fetchedSubject = user['subjectCombination'] ?? user['subjects'] ?? user['subject'];
          if (fetchedSubject != null && _subjects.contains(fetchedSubject)) {
            _selectedSubject = fetchedSubject;
          } else if (fetchedSubject != null && fetchedSubject.toString().isNotEmpty) {
            _subjects.add(fetchedSubject);
            _selectedSubject = fetchedSubject;
          } else {
            _selectedSubject = _subjects.first;
          }

          _tscNumberController.text = user['tscNumber'] ?? '';
          _nationalIdController.text = user['nationalId'] ?? user['nationalID'] ?? '';

          _role = user['role'] ?? 'Member Teacher';
          _profilePhotoUrl = user['profilePhotoUrl'] ?? user['profilePhoto'] ?? '';
          _isLoading = false;
        });
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to load profile'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error connecting to server: $e'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _isLoading = false);
    }
  }

  /// Direct Image Upload to Cloudinary & Backend Save
  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (pickedFile == null) return;

    setState(() => _isUploadingPhoto = true);

    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$_cloudinaryCloudName/image/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = _cloudinaryUploadPreset
        ..files.add(await http.MultipartFile.fromPath('file', pickedFile.path));

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      final responseData = jsonDecode(response.body);

      if (response.statusCode != 200) {
        throw Exception(responseData['error']?['message'] ?? 'Cloudinary upload failed');
      }

      final String downloadUrl = responseData['secure_url'];

      final backendResponse = await http.put(
        Uri.parse('$kApiBaseUrl/api/auth/update-photo/${widget.userId}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'profilePhoto': downloadUrl, 'profilePhotoUrl': downloadUrl}),
      );

      if (backendResponse.statusCode == 200 || backendResponse.statusCode == 201) {
        setState(() {
          _profilePhotoUrl = downloadUrl;
        });

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('savedPhotoUrl', _profilePhotoUrl);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile photo updated successfully!'),
            backgroundColor: Color(0xFF00897B),
          ),
        );
      } else {
        throw Exception('Failed to update user profile photo');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading photo: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
      }
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final response = await http.put(
        Uri.parse('$kApiBaseUrl/api/auth/profile'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': widget.userId,
          'fullName': _fullNameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'currentSchool': _schoolController.text.trim(),
          'county': _selectedCounty ?? '',
          'subCounty': _selectedSubCounty ?? '',
          'subjectCombination': _selectedSubject ?? '',
          'subjects': _selectedSubject ?? '',
          'subject': _selectedSubject ?? '',
          'tscNumber': _tscNumberController.text.trim(),
          'nationalId': _nationalIdController.text.trim(),
          'profilePhotoUrl': _profilePhotoUrl,
          'profilePhoto': _profilePhotoUrl,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Color(0xFF00897B),
          ),
        );

        // If the backend automatically re-locks after saving, update local state
        setState(() {
          if (data['user'] != null && data['user']['canEditTsc'] == false) {
            _canEditTsc = false;
          }
        });

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('savedName', _fullNameController.text.trim());
        await prefs.setString('savedPhone', _phoneController.text.trim());
        await prefs.setString('savedPhotoUrl', _profilePhotoUrl);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to update profile'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving profile: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Member Profile'),
        backgroundColor: const Color(0xFF00897B),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF00897B)))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Avatar & Photo Upload Stack
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 50,
                            backgroundColor: const Color(0xFF00897B).withOpacity(0.1),
                            backgroundImage: (_profilePhotoUrl.isNotEmpty)
                                ? NetworkImage(_profilePhotoUrl) as ImageProvider
                                : null,
                            child: _profilePhotoUrl.isEmpty && !_isUploadingPhoto
                                ? const Icon(Icons.person, size: 50, color: Color(0xFF00897B))
                                : null,
                          ),
                          if (_isUploadingPhoto)
                            const Positioned.fill(
                              child: CircleAvatar(
                                radius: 50,
                                backgroundColor: Colors.black45,
                                child: CircularProgressIndicator(color: Colors.white),
                              ),
                            ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: const Color(0xFF00897B),
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                                onPressed: _isUploadingPhoto ? null : _pickAndUploadImage,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _role,
                        style: const TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 24),

                      // Dynamic Status Notice Banner
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _canEditTsc ? Colors.green.shade50 : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _canEditTsc ? Colors.green.shade200 : Colors.amber.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _canEditTsc ? Icons.lock_open : Icons.info_outline,
                              color: _canEditTsc ? Colors.green : Colors.amber,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _canEditTsc
                                    ? 'Identity edit permission is currently UNLOCKED. You can update your National ID and TSC Number below.'
                                    : 'National ID and TSC numbers are currently locked. Request permission from an Admin to edit them.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.black87,
                                  fontWeight: _canEditTsc ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // National ID Field (Gated by _canEditTsc)
                      TextFormField(
                        controller: _nationalIdController,
                        enabled: _canEditTsc,
                        decoration: InputDecoration(
                          labelText: 'National ID / Passport Number',
                          prefixIcon: const Icon(Icons.badge, color: Colors.grey),
                          suffixIcon: Icon(
                            _canEditTsc ? Icons.lock_open : Icons.lock,
                            color: _canEditTsc ? Colors.green : Colors.grey,
                            size: 18,
                          ),
                          filled: true,
                          fillColor: _canEditTsc ? Colors.white : Colors.grey.shade100,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (val) {
                          if (_canEditTsc && (val == null || val.trim().isEmpty)) {
                            return 'Please enter your National ID';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // TSC Number Field (Gated by _canEditTsc)
                      TextFormField(
                        controller: _tscNumberController,
                        enabled: _canEditTsc,
                        decoration: InputDecoration(
                          labelText: 'TSC Number',
                          prefixIcon: const Icon(Icons.card_membership, color: Colors.grey),
                          suffixIcon: Icon(
                            _canEditTsc ? Icons.lock_open : Icons.lock,
                            color: _canEditTsc ? Colors.green : Colors.grey,
                            size: 18,
                          ),
                          filled: true,
                          fillColor: _canEditTsc ? Colors.white : Colors.grey.shade100,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (val) {
                          if (_canEditTsc && (val == null || val.trim().isEmpty)) {
                            return 'Please enter your TSC Number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 10),

                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Editable Information',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00897B)),
                        ),
                      ),
                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _fullNameController,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person),
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Please enter your full name' : null,
                      ),
                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone),
                          border: OutlineInputBorder(),
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Please enter your phone number' : null,
                      ),
                      const SizedBox(height: 14),

                      // Dropdown for Subject Combination
                      DropdownButtonFormField<String>(
                        value: _subjects.contains(_selectedSubject) ? _selectedSubject : null,
                        isExpanded: true,
                        menuMaxHeight: 380,
                        decoration: const InputDecoration(
                          labelText: 'Subject Combination',
                          prefixIcon: Icon(Icons.menu_book),
                          border: OutlineInputBorder(),
                        ),
                        items: _subjects.map((sub) {
                          return DropdownMenuItem(
                            value: sub,
                            child: Text(sub, overflow: TextOverflow.ellipsis),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() {
                            _selectedSubject = val;
                          });
                        },
                        validator: (val) => val == null || val.isEmpty ? 'Please select your subject combination' : null,
                      ),
                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _schoolController,
                        decoration: const InputDecoration(
                          labelText: 'Current School Name',
                          prefixIcon: Icon(Icons.domain),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Dropdowns for County and Sub-County Side-by-Side
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              decoration: const InputDecoration(
                                labelText: 'County',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                              ),
                              isExpanded: true,
                              value: _selectedCounty,
                              hint: const Text('County', overflow: TextOverflow.ellipsis),
                              items: _countySubCountyData.keys.map((String county) {
                                return DropdownMenuItem<String>(
                                  value: county,
                                  child: Text(county, overflow: TextOverflow.ellipsis),
                                );
                              }).toList(),
                              onChanged: (String? newValue) {
                                setState(() {
                                  _selectedCounty = newValue;
                                  _selectedSubCounty = null; // Reset sub-county when county changes
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              decoration: const InputDecoration(
                                labelText: 'Sub-County',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                              ),
                              isExpanded: true,
                              value: _selectedSubCounty,
                              hint: Text(
                                _selectedCounty == null ? 'Select County' : 'Sub-County',
                                overflow: TextOverflow.ellipsis,
                              ),
                              disabledHint: const Text('Select County', overflow: TextOverflow.ellipsis),
                              items: (_selectedCounty == null
                                      ? <String>[]
                                      : _countySubCountyData[_selectedCounty] ?? [])
                                  .map((String subCounty) {
                                return DropdownMenuItem<String>(
                                  value: subCounty,
                                  child: Text(subCounty, overflow: TextOverflow.ellipsis),
                                );
                              }).toList(),
                              onChanged: _selectedCounty == null
                                  ? null
                                  : (String? newValue) {
                                      setState(() {
                                        _selectedSubCounty = newValue;
                                      });
                                    },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),

                      ElevatedButton(
                        onPressed: _isSaving ? null : _updateProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00897B),
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text(
                                'Save Changes',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}                                                            
