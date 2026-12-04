import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/utils/constants.dart';

// ==========================================
// MANAGE BOM JOB SEEKERS (PAGINATED TABLE)
// ==========================================
class ManageJobSeekersScreen extends StatefulWidget {
  const ManageJobSeekersScreen({Key? key}) : super(key: key);

  @override
  State<ManageJobSeekersScreen> createState() => _ManageJobSeekersScreenState();
}

class _ManageJobSeekersScreenState extends State<ManageJobSeekersScreen> {
  List<dynamic> _seekers = [];
  bool _isLoading = true;

  final String _baseUrl = kApiBaseUrl;

  @override
  void initState() {
    super.initState();
    _fetchSeekers();
  }

  Future<void> _fetchSeekers() async {
    setState(() => _isLoading = true);

    final url = Uri.parse('$_baseUrl/api/job-seekers?limit=1000');

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        List<dynamic> newItems = [];
        if (decoded is List) {
          newItems = decoded;
        } else if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
          newItems = decoded['data'] as List<dynamic>;
        }

        if (mounted) {
          setState(() {
            _seekers = newItems;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching job seekers: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteSeeker(String id) async {
    if (id.isEmpty) return;
    final url = Uri.parse('$_baseUrl/api/admin/job-seekers/$id');

    try {
      final response = await http.delete(url);

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Job seeker deleted successfully')),
        );
        _fetchSeekers();
      }
    } catch (e) {
      debugPrint('Error deleting job seeker: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BOM Job Seekers'),
        backgroundColor: Colors.teal,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _seekers.isEmpty
              ? const Center(child: Text('No job seekers found.'))
              : RefreshIndicator(
                  onRefresh: _fetchSeekers,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8.0),
                    child: PaginatedDataTable(
                      showCheckboxColumn: false,
                      rowsPerPage: 10,
                      headingRowHeight: 56.0,
                      dataRowMinHeight: 55.0,
                      dataRowMaxHeight: 65.0,
                      columns: const [
                        DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Teacher / Name', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Qualification', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Subject Combo', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      source: _JobSeekerDataTableSource(
                        _seekers,
                        onDelete: (id) {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Delete Job Seeker'),
                              content: const Text('Are you sure you want to remove this job seeker profile?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _deleteSeeker(id);
                                  },
                                  child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
    );
  }
}

// ==========================================
// JOB SEEKER DATA SOURCE WITH EXACT ALIGNMENT
// ==========================================
class _JobSeekerDataTableSource extends DataTableSource {
  final List<dynamic> _seekers;
  final Function(String) onDelete;

  _JobSeekerDataTableSource(this._seekers, {required this.onDelete});

  @override
  DataRow? getRow(int index) {
    if (index >= _seekers.length) return null;
    final item = _seekers[index] as Map<String, dynamic>;
    final seekerId = item['_id'] ?? item['id'] ?? '';
    final name = item['teacherName'] ?? item['name'] ?? 'Job Seeker';
    final qualification = item['qualification'] ?? 'N/A';
    final subjects = item['subjects'] ?? 'N/A';

    return DataRow.byIndex(
      index: index,
      color: WidgetStateProperty.resolveWith<Color?>(
        (Set<WidgetState> states) {
          if (index.isEven) {
            return Colors.teal.shade50.withOpacity(0.3);
          }
          return null;
        },
      ),
      cells: [
        // 1. Numbering Column
        DataCell(Text('${index + 1}')),

        // 2. Teacher Name
        DataCell(Text(name, style: const TextStyle(fontWeight: FontWeight.bold))),

        // 3. Qualification
        DataCell(Text(qualification)),

        // 4. Subject Combination
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.teal.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              subjects,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),

        // 5. Actions
        DataCell(
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'Delete Seeker',
            onPressed: () => onDelete(seekerId),
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => _seekers.length;

  @override
  int get selectedRowCount => 0;
}
