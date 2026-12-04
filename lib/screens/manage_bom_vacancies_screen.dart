import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/utils/constants.dart';

        
// ==========================================
// MANAGE BOM SCHOOL VACANCIES (PAGINATED TABLE)
// ==========================================
class ManageBomVacanciesScreen extends StatefulWidget {
  const ManageBomVacanciesScreen({Key? key}) : super(key: key);

  @override
  State<ManageBomVacanciesScreen> createState() => _ManageBomVacanciesScreenState();
}

class _ManageBomVacanciesScreenState extends State<ManageBomVacanciesScreen> {
  List<dynamic> _vacancies = [];
  bool _isLoading = true;

  final String _baseUrl = kApiBaseUrl;

  @override
  void initState() {
    super.initState();
    _fetchVacancies();
  }

  Future<void> _fetchVacancies() async {
    setState(() => _isLoading = true);

    final url = Uri.parse('$_baseUrl/api/bom-vacancies?limit=1000');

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
            _vacancies = newItems;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching BOM vacancies: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteVacancy(String id) async {
    if (id.isEmpty) return;
    final url = Uri.parse('$_baseUrl/api/admin/bom-vacancies/$id');

    try {
      final response = await http.delete(url);

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vacancy deleted successfully')),
        );
        _fetchVacancies();
      }
    } catch (e) {
      debugPrint('Error deleting vacancy: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BOM School Vacancies'),
        backgroundColor: Colors.teal,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _vacancies.isEmpty
              ? const Center(child: Text('No BOM vacancies found.'))
              : RefreshIndicator(
                  onRefresh: _fetchVacancies,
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
                        DataColumn(label: Text('School Name', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Subject Combo', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Location / County', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      source: _BomVacancyDataTableSource(
                        _vacancies,
                        onDelete: (id) {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Delete Vacancy'),
                              content: const Text('Are you sure you want to delete this vacancy?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _deleteVacancy(id);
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
// BOM VACANCY DATA SOURCE WITH EXACT ALIGNMENT
// ==========================================
class _BomVacancyDataTableSource extends DataTableSource {
  final List<dynamic> _vacancies;
  final Function(String) onDelete;

  _BomVacancyDataTableSource(this._vacancies, {required this.onDelete});

  @override
  DataRow? getRow(int index) {
    if (index >= _vacancies.length) return null;
    final item = _vacancies[index] as Map<String, dynamic>;
    final vacancyId = item['_id'] ?? item['id'] ?? '';
    final schoolName = item['schoolName'] ?? item['title'] ?? 'BOM Vacancy';
    final subjects = item['subjects'] ?? 'N/A';
    final county = item['county'] ?? 'N/A';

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
        // 1. Row Numbering Column
        DataCell(Text('${index + 1}')),

        // 2. School Name
        DataCell(Text(schoolName, style: const TextStyle(fontWeight: FontWeight.bold))),

        // 3. Subject Combination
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

        // 4. Location / County
        DataCell(Text(county)),

        // 5. Actions
        DataCell(
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'Delete Vacancy',
            onPressed: () => onDelete(vacancyId),
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => _vacancies.length;

  @override
  int get selectedRowCount => 0;
}
