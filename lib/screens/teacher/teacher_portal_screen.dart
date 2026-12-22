import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:teacherconnect/models/listing_model.dart';
import 'package:teacherconnect/screens/admin/admin_dashboard_screen.dart';
import 'package:teacherconnect/screens/auth/auth_screen.dart';
import 'package:teacherconnect/screens/profile/profile_screen.dart';
import 'package:teacherconnect/screens/resources/teacher_resources_tab.dart';
import 'package:teacherconnect/screens/teacher/help_support_screen.dart';
import 'package:teacherconnect/services/app_update_service.dart';
import 'package:teacherconnect/utils/constants.dart';
import 'package:teacherconnect/widgets/dynamic_post_listing_modal.dart';
import 'package:teacherconnect/widgets/teacher_portal_tables.dart';

// =========================================================
// TEACHER PORTAL MAIN SCREEN (Streamlined Header + Ownership Check)
// =========================================================
class TeacherPortalScreen extends StatefulWidget {
  final String userId;
  final String userName;
  final String userRole;
  final String userPhone;
  final String? userPhotoUrl;

  const TeacherPortalScreen({
    Key? key,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.userPhone,
    this.userPhotoUrl,
  }) : super(key: key);

  @override
  State<TeacherPortalScreen> createState() => _TeacherPortalScreenState();
}

class _TeacherPortalScreenState extends State<TeacherPortalScreen> {
  bool get isAdmin {
    final role = widget.userRole.toLowerCase().trim();
    return role.contains('admin') || role.contains('administrator');
  }

  // Master lists for listings in each category
  List<ListingModel> tscSwaps = [];
  List<ListingModel> bomJobs = [];
  List<ListingModel> seekingBom = [];

  bool isLoading = true;
  String errorMessage = '';
  Map<String, dynamic>? activeAnnouncement;

  final String _baseUrl = kApiBaseUrl;

