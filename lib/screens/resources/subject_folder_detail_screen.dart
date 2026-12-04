import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/utils/constants.dart';
import 'package:teacherconnect/widgets/payment_modal.dart';

                             
// ============================================================================
// SUBJECT FOLDER DETAIL SCREEN (With Admin Edit, Delete & In-App PDF Preview)
// ============================================================================
class SubjectFolderDetailScreen extends StatefulWidget {
  final String subject;
  final List<dynamic> resources;
  final bool isAdmin;
  final Function(dynamic) onDownload;
  final Function(BuildContext, String, String, double, VoidCallback) onPreview;

  const SubjectFolderDetailScreen({
    Key? key,
    required this.subject,
    required this.resources,
    required this.isAdmin,
    required this.onDownload,
    required this.onPreview,
  }) : super(key: key);

  @override
  State<SubjectFolderDetailScreen> createState() =>
      _SubjectFolderDetailScreenState();
}

class _SubjectFolderDetailScreenState
    extends State<SubjectFolderDetailScreen> {
  late List<dynamic> _localResources;

  @override
  void initState() {
    super.initState();
    _localResources = List.from(widget.resources);
  }

  // --- 1. EDIT RESOURCE DIALOG ---
  Future<void> _editResource(Map<String, dynamic> resource) async {
    final String resourceId =
        resource['_id']?.toString() ?? resource['id']?.toString() ?? '';
    final titleController =
        TextEditingController(text: resource['title'] ?? '');
    final priceController =
        TextEditingController(text: (resource['price'] ?? 50).toString());
    String selectedCategory = resource['category'] ?? 'Setbooks & Notes';

    bool? updated = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Resource'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: 'Resource Title'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price (KES)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal),
            onPressed: () async {
              try {
                final response = await http.put(
                  Uri.parse(
                      '$kApiBaseUrl/api/resources/$resourceId?isAdmin=true'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({
                    'title': titleController.text.trim(),
                    'price': double.tryParse(priceController.text) ?? 50.0,
                    'category': selectedCategory,
                    'subject': widget.subject,
                  }),
                );

                if (response.statusCode == 200) {
                  if (context.mounted) Navigator.pop(context, true);
                } else {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text('Failed to update: ${response.body}')),
                    );
                  }
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              }
            },
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (updated == true) {
      if (mounted) {
        setState(() {
          resource['title'] = titleController.text.trim();
          resource['price'] = double.tryParse(priceController.text) ?? 50.0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resource updated successfully')),
        );
      }
    }
  }

  // --- 2. DELETE RESOURCE ---
  Future<void> _deleteResource(String resourceId) async {
    bool? confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Resource'),
        content: const Text(
            'Are you sure you want to delete this resource? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http.delete(
        Uri.parse(
            '$kApiBaseUrl/api/resources/$resourceId?isAdmin=true'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _localResources.removeWhere((item) =>
                (item['_id']?.toString() ?? item['id']?.toString()) ==
                resourceId);
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Resource deleted successfully')),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete: ${response.body}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Network error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.subject} Folder'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
      ),
      body: _localResources.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.folder_open,
                      size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    'No resources found in ${widget.subject}',
                    style:
                        TextStyle(color: Colors.grey.shade600, fontSize: 16),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12.0),
              itemCount: _localResources.length,
              itemBuilder: (context, index) {
                final res = _localResources[index];
                final title = res['title'] ?? 'Untitled Resource';
                final category = res['category'] ?? 'General';
                final resourceId =
                    res['_id']?.toString() ?? res['id']?.toString() ?? '';
                double price = (res['price'] ?? 50.0).toDouble();

                if (price > 0 && price < 50) price = 50.0;
                if (price > 100) price = 100.0;

                final bool isPaidResource = price >= 50.0;
                final bool canDownloadDirectly =
                    widget.isAdmin || !isPaidResource;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10.0),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.picture_as_pdf,
                              color: Colors.teal,
                              size: 36,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Category: $category${isPaidResource ? " • Price: KES ${price.toStringAsFixed(0)}" : ""}',
                                    style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // Preview Button (Routes directly through Backend Download API)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.teal,
                                side: const BorderSide(color: Colors.teal),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                              ),
                              icon: const Icon(Icons.visibility, size: 16),
                              label: const Text('Preview',
                                  style: TextStyle(fontSize: 12)),
                              onPressed: () {
                                final String previewUrl =
                                    '$kApiBaseUrl/api/resources/download/$resourceId?isAdmin=${widget.isAdmin}';

                                widget.onPreview(
                                  context,
                                  previewUrl,
                                  title,
                                  price,
                                  () {
                                    if (canDownloadDirectly) {
                                      widget.onDownload(res);
                                    } else {
                                      showPaymentModal(
                                        parentContext: context,
                                        resourceTitle: title,
                                        price: price,
                                        isAdmin: widget.isAdmin,
                                        onPaymentSuccess: () {
                                          widget.onDownload(res);
                                        },
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                            // Download / Pay Button
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: canDownloadDirectly
                                    ? Colors.teal
                                    : Colors.teal.shade700,
                                elevation: 1,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                              ),
                              icon: Icon(
                                canDownloadDirectly
                                    ? Icons.download
                                    : Icons.lock_outline,
                                color: Colors.white,
                                size: 16,
                              ),
                              label: Text(
                                canDownloadDirectly
                                    ? 'Download'
                                    : 'KES ${price.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                              onPressed: () {
                                if (canDownloadDirectly) {
                                  widget.onDownload(res);
                                } else {
                                  showPaymentModal(
                                    parentContext: context,
                                    resourceTitle: title,
                                    price: price,
                                    isAdmin: widget.isAdmin,
                                    onPaymentSuccess: () {
                                      widget.onDownload(res);
                                    },
                                  );
                                }
                              },
                            ),

                            // Admin-Only Edit & Delete Buttons
                            if (widget.isAdmin) ...[
                              const SizedBox(width: 4),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(Icons.edit_outlined,
                                    color: Colors.blue, size: 20),
                                tooltip: 'Edit Resource',
                                onPressed: () => _editResource(res),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.red, size: 20),
                                tooltip: 'Delete Resource',
                                onPressed: () => _deleteResource(resourceId),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
} 
