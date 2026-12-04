import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:teacherconnect/screens/profile/profile_screen.dart';
import 'package:teacherconnect/utils/constants.dart';

// ==========================================
// ADMIN MEMBER IDENTITY & RIGHTS MANAGEMENT SCREEN (COMPLETE)
// ==========================================

class AdminMemberIdentityManagementScreen extends StatefulWidget {
  const AdminMemberIdentityManagementScreen({Key? key}) : super(key: key);

  @override
  State<AdminMemberIdentityManagementScreen> createState() => _AdminMemberIdentityManagementScreenState();
}

class _AdminMemberIdentityManagementScreenState extends State<AdminMemberIdentityManagementScreen> {
  bool _isLoading = true;
  List<dynamic> _members = [];
  List<dynamic> _filteredMembers = [];
  String? _errorMessage;
  
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchMembers();
    _searchController.addListener(_filterMembers);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchMembers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/admin/members'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        List<dynamic> membersList = data['members'] ?? [];

        // Sort members alphabetically by full name
        membersList.sort((a, b) {
          final nameA = (a['fullName'] ?? a['name'] ?? '').toString().toLowerCase();
          final nameB = (b['fullName'] ?? b['name'] ?? '').toString().toLowerCase();
          return nameA.compareTo(nameB);
        });

        setState(() {
          _members = membersList;
          _filteredMembers = membersList;
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = 'Failed to load members (${response.statusCode})';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error: $e';
        _isLoading = false;
      });
    }
  }

  void _filterMembers() {
    final query = _searchController.text.toLowerCase().trim();
    setState(() {
      _filteredMembers = _members.where((member) {
        final name = (member['fullName'] ?? member['name'] ?? '').toLowerCase();
        final tsc = (member['tscNumber'] ?? '').toLowerCase();
        final school = (member['currentSchool'] ?? member['school'] ?? '').toLowerCase();
        
        return name.contains(query) || tsc.contains(query) || school.contains(query);
      }).toList();
    });
  }

  // 1. Toggle Identity Edit Permission (`canEditTsc`)
  Future<void> _toggleIdentityEditPermission(String memberId, bool currentStatus, int index) async {
    final bool targetStatus = !currentStatus;

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final response = await http.put(
        Uri.parse('$kApiBaseUrl/api/admin/grant-identity-edit/$memberId'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'canEditTsc': targetStatus}),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        setState(() {
          final originalIndex = _members.indexWhere((m) => (m['id'] ?? m['_id']) == memberId);
          if (originalIndex != -1) {
            _members[originalIndex]['canEditTsc'] = targetStatus;
          }
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Identity edit permission updated'),
            backgroundColor: Colors.teal,
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to update permission'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating permission: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // 2. Toggle Resource Upload Permission (`canUploadResources`)
  Future<void> _toggleUploadPermission(String memberId, bool currentStatus, int index) async {
    final bool targetStatus = !currentStatus;

    final originalIndex = _members.indexWhere((m) => (m['id'] ?? m['_id']) == memberId);
    if (originalIndex != -1) {
      setState(() {
        _members[originalIndex]['canUploadResources'] = targetStatus;
      });
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final response = await http.put(
        Uri.parse('$kApiBaseUrl/api/admin/grant-upload-permission/$memberId'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'canUploadResources': targetStatus}),
      );

      if (response.statusCode != 200) {
        if (originalIndex != -1) {
          setState(() {
            _members[originalIndex]['canUploadResources'] = currentStatus;
          });
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to update upload rights on server'), backgroundColor: Colors.red),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(targetStatus ? 'Resource upload rights granted.' : 'Resource upload rights revoked.'),
            backgroundColor: Colors.teal,
          ),
        );
      }
    } catch (e) {
      if (originalIndex != -1) {
        setState(() {
          _members[originalIndex]['canUploadResources'] = currentStatus;
        });
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Network error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Identity & Rights'),
        backgroundColor: Colors.teal,
      ),
      body: _isLoading && _members.isEmpty
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : _errorMessage != null && _members.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _fetchMembers,
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                          child: const Text('Retry', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    // --- SEARCH BAR HEADER ---
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      color: Colors.white,
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by name, TSC, or school...',
                          prefixIcon: const Icon(Icons.search, color: Colors.teal),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, color: Colors.grey),
                                  onPressed: () {
                                    _searchController.clear();
                                    _filterMembers();
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Colors.teal, width: 2),
                          ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                        ),
                      ),
                    ),

                    // --- MEMBER LIST ---
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _fetchMembers,
                        color: Colors.teal,
                        child: _filteredMembers.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 200),
                                  Center(child: Text('No members found matching your search.', style: TextStyle(color: Colors.grey))),
                                ],
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                itemCount: _filteredMembers.length,
                                padding: const EdgeInsets.all(12),
                                itemBuilder: (context, index) {
                                  final member = _filteredMembers[index];
                                  final String memberId = member['id'] ?? member['_id'] ?? '';
                                  final String name = member['fullName'] ?? member['name'] ?? 'Unknown Teacher';
                                  final String tsc = member['tscNumber'] ?? 'N/A';
                                  final String idNo = member['nationalId'] ?? member['idNumber'] ?? 'N/A';
                                  final String school = member['currentSchool'] ?? member['school'] ?? 'No School';
                                  
                                  // Parse Edit TSC Rights
                                  final rawCanEdit = member['canEditTsc'];
                                  final bool canEdit = rawCanEdit == true || 
                                                       rawCanEdit.toString().toLowerCase() == 'true' || 
                                                       rawCanEdit == 1 || 
                                                       rawCanEdit == '1';

                                  // Parse Resource Upload Rights
                                  final bool canUpload = member['canUploadResources'] == true;

                                  return Card(
                                    elevation: 2,
                                    margin: const EdgeInsets.symmetric(vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    child: ExpansionTile(
                                      leading: CircleAvatar(
                                        backgroundColor: Colors.teal.shade100,
                                        child: Text(
                                          name.isNotEmpty ? name[0].toUpperCase() : 'T',
                                          style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      // --- TAPABLE NAME LINK ---
                                      title: InkWell(
                                        onTap: () {
                                          if (memberId.isNotEmpty) {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) => ProfileScreen(userId: memberId),
                                              ),
                                            );
                                          }
                                        },
                                        child: Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.teal,
                                            decoration: TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                      subtitle: Text('TSC: $tsc | School: $school', overflow: TextOverflow.ellipsis),
                                      childrenPadding: const EdgeInsets.all(16.0),
                                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text('National ID: $idNo', style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w500)),
                                          ],
                                        ),
                                        const Divider(height: 20),

                                        // Identity Edit Permission (`canEditTsc`)
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text('Identity Edit Permission:', style: TextStyle(fontWeight: FontWeight.w500)),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: canEdit ? Colors.orange : Colors.teal,
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                              ),
                                              onPressed: () => _toggleIdentityEditPermission(memberId, canEdit, index),
                                              child: Text(
                                                canEdit ? 'Revoke Edit' : 'Grant Edit',
                                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),

                                        // Resource Upload Rights (`canUploadResources`)
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            const Text('Resource Upload Rights:', style: TextStyle(fontWeight: FontWeight.w500)),
                                            Switch(
                                              value: canUpload,
                                              activeColor: Colors.teal,
                                              onChanged: (bool value) {
                                                _toggleUploadPermission(memberId, canUpload, index);
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
