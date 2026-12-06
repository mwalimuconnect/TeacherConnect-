import 'dart:io';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'package:teacherconnect/utils/constants.dart';
import 'package:teacherconnect/services/upload_service.dart';

// ==========================================
// 2. RESOURCE FORM UI & API LOGIC
// ==========================================
class AddResourceScreen extends StatefulWidget {
  const AddResourceScreen({Key? key}) : super(key: key);

  @override
  State<AddResourceScreen> createState() => _AddResourceScreenState();
}

class _AddResourceScreenState extends State<AddResourceScreen> {
  final _formKey = GlobalKey<FormState>();

  // Form Fields Controllers
  final TextEditingController _titleController = TextEditingController();
  String? _selectedSubject;
  String _selectedForm = 'Form 1';
  String _selectedCategory = 'Exams & Marking Schemes';

  // File Picker & Loading States
  PlatformFile? _selectedFile;
  bool _isUploading = false;
  bool _isLoadingSubjects = true;

  // Dynamic Subject Options (Fetched from backend with full comprehensive fallback)
  List<String> _subjects = [];

  final List<String> _forms = [
    'Form 1',
    'Form 2',
    'Form 3',
    'Form 4',
    'Grade 7',
    'Grade 8',
    'Grade 9',
    'Grade 10',
    'Grade 11',
    'Grade 12',
  ];

  // Dropdown Options (Includes Projects)
  final List<String> _categories = [
    'Schemes of Work',
    'Lesson Plans',
    'Exams & Marking Schemes',
    'Setbooks',
    'Notes',
    'Projects',
  ];

  @override
  void initState() {
    super.initState();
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
            if (_subjects.isNotEmpty) {
              _selectedSubject = _subjects.first;
            }
            _isLoadingSubjects = false;
          });
          return;
        }
      }
      
      // If response is empty or status isn't 200, trigger fallback
      _loadCompleteFallbackSubjects();
    } catch (e) {
      print('Error fetching dynamic subjects: $e');
      _loadCompleteFallbackSubjects();
    }
  }

  void _loadCompleteFallbackSubjects() {
    if (mounted) {
      setState(() {
        _subjects = [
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
        if (_subjects.isNotEmpty) {
          _selectedSubject = _subjects.first;
        }
        _isLoadingSubjects = false;
      });
    }
  }
      
  // Step A: Pick File Logic
  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'zip'],
    );

    if (result != null) {
      setState(() {
        _selectedFile = result.files.first;
      });
    }
  }

  // Step B: Submit Form Logic (Uploads to Backend /api/upload + Posts to MongoDB /api/resources)
  Future<void> _submitResource() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a file to upload')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      // 1. Upload File to Backend /api/upload (handled by upload.js)
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$kApiBaseUrl/api/upload'),
      );

      if (_selectedFile!.bytes != null) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            _selectedFile!.bytes!,
            filename: _selectedFile!.name,
          ),
        );
      } else if (_selectedFile!.path != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'file',
            _selectedFile!.path!,
            filename: _selectedFile!.name,
          ),
        );
      } else {
        setState(() => _isUploading = false);
        return;
      }

      var streamedResponse = await request.send();
      var uploadResponse = await http.Response.fromStream(streamedResponse);
      final responseBody = await uploadResponse.body;

      if (uploadResponse.statusCode != 200 && uploadResponse.statusCode != 201) {
        setState(() => _isUploading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to upload file: $responseBody')),
          );
        }
        return;
      }

      final Map<String, dynamic> uploadData = jsonDecode(responseBody);
      final String? uploadedFileUrl = uploadData['fileUrl'];

      if (uploadedFileUrl == null || uploadedFileUrl.isEmpty) {
        setState(() => _isUploading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Server did not return a valid file URL.')),
          );
        }
        return;
      }

      // 2. Create Resource Record in MongoDB via Express /api/resources
      final response = await http.post(
        Uri.parse('$kApiBaseUrl/api/resources'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': _titleController.text.trim(),
          'subject': _selectedSubject,
          'form': _selectedForm,
          'category': _selectedCategory,
          'fileUrl': uploadedFileUrl,
        }),
      );

      setState(() => _isUploading = false);

      if (response.statusCode == 201 || response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Resource uploaded successfully!')),
          );
          Navigator.pop(context, true); // Return back to resources list with refresh flag
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save resource details: ${response.body}')),
          );
        }
      }
    } catch (e) {
      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Server connection error: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Teacher Resource'),
        backgroundColor: Colors.teal,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              // Title Field
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Resource Title',
                  hintText: 'e.g., Form 3 English Paper 1 Marking Scheme',
                  border: OutlineInputBorder(),
                ),
                validator: (val) => val == null || val.isEmpty ? 'Please enter a title' : null,
              ),
              const SizedBox(height: 16),

              // Subject Dropdown
              DropdownButtonFormField<String>(
                value: _subjects.contains(_selectedSubject) ? _selectedSubject : (_subjects.isNotEmpty ? _subjects.first : null),
                isExpanded: true,
                menuMaxHeight: 380, // Enables scrolling for all 28+ subject combinations
                decoration: const InputDecoration(
                  labelText: 'Subject',
                  border: OutlineInputBorder(),
                ),
                items: _subjects.map((sub) => DropdownMenuItem(
                  value: sub,
                  child: Text(sub, overflow: TextOverflow.ellipsis),
                )).toList(),
                onChanged: (val) => setState(() => _selectedSubject = val),
              ),
              
              const SizedBox(height: 16), // Added proper spacing here!

              // Form Level Dropdown
              DropdownButtonFormField<String>(
                value: _selectedForm,
                decoration: const InputDecoration(
                  labelText: 'Class / Form',
                  border: OutlineInputBorder(),
                ),
                items: _forms.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                onChanged: (val) => setState(() => _selectedForm = val!),
              ),
              const SizedBox(height: 16),

              // Category Dropdown
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (val) => setState(() => _selectedCategory = val!),
              ),
              const SizedBox(height: 20),

              // File Picker Selector Box
              InkWell(
                onTap: _isUploading ? null : _pickFile,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.grey.shade100,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.attach_file, color: Colors.teal),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _selectedFile != null
                              ? _selectedFile!.name
                              : 'Tap to select document (PDF, DOCX, PPT, ZIP)',
                          style: TextStyle(
                            color: _selectedFile != null ? Colors.black : Colors.grey.shade700,
                            fontWeight: _selectedFile != null ? FontWeight.bold : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Submit Button
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _submitResource,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple.shade50,
                    foregroundColor: Colors.purple.shade700,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: _isUploading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.purple.shade700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text('Uploading & Saving...'),
                          ],
                        )
                      : const Text(
                          'UPLOAD RESOURCE',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