  @override
  void initState() {
    super.initState();
    _fetchListings();
    _fetchActiveAnnouncement();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkForAppUpdate(context);
    });
  }

  // Headers for requests to the server. The login token tells the server
  // who is making the request, so it can refuse changes to other people's listings.
  Future<Map<String, String>> _authHeaders({bool json = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('authToken') ?? '';
    return {
      if (json) 'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> _fetchListings() async {
    if (!mounted) return;
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final url = Uri.parse('$_baseUrl/api/listings?limit=500');
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> rawData = [];

        if (decoded is List) {
          rawData = decoded;
        } else if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
          rawData = decoded['data'] as List<dynamic>;
        }

        final List<ListingModel> allListings = rawData.map((item) {
          return ListingModel.fromJson(item as Map<String, dynamic>);
        }).toList();

        if (mounted) {
          setState(() {
            tscSwaps = allListings.where((item) {
              final cat = item.category.toLowerCase();
              return cat.contains('swap') || cat.contains('tsc');
            }).toList();

            bomJobs = allListings.where((item) {
              final cat = item.category.toLowerCase();
              return (cat.contains('vacancy') || cat.contains('bom')) &&
                  !cat.contains('seeking');
            }).toList();

            seekingBom = allListings.where((item) {
              final cat = item.category.toLowerCase();
              return cat.contains('seeking') || cat.contains('seeker');
            }).toList();

            isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            errorMessage = 'Failed to load listings (${response.statusCode})';
            isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching portal listings: $e');
      if (mounted) {
        setState(() {
          errorMessage = 'Network error fetching listings.';
          isLoading = false;
        });
      }
    }
  }

  void _showMyListingsBottomSheet(BuildContext context) {
    // Filter listings matching the current teacher's phone number or name
    final userPosts = [
      ...tscSwaps,
      ...bomJobs,
      ...seekingBom,
    ].where((item) =>
      (item.contactPhone.isNotEmpty && item.contactPhone == widget.userPhone) ||
      (item.teacherName.isNotEmpty && item.teacherName.toLowerCase().trim() == widget.userName.toLowerCase().trim()) ||
      (item.userId != null && item.userId == widget.userId)
    ).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'My Active Posts',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: userPosts.isEmpty
                    ? const Center(
                        child: Text(
                          'You have not posted any listings yet under this account.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : ListView.builder(
                        itemCount: userPosts.length,
                        itemBuilder: (context, index) {
                          final post = userPosts[index];
                          return Card(
                            elevation: 2,
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            child: ListTile(
                              title: Text(
                                post.category,
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF009688))
                              ),
                              subtitle: Text(
                                'Subjects: ${post.subject}\nCounty: ${post.currentCounty}',
                              ),
                              isThreeLine: true,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // Edit Button
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, color: Colors.teal),
                                    tooltip: 'Edit Post',
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _showEditPostDialog(context, post);
                                    },
                                  ),
                                  // Delete Button
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                                    tooltip: 'Remove Post',
                                    onPressed: () async {
                                      final confirm = await showDialog<bool>(
                                        context: context,
                                        builder: (dCtx) => AlertDialog(
                                          title: const Text('Delete Listing'),
                                          content: const Text('Are you sure you want to permanently delete this listing?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(dCtx, false),
                                              child: const Text('Cancel'),
                                            ),
                                            TextButton(
                                              onPressed: () => Navigator.pop(dCtx, true),
                                              child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );

                                      if (confirm == true) {
                                        try {
                                          final res = await http.delete(
                                            Uri.parse('$_baseUrl/api/listings/${post.id}?userId=${widget.userId}&isAdmin=$isAdmin'),
                                            headers: await _authHeaders(),
                                          );
                                          if (res.statusCode == 200 || res.statusCode == 204) {
                                            Navigator.pop(ctx);
                                            _fetchListings();
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Listing deleted successfully.')),
                                            );
                                          } else {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Failed to delete: ${res.body}'),
                                                backgroundColor: Colors.red,
                                              ),
                                            );
                                          }
                                        } catch (e) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Failed to delete: $e')),
                                          );
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEditPostDialog(BuildContext context, ListingModel post) {
    final TextEditingController nameController = TextEditingController(text: post.teacherName);
    final TextEditingController schoolController = TextEditingController(text: post.schoolName);
    final TextEditingController phoneController = TextEditingController(text: post.contactPhone);
    final TextEditingController tscController = TextEditingController(text: post.tscNumber);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Edit Listing',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Full Name', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tscController,
                  decoration: const InputDecoration(labelText: 'TSC Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneController,
                  decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: schoolController,
                  decoration: const InputDecoration(labelText: 'School / Qualifications', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
                    onPressed: () async {
                      try {
                        final response = await http.put(
                          Uri.parse('$_baseUrl/api/listings/${post.id}?userId=${widget.userId}&isAdmin=$isAdmin'),
                          headers: await _authHeaders(json: true),
                          body: jsonEncode({
                            'teacherName': nameController.text.trim(),
                            'tscNumber': tscController.text.trim(),
                            'contactPhone': phoneController.text.trim(),
                            'schoolName': schoolController.text.trim(),
                          }),
                        );

                        if (!ctx.mounted) return;

                        if (response.statusCode == 200) {
                          Navigator.pop(ctx);
                          _fetchListings();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Listing updated successfully!'), backgroundColor: Colors.green),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed to update: ${response.body}'), backgroundColor: Colors.red),
                          );
                        }
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
                        );
                      }
                    },
                    child: const Text('Save Changes', style: TextStyle(color: Colors.white, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _fetchActiveAnnouncement() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl/api/announcement/active'));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['announcement'] != null) {
          if (mounted) {
            setState(() {
              activeAnnouncement = decoded['announcement'];
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching announcement: $e');
    }
  }

  // Automatically unlocks if user is admin, paid, OR the original owner of the listing
  bool isListingUnlocked(ListingModel listing) {
    final bool isOwner = widget.userId.isNotEmpty && (
      (listing.userId != null && listing.userId == widget.userId) ||
      (listing.contactPhone.isNotEmpty && listing.contactPhone == widget.userPhone) ||
      (listing.teacherName.isNotEmpty && listing.teacherName.toLowerCase().trim() == widget.userName.toLowerCase().trim())
    );

    return isAdmin || listing.isPaid || isOwner;
  }

  String _getDisplayName(ListingModel listing) {
    if (isListingUnlocked(listing)) {
      return listing.teacherName.isNotEmpty ? listing.teacherName : 'N/A';
    }

    final String subjectText = listing.subject.isNotEmpty ? listing.subject : 'Subject Unspecified';
    final String catLower = listing.category.toLowerCase();

    if ((catLower.contains('vacancy') || catLower.contains('bom')) && !catLower.contains('seeking')) {
      return '$subjectText Vacancy';
    } else {
      return '$subjectText Teacher';
    }
  }

  void _showContactDetailsModal(BuildContext context, ListingModel listing) {
    final String currentLoc = listing.subCounty.isNotEmpty
        ? '${listing.currentCounty} (${listing.subCounty})'
        : (listing.currentCounty.isNotEmpty ? listing.currentCounty : 'N/A');

    final String targetLoc = listing.targetCounty.isNotEmpty
        ? (listing.targetSubCounty.isNotEmpty
            ? '${listing.targetCounty} (${listing.targetSubCounty})'
            : listing.targetCounty)
        : 'N/A';

    final String displayName = _getDisplayName(listing);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            top: 20,
            left: 20,
            right: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Contact Details',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Colors.teal,
                        ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 10),
              Text(
                'Listing Profile: $displayName',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isListingUnlocked(listing) ? Colors.black87 : Colors.teal.shade800,
                ),
              ),
              const SizedBox(height: 8),
                Text(
                'TSC Number: ${listing.tscNumber ?? "N/A"}',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                'Current School: ${listing.schoolName.isNotEmpty ? listing.schoolName : "N/A"}',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                'Current Location: $currentLoc',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                'Target Location: $targetLoc',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                'Subjects: ${listing.subject.isNotEmpty ? listing.subject : "N/A"}',
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                'Phone Number: ${listing.contactPhone}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.teal),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close', style: TextStyle(color: Colors.white, fontSize: 16)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showPaymentModal(BuildContext context, ListingModel listing) {
    if (isListingUnlocked(listing)) {
      _showContactDetailsModal(context, listing);
      return;
    }

    final TextEditingController phoneController =
        TextEditingController(text: widget.userPhone);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            top: 16,
            left: 16,
            right: 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Unlock Contact Details',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text('Pay KSh 100 to unlock details for ${_getDisplayName(listing)}:'),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number (e.g. 0712345678)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF009688),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  _triggerMpesaPayment(
                    context,
                    amount: 100,
                    phone: phoneController.text.trim(),
                  );
                },
                child: const Text(
                  'Pay via M-Pesa STK Push',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _triggerMpesaPayment(
    BuildContext context, {
    required double amount,
    required String phone,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/mpesa/stkpush'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phoneNumber': phone,
          'amount': amount,
        }),
      );

      if (!context.mounted) return false;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('M-Pesa prompt sent! Check your phone to enter PIN.'),
            backgroundColor: Colors.green,
          ),
        );
        return true;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment Request Failed: ${response.body}'),
            backgroundColor: Colors.red,
          ),
        );
        return false;
      }
    } catch (e) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error connecting to server: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
  }

  void _showPostDialog(BuildContext context) async {
    // Categories this user has already posted (one listing per category)
    final myCategories = [...tscSwaps, ...bomJobs, ...seekingBom]
        .where((item) =>
            (item.userId.isNotEmpty && item.userId == widget.userId) ||
            (item.contactPhone.isNotEmpty &&
                item.contactPhone == widget.userPhone))
        .map((item) => item.category)
        .toList();

    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DynamicPostListingModal(
        userId: widget.userId,
        userName: widget.userName,
        userPhone: widget.userPhone,
        existingCategories: myCategories,
      ),
    );

    if (result == true) {
      _fetchListings();
    }
  }

  Future<void> _handleLogout() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirm Logout'),
          content: const Text('Are you sure you want to log out?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Logout', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
    // Remove the login token so no one else on this phone can act as this account
    await prefs.remove('authToken');

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  Widget _buildTabBody(Widget tableWidget) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(errorMessage),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _fetchListings,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchListings,
      child: tableWidget,
    );
  }

  Widget _buildAnnouncementBanner() {
    if (activeAnnouncement == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: const Color(0xFFE0F2F1),
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.campaign, color: Color(0xFF00897B), size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeAnnouncement!['title'] ?? 'Official Notice',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xFF004D40),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  activeAnnouncement!['message'] ?? '',
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: Colors.grey),
            onPressed: () {
              setState(() {
                activeAnnouncement = null;
              });
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          leading: Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          title: const Text('Teacher Portal'),
          backgroundColor: Colors.teal,
          actions: [
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfileScreen(userId: widget.userId),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white24,
                  backgroundImage: (widget.userPhotoUrl != null && widget.userPhotoUrl!.isNotEmpty)
                      ? NetworkImage(widget.userPhotoUrl!)
                      : null,
                  child: (widget.userPhotoUrl == null || widget.userPhotoUrl!.isEmpty)
                      ? const Icon(Icons.person, size: 18, color: Colors.white)
                      : null,
                ),
              ),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            isScrollable: true,
            tabs: [
              Tab(text: 'TSC Swaps'),
              Tab(text: 'BOM Jobs'),
              Tab(text: 'Seeking BOM'),
              Tab(text: 'Resources'),
            ],
          ),
        ),
        drawer: Drawer(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(
                  color: Colors.teal,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white,
                      backgroundImage: (widget.userPhotoUrl != null && widget.userPhotoUrl!.isNotEmpty)
                          ? NetworkImage(widget.userPhotoUrl!)
                          : null,
                      child: (widget.userPhotoUrl == null || widget.userPhotoUrl!.isEmpty)
                          ? Text(
                              widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : 'T',
                              style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 20),
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      widget.userName,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      widget.userPhone,
                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.person, color: Color(0xFF00897B)),
                title: const Text('My Profile'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileScreen(userId: widget.userId),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.assignment_ind, color: Color(0xFF00897B)),
                title: const Text('My Posts'),
                onTap: () {
                  Navigator.pop(context);
                  _showMyListingsBottomSheet(context);
                },
              ),
              if (isAdmin)
                ListTile(
                  leading: const Icon(Icons.admin_panel_settings, color: Color(0xFF00897B)),
                  title: const Text('Admin Dashboard'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminDashboardScreen(
                          userId: widget.userId,
                          adminName: widget.userName,
                          adminPhone: widget.userPhone,
                          adminPhotoUrl: widget.userPhotoUrl,
                        ),
                      ),
                    );
                  },
                ),
              ListTile(
                leading: const Icon(Icons.help_outline, color: Color(0xFF00897B)),
                title: const Text('Help & Support'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HelpSupportScreen(
                        userName: widget.userName,
                        userPhone: widget.userPhone,
                      ),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text('Logout', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _handleLogout();
                },
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            _buildAnnouncementBanner(),
            Expanded(
              child: TabBarView(
                children: [
                  _buildTabBody(
                    TeacherPortalTables.buildTscSwapsTable(
                      context: context,
                      listings: tscSwaps,
                      isUnlocked: isListingUnlocked,
                      getDisplayName: _getDisplayName,
                      onPayPressed: _showPaymentModal,
                    ),
                  ),
                  _buildTabBody(
                    TeacherPortalTables.buildBomJobsTable(
                      context: context,
                      listings: bomJobs,
                      isUnlocked: isListingUnlocked,
                      getDisplayName: _getDisplayName,
                      onPayPressed: _showPaymentModal,
                    ),
                  ),
                  _buildTabBody(
                    TeacherPortalTables.buildSeekingBomTable(
                      context: context,
                      listings: seekingBom,
                      isUnlocked: isListingUnlocked,
                      getDisplayName: _getDisplayName,
                      onPayPressed: _showPaymentModal,
                    ),
                  ),
                  TeacherResourcesTab(
                    userRole: widget.userRole,
                    userData: {'userId': widget.userId},
                  ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _showPostDialog(context),
          backgroundColor: Colors.teal,
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
    );
  }
}
