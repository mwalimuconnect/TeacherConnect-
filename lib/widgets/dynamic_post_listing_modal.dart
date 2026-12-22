import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:teacherconnect/utils/constants.dart';
import 'package:teacherconnect/utils/kenya_data.dart';

            
// ==========================================
// 4. FREE POSTING MODAL (UPDATED)
// ==========================================

class DynamicPostListingModal extends StatefulWidget {
  final String userName;
  final String userPhone;
  final String userId;

  /// Categories this user has already posted (e.g. 'TSC Swap').
  /// Used to stop a second listing in the same category.
  final List<String> existingCategories;

  /// True when an admin is posting on behalf of a registered member.
  /// The member's phone number is then required and used to find their account.
  final bool forMember;

  const DynamicPostListingModal({
    Key? key,
    required this.userName,
    required this.userPhone,
    required this.userId,
    this.existingCategories = const [],
    this.forMember = false,
  }) : super(key: key);

  @override
  State<DynamicPostListingModal> createState() =>
      _DynamicPostListingModalState();
}

class _DynamicPostListingModalState extends State<DynamicPostListingModal> {
  String selectedType = 'TSC Swap';
  String? selectedSubject;
  bool isSubmitting = false;

  // Dynamic Subjects List & Loading state
  List<String> _subjects = [];
  bool _isLoadingSubjects = true;

  String? _selectedCounty;
  String? _selectedSubCounty;
  String? _selectedTargetCounty;
  String? _selectedTargetSubCounty;

