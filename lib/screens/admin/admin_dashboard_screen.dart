import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:teacherconnect/screens/admin/admin_member_identity_management_screen.dart';
import 'package:teacherconnect/screens/admin/admin_support_tickets_tab.dart';
import 'package:teacherconnect/screens/admin/manage_listings_screen.dart';
import 'package:teacherconnect/screens/admin/payment_history_screen.dart';
import 'package:teacherconnect/screens/admin/pending_approvals_screen.dart';
import 'package:teacherconnect/screens/admin/total_members_screen.dart';
import 'package:teacherconnect/screens/auth/auth_screen.dart';
import 'package:teacherconnect/screens/profile/profile_screen.dart';
import 'package:teacherconnect/screens/resources/teacher_resources_tab.dart';
import 'package:teacherconnect/screens/teacher/teacher_portal_screen.dart';
import 'package:teacherconnect/services/app_update_service.dart';
import 'package:teacherconnect/utils/constants.dart';
import 'package:teacherconnect/widgets/dynamic_post_listing_modal.dart';

                                                                                                                                                                                                                                                                                                                                                                                                                                    
// ==========================================
// 3. ADMIN DASHBOARD MODULE
// ==========================================
class AdminDashboardScreen extends StatefulWidget {
  final String userId;
  final String adminName;
  final String adminPhone;
  final String? adminPhotoUrl;

  const AdminDashboardScreen({
    Key? key,
    required this.userId,
    required this.adminName,
    this.adminPhone = '',
    this.adminPhotoUrl,
  }) : super(key: key);

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _isLoading = false;
  String? _errorMessage;

  final Map<String, dynamic> _stats = {
    'totalListings': 0,
    'pendingApprovals': 0,
    'paymentsReceived': 0,
    'totalMembers': 0,
    'totalSupportTickets': 0,
    'totalResources': 0,
  };

