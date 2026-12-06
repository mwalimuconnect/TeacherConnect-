import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import 'package:teacherconnect/screens/resources/add_resource_screen.dart';
import 'package:teacherconnect/screens/resources/generic_sub_folder_screen.dart';
import 'package:teacherconnect/utils/constants.dart';

// ============================================================================
// TEACHER RESOURCES TAB (TOP-LEVEL WIDGET)
// ============================================================================
class TeacherResourcesTab extends StatefulWidget {
  final String? userRole;
  final Map<String, dynamic>? userData; // 👈 Expects a Map

  const TeacherResourcesTab({
    Key? key,
    this.userRole,
    this.userData,
  }) : super(key: key);

  @override
  State<TeacherResourcesTab> createState() => _TeacherResourcesTabState();
}

class _TeacherResourcesTabState extends State<TeacherResourcesTab> {
  List<dynamic> _resources = [];
  bool _isLoading = true;
  String _errorMessage = '';

  final List<String> _subjects = [
    'English',
    'Literature',
    'Kiswahili',
    'Fasihi',
    'Mathematics',
    'Biology',
    'Chemistry',
    'Physics',
    'History',
    'Geography',
    'CRE',
    'Business Studies',
    'Agriculture',
    'Computer Studies',
    'Home Science',
  ];

  final _standardResourceSubFolders = [
    {
      'title': 'Schemes of Work',
      'subtitle': 'Termly and weekly teaching plans',
      'keyword': 'scheme',
    },
    {
      'title': 'Lesson Plans',
      'subtitle': 'Daily structured lesson guides',
      'keyword': 'lesson',
    },
    {
      'title': 'Exams & Marking Schemes',
      'subtitle': 'Assessment tests and scoring guides',
      'keyword': 'exam',
    },
    {
      'title': 'Subject Notes',
      'subtitle': 'Comprehensive revision notes & excerpts',
      'keyword': 'notes',
    },
    {
      'title': 'Setbooks',
      'subtitle': 'Set book study guides & analyses',
      'keyword': 'setbook',
    },
    {
      'title': 'Projects',
      'subtitle': 'Practical tasks & CSL activities',
      'keyword': 'project',
    },
  ];

  @override
  void initState() {
    super.initState();
    _fetchResources();
  }

  Future<void> _fetchResources() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/resources'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            _resources = data is List ? data : (data['resources'] ?? []);
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _errorMessage =
                'Failed to load resources. Status code ${response.statusCode}';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Network error: $e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _requestUploadPermission() async {
    try {
      final response = await http.post(
        Uri.parse('$kApiBaseUrl/api/resources/request-upload-rights'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'userId': widget.userData?['_id'] ?? widget.userData?['id']}),
      );

      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Upload rights request successfully sent to admin.')),
        );
      } else {
        throw Exception('Failed to send request');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _downloadOrOpenUrl(dynamic resourceInput) async {
    String targetUrl = '';
    final String currentRole = widget.userRole?.toLowerCase() ?? '';
    final bool isAdmin =
        currentRole.contains('admin') || currentRole == 'administrator';

    if (resourceInput is Map) {
      final String resourceId = resourceInput['_id']?.toString() ??
          resourceInput['id']?.toString() ??
          '';
      if (resourceId.isNotEmpty) {
        targetUrl =
            '$kApiBaseUrl/api/resources/download/$resourceId?isAdmin=$isAdmin';
      }
    } else if (resourceInput is String) {
      String input = resourceInput.trim();
      if (input.isNotEmpty) {
        if (!input.startsWith('http://') && !input.startsWith('https://')) {
          targetUrl =
              '$kApiBaseUrl/api/resources/download/$input?isAdmin=$isAdmin';
        } else {
          targetUrl = input;
        }
      }
    }

    if (targetUrl.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid resource link or identifier.')),
        );
      }
      return;
    }

    final Uri uri = Uri.parse(targetUrl);

    try {
      bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        launched = await launchUrl(
          uri,
          mode: LaunchMode.platformDefault,
        );
      }

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not launch $targetUrl')),
        );
      }
    } catch (e) {
      debugPrint('Url Launcher Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening link: $e')),
        );
      }
    }
  }

  void _openSubjectFolder(String subjectName) {
    final currentRole = widget.userRole?.toLowerCase() ?? '';
    final bool isAdmin =
        currentRole.contains('admin') || currentRole == 'administrator';

    final filteredResources = _resources.where((r) {
      final sub = (r['subject'] ?? r['category'] ?? '').toString().toLowerCase();
      return sub.contains(subjectName.toLowerCase());
    }).toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GenericSubFolderScreen(
          parentTitle: '$subjectName Folders',
          subFolders: _standardResourceSubFolders,
          allResources: filteredResources,
          isAdmin: isAdmin,
          onDownload: _downloadOrOpenUrl,
          onPreview: (ctx, url, title, price, callback) => 
              _showPdfPreviewModal(ctx, url, title, price, callback),
        ),
      ),
    );
  }

  // PROPERLY NESTED PDF PREVIEW METHOD
  void _showPdfPreviewModal(
    BuildContext context,
    String pdfUrl,
    String title,
    dynamic price,
    Function? callback,
  ) async {
    final String encodedUrl = Uri.encodeComponent(pdfUrl);
    final String viewerUrl = 'https://docs.google.com/viewer?url=$encodedUrl&embedded=true';
    final Uri uri = Uri.parse(viewerUrl);

    try {
      bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open preview document.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error opening preview: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentRole = widget.userRole?.toLowerCase() ?? '';
    final bool isAdmin =
        currentRole.contains('admin') || currentRole == 'administrator';
    
    // Check if member has explicit upload rights granted by admin via user profile data
    final bool hasExplicitRights = widget.userData?['canUploadResources'] == true;
    final bool canUpload = isAdmin || hasExplicitRights;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Resources'),
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchResources,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_errorMessage,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.red)),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _fetchResources,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // CONDITIONAL UPLOAD BUTTON OR RESTRICTED REQUEST PROMPT
                      if (canUpload) ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.cloud_upload, color: Colors.white),
                            label: const Text(
                              'UPLOAD NEW RESOURCE',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            onPressed: () async {
                              final result = await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const AddResourceScreen(),
                                ),
                              );

                              if (result == true) {
                                _fetchResources();
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                      ] else ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.teal.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline, color: Colors.teal),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Upload Rights Restricted',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal),
                                    ),
                                    Text(
                                      'Request permission from an admin to share resources.',
                                      style: TextStyle(fontSize: 12, color: Colors.black54),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(backgroundColor: Colors.teal),
                                onPressed: _requestUploadPermission,
                                child: const Text('Request', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      const Text(
                        'Select Subject',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 1.3,
                          ),
                          itemCount: _subjects.length,
                          itemBuilder: (context, index) {
                            final subject = _subjects[index];
                            return InkWell(
                              onTap: () => _openSubjectFolder(subject),
                              child: Card(
                                elevation: 2,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Column(
                                    mainAxisAlignment:
                                         MainAxisAlignment.center,
                                    crossAxisAlignment:
                                         CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.folder,
                                          size: 36, color: Colors.teal),
                                      const Spacer(),
                                      Text(
                                        subject,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