  late TextEditingController _nameController;
  late TextEditingController _schoolController;
  late TextEditingController _tscController;
  late TextEditingController _phoneController;
  late TextEditingController _salaryController;
    final Map<String, List<String>> _countySubCountyData = kCountySubCounties;          
  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
        text: widget.forMember ? '' : widget.userName);
    _schoolController = TextEditingController();
    _tscController = TextEditingController();
    _phoneController = TextEditingController(
        text: widget.forMember ? '' : widget.userPhone);
    _salaryController = TextEditingController();
    _fetchDynamicSubjects();
  }

  Future<void> _fetchDynamicSubjects() async {
    try {
      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/subjects'),
      );

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        final List<dynamic> data = jsonResponse['data'];
        if (mounted && data != null && data.isNotEmpty) {
          setState(() {
            _subjects = List<String>.from(data);
            selectedSubject = _subjects.first;
            _isLoadingSubjects = false;
          });
          return;
        }
      }
      _loadFallbackSubjects();
    } catch (e) {
      _loadFallbackSubjects();
    }
  }

  void _loadFallbackSubjects() {
    if (mounted) {
      setState(() {
        _subjects = List<String>.from(kSubjectCombinations);
        selectedSubject = _subjects.first;
        _isLoadingSubjects = false;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _schoolController.dispose();
    _tscController.dispose();
    _phoneController.dispose();
    _salaryController.dispose();
    super.dispose();
  }

  // Normalises 'TSC Swap', 'BOM Vacancy', 'Seeking BOM Job' (and old variants)
  String _categoryKey(String category) {
    final c = category.toLowerCase();
    if (c.contains('seeking') || c.contains('seeker')) return 'seeking';
    if (c.contains('vacancy') || c.contains('bom')) return 'vacancy';
    return 'swap';
  }

  Future<void> _handleSubmit() async {
    if (_nameController.text.trim().isEmpty ||
        _tscController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _selectedCounty == null ||
        _selectedSubCounty == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in all required fields (Name, TSC Number, Phone, County, Sub-County).'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (selectedType == 'TSC Swap' && _selectedTargetCounty == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a Target County for TSC Swap.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // One listing per person per category
    // Admin posts are checked by the server against the member's account
    final bool alreadyPosted = !widget.forMember && widget.existingCategories
        .any((c) => _categoryKey(c) == _categoryKey(selectedType));
    if (alreadyPosted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'You already have a $selectedType listing. Open "My Posts" to edit or delete it instead.',
          ),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }

    setState(() => isSubmitting = true);

    String targetCountyText = _selectedTargetCounty ?? '';
    if (_selectedTargetSubCounty != null && _selectedTargetSubCounty!.isNotEmpty) {
      targetCountyText += ' (${_selectedTargetSubCounty})';
    }

    final effectivePhone = _phoneController.text.trim().isNotEmpty 
        ? _phoneController.text.trim() 
        : widget.userPhone;

    try {
      // Login token proves to the server who is posting (needed for admin posts)
      final prefs = await SharedPreferences.getInstance();
      final String authToken = prefs.getString('authToken') ?? '';

      final response = await http.post(
        Uri.parse('$kApiBaseUrl/api/listings'),
        headers: {
          'Content-Type': 'application/json',
          if (authToken.isNotEmpty) 'Authorization': 'Bearer $authToken',
        },
        body: jsonEncode({
          'userId': widget.userId,
          'forMember': widget.forMember,
          'memberPhone': widget.forMember ? effectivePhone : null,
          'type': selectedType,
          'category': selectedType,
          'listingCategory': selectedType,
          'teacherName': _nameController.text.trim(),
          'fullName': _nameController.text.trim(),
          'name': _nameController.text.trim(),
          'subject': selectedSubject,
          'subjects': selectedSubject,
          'subjectCombination': selectedSubject,
          'currentCounty': '${_selectedCounty ?? ''} (${_selectedSubCounty ?? ''})',
          'county': _selectedCounty ?? '',
          'subCounty': _selectedSubCounty ?? '',
          'schoolName': _schoolController.text.trim(),
          'currentSchool': _schoolController.text.trim(),
          'tscNumber': _tscController.text.trim(),
          'targetCounty': targetCountyText,
          'desiredCounty': targetCountyText,
          'targetSubCounty': _selectedTargetSubCounty ?? '',
          'salary': _salaryController.text.trim(),
          'contactPhone': effectivePhone,
          'phone': effectivePhone,
          'phoneNumber': effectivePhone,
          'status': 'approved',
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Listing posted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else if (response.statusCode == 409) {
        String message = 'You already have a listing in this category.';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['message'] != null) {
            message = decoded['message'].toString();
          }
        } catch (_) {}
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: ${response.statusCode} - ${response.body}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Connection Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.forMember ? 'Post for a Member' : 'Post New Listing (Free)',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedType,
              decoration: const InputDecoration(
                labelText: 'Listing Category',
                border: OutlineInputBorder(),
              ),
              items: ['TSC Swap', 'BOM Vacancy', 'Seeking BOM Job'].map((type) {
                return DropdownMenuItem(value: type, child: Text(type));
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => selectedType = val);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Full Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            // ALWAYS VISIBLE TSC NUMBER FIELD
            TextField(
              controller: _tscController,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'TSC Number',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.badge),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: widget.forMember
                    ? 'Member phone (must be registered)'
                    : 'Phone Number',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _subjects.contains(selectedSubject) ? selectedSubject : null,
              isExpanded: true,
              menuMaxHeight: 380,
              decoration: const InputDecoration(
                labelText: 'Subject Combination',
                border: OutlineInputBorder(),
              ),
              items: _subjects.map((sub) {
                return DropdownMenuItem(
                  value: sub,
                  child: Text(sub, overflow: TextOverflow.ellipsis),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => selectedSubject = val);
                }
              },
            ),
            const SizedBox(height: 12),
            // ==========================================
            // CURRENT LOCATION (HORIZONTAL ROW)
            // ==========================================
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
                        _selectedSubCounty = null;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),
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
            const SizedBox(height: 12),
            TextField(
              controller: _schoolController,
              decoration: InputDecoration(
                labelText: selectedType == 'TSC Swap' 
                    ? 'Current School Name' 
                    : selectedType == 'Seeking BOM Job' 
                        ? 'Previous School / Qualifications' 
                        : 'School Name',
                border: const OutlineInputBorder(),
              ),
            ),

            if (selectedType == 'TSC Swap') ...[
              const SizedBox(height: 12),            
              // ==========================================
              // TARGET LOCATION (HORIZONTAL ROW)
              // ==========================================
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: const InputDecoration(
                        labelText: 'Target County',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                      ),
                      isExpanded: true,
                      value: _selectedTargetCounty,
                      hint: const Text('Target County', overflow: TextOverflow.ellipsis),
                      items: _countySubCountyData.keys.map((String county) {
                        return DropdownMenuItem<String>(
                          value: county,
                          child: Text(county, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        setState(() {
                          _selectedTargetCounty = newValue;
                          _selectedTargetSubCounty = null;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      decoration: const InputDecoration(
                        labelText: 'Target Sub-County',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                      ),
                      isExpanded: true,
                      value: _selectedTargetSubCounty,
                      hint: const Text('Optional/Any', overflow: TextOverflow.ellipsis),
                      items: _selectedTargetCounty == null
                          ? []
                          : (_countySubCountyData[_selectedTargetCounty] ?? [])
                              .map((String subCounty) {
                              return DropdownMenuItem<String>(
                                value: subCounty,
                                child: Text(subCounty, overflow: TextOverflow.ellipsis),
                              );
                            }).toList(),
                      onChanged: _selectedTargetCounty == null
                          ? null
                          : (String? newValue) {
                              setState(() {
                                _selectedTargetSubCounty = newValue;
                              });
                            },
                    ),
                  ),
                ],
              ),
            ], 

            if (selectedType == 'BOM Vacancy') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _salaryController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Monthly Salary (KSh)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF009688),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: isSubmitting ? null : _handleSubmit,
                child: isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'Submit Listing (Free)',
                        style: TextStyle(fontSize: 16, color: Colors.white),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}                        