  @override
  void initState() {
    super.initState();
    _fetchDashboardStats();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkForAppUpdate(context);
    });
  }

  Future<void> _fetchDashboardStats() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/admin/stats'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _stats['totalListings'] = data['totalListings'] ?? 0;
            _stats['pendingApprovals'] = data['pendingApprovals'] ?? 0;
            _stats['paymentsReceived'] = data['paymentsReceived'] ?? 0;
            _stats['totalMembers'] = data['totalMembers'] ?? 0;
            _stats['totalSupportTickets'] = data['totalSupportTickets'] ?? 0;
          });
        }
        _fetchResourceCount();
      } else {
        if (mounted) {
          setState(() {
            _errorMessage = 'Failed to load stats (${response.statusCode})';
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching admin stats: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Network error. Please try again.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Counts shared teacher resources (uses the same endpoint as the Resources tab)
  Future<void> _fetchResourceCount() async {
    try {
      final response = await http
          .get(Uri.parse('$kApiBaseUrl/api/resources'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;

      final data = jsonDecode(response.body);
      final List<dynamic> items =
          data is List ? data : ((data['resources'] as List<dynamic>?) ?? []);

      if (mounted) {
        setState(() => _stats['totalResources'] = items.length);
      }
    } catch (e) {
      debugPrint('Error fetching resource count: $e');
    }
  }

  // Admin posts a listing for a registered member (matched by phone number)
  void _showAdminPostForMember() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DynamicPostListingModal(
        userId: widget.userId,
        userName: '',
        userPhone: '',
        forMember: true,
      ),
    ).then((posted) {
      if (posted == true) _fetchDashboardStats();
    });
  }

  void _showPostAnnouncementDialog(BuildContext context) {
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New Broadcast Notice'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Notice Title',
                  hintText: 'e.g., TSC Mutual Swap Updates',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: messageController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Message Content',
                  hintText: 'Type announcement details here...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
              ),
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (titleController.text.trim().isEmpty ||
                          messageController.text.trim().isEmpty) {
                        return;
                      }

                      setDialogState(() => isSubmitting = true);

                      try {
                        final prefs = await SharedPreferences.getInstance();
                        final token = prefs.getString('auth_token') ?? '';

                        final response = await http.post(
                          Uri.parse('$kApiBaseUrl/api/admin/announcement'),
                          headers: {
                            'Content-Type': 'application/json',
                            if (token.isNotEmpty) 'Authorization': 'Bearer $token',
                          },
                          body: jsonEncode({
                            'title': titleController.text.trim(),
                            'message': messageController.text.trim(),
                            'authorName': widget.adminName,
                          }),
                        );

                        if (response.statusCode == 200 || response.statusCode == 201) {
                          Navigator.pop(dialogContext);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Announcement broadcast live!'),
                              backgroundColor: Colors.teal,
                            ),
                          );
                        } else {
                          setDialogState(() => isSubmitting = false);
                        }
                      } catch (e) {
                        setDialogState(() => isSubmitting = false);
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Publish Notice', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Confirm Logout'),
          content: const Text(
            'Are you sure you want to log out of your account?',
          ),
          actions: [
            TextButton(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text(
                'Log Out',
                style: TextStyle(color: Colors.white),
              ),
              onPressed: () async {
                Navigator.of(dialogContext).pop();

                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('isLoggedIn', false);

                if (!mounted) return;

                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AuthScreen(),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: color.withOpacity(0.9),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(icon, color: color, size: 22),
              ],
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: color.withOpacity(0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildActionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: onTap,
    );
  }

  Widget _buildSectionHeading(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8, left: 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: Colors.teal.shade800,
        ),
      ),
    );
  }

  // Opens the listings manager, optionally filtered to one category
  void _openListings([String? categoryType]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ManageListingsScreen(categoryType: categoryType),
      ),
    ).then((_) => _fetchDashboardStats());
  }

  @override
  Widget build(BuildContext context) {
    final String displayName =
        widget.adminName.isNotEmpty ? widget.adminName : 'Samuel Oino';

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: Colors.teal,
        elevation: 0,
        actions: [
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfileScreen(userId: widget.userId),
                ),
              ).then((_) => _fetchDashboardStats());
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
              child: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.white24,
                backgroundImage: (widget.adminPhotoUrl != null && widget.adminPhotoUrl!.isNotEmpty)
                    ? NetworkImage(widget.adminPhotoUrl!)
                    : null,
                child: (widget.adminPhotoUrl == null || widget.adminPhotoUrl!.isEmpty)
                    ? const Icon(Icons.person, size: 18, color: Colors.white)
                    : null,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.switch_account, color: Colors.white),
            tooltip: 'Switch to User Mode',
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => TeacherPortalScreen(
                    userId: widget.userId,
                    userName: displayName,
                    userRole: 'Administrator',
                    userPhone: widget.adminPhone,
                    userPhotoUrl: widget.adminPhotoUrl,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            tooltip: 'Log Out',
            onPressed: () => _confirmLogout(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchDashboardStats,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- ADMIN PROFILE CARD ---
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: Colors.teal.shade100,
                        backgroundImage: (widget.adminPhotoUrl != null && widget.adminPhotoUrl!.isNotEmpty)
                            ? NetworkImage(widget.adminPhotoUrl!)
                            : null,
                        child: (widget.adminPhotoUrl == null || widget.adminPhotoUrl!.isEmpty)
                            ? const Icon(
                                Icons.admin_panel_settings,
                                size: 32,
                                color: Colors.teal,
                              )
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Role: Administrator',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (widget.adminPhone.isNotEmpty)
                              Text(
                                widget.adminPhone,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.teal),
                        tooltip: 'Edit Profile',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ProfileScreen(userId: widget.userId),
                            ),
                          ).then((_) => _fetchDashboardStats());
                        },
                      ),
                    ],
                  ),
                ),
              ),
                const SizedBox(height: 24),

              // --- SYSTEM OVERVIEW ---
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'System Overview',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20, color: Colors.teal),
                    onPressed: _fetchDashboardStats,
                    tooltip: 'Refresh Stats',
                  ),
                ],
              ),
              const Text(
                'Tap a card to open it',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 8),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 24.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (_errorMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _errorMessage!,
                        style: TextStyle(color: Colors.red.shade800),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        onPressed: _fetchDashboardStats,
                        icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
                        label: const Text('Retry', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                )
              else
                GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.9,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildStatCard(
                      title: 'Total Listings',
                      value: '${_stats['totalListings']}',
                      icon: Icons.list_alt,
                      color: Colors.blue,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ManageListingsScreen(),
                          ),
                        ).then((_) => _fetchDashboardStats());
                      },
                    ),
                    _buildStatCard(
                      title: 'Total Members',
                      value: '${_stats['totalMembers']}',
                      icon: Icons.people,
                      color: Colors.teal,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const TotalMembersScreen(),
                          ),
                        ).then((_) => _fetchDashboardStats());
                      },
                    ),
                    _buildStatCard(
                      title: 'Payments Received',
                      value: 'KSh ${_stats['paymentsReceived']}',
                      icon: Icons.payments,
                      color: Colors.green,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PaymentHistoryScreen(
                              userPhoneNumber: widget.adminPhone,
                            ),
                          ),
                         ).then((_) => _fetchDashboardStats());
                      },
                    ),
                    _buildStatCard(
                      title: 'Pending Approvals',
                      value: '${_stats['pendingApprovals']}',
                      icon: Icons.pending_actions,
                      color: Colors.orange,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PendingApprovalsScreen(),
                          ),
                        ).then((_) => _fetchDashboardStats());
                      },
                    ),
                    _buildStatCard(
                      title: 'Support Tickets',
                      value: '${_stats['totalSupportTickets']}',
                      icon: Icons.support_agent,
                      color: Colors.purple,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => Scaffold(
                              appBar: AppBar(
                                title: const Text('Support Tickets'),
                                backgroundColor: Colors.teal,
                              ),
                              body: const AdminSupportTicketsTab(),
                            ),
                          ),
                        ).then((_) => _fetchDashboardStats());
                      },
                    ),
                    _buildStatCard(
                      title: 'Resources',
                      value: '${_stats['totalResources']}',
                      icon: Icons.folder_copy,
                      color: Colors.indigo,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TeacherResourcesTab(
                              userRole: 'Administrator',
                              userData: {'userId': widget.userId},
                            ),
                          ),
                        ).then((_) => _fetchDashboardStats());
                      },
                    ),
                  ],
                ),
              const SizedBox(height: 24),

              // --- ADMIN ACTIONS (grouped) ---
              const Text(
                'Admin Actions',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),

              // Listings
              _buildSectionHeading('Listings & Members'),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildActionTile(
                      icon: Icons.dashboard,
                      title: 'Manage All Listings',
                      onTap: () => _openListings(),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.swap_horiz, size: 18, color: Colors.teal),
                              label: const Text('TSC Swaps'),
                              onPressed: () => _openListings('TSC Swap'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.work, size: 18, color: Colors.teal),
                              label: const Text('BOM Vacancies'),
                              onPressed: () => _openListings('BOM Vacancy'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.person_search, size: 18, color: Colors.teal),
                              label: const Text('Job Seekers'),
                              onPressed: () => _openListings('Seeking BOM Job'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.person_add_alt_1, size: 18, color: Colors.teal),
                              label: const Text('Post for Member'),
                              onPressed: _showAdminPostForMember,
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.security, size: 18, color: Colors.teal),
                              label: const Text('Identity Rights'),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => AdminMemberIdentityManagementScreen(),
                                  ),
                                ).then((_) => _fetchDashboardStats());
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Messages
              _buildSectionHeading('Messages'),
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildActionTile(
                      icon: Icons.campaign,
                      title: 'Post Broadcast Announcement',
                      onTap: () => _showPostAnnouncementDialog(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
