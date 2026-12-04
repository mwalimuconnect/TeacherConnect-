import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/screens/profile/profile_screen.dart';
import 'package:teacherconnect/utils/constants.dart';

// ==========================================
// TOTAL MEMBERS SCREEN (SORTED ALPHABETICALLY & SEARCHABLE)
// ==========================================

class TotalMembersScreen extends StatefulWidget {
  const TotalMembersScreen({Key? key}) : super(key: key);
  
  @override
  State<TotalMembersScreen> createState() => _TotalMembersScreenState();
}

class _TotalMembersScreenState extends State<TotalMembersScreen> {
  bool _isLoading = false;
  List<dynamic> _members = [];
  List<dynamic> _filteredMembers = [];
  int _rowsPerPage = PaginatedDataTable.defaultRowsPerPage;
  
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
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/admin/members'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        List<dynamic> membersList = data is List ? data : (data['members'] ?? []);

        // Sort members alphabetically by full name
        membersList.sort((a, b) {
          final nameA = (a['fullName'] ?? a['name'] ?? '').toString().toLowerCase();
          final nameB = (b['fullName'] ?? b['name'] ?? '').toString().toLowerCase();
          return nameA.compareTo(nameB);
        });

        if (mounted) {
          setState(() {
            _members = membersList;
            _filteredMembers = membersList;
          });
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load members (${response.statusCode})')),
        );
      }
    } catch (e) {
      debugPrint('Error fetching total members: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Network error while loading members.')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterMembers() {
    final query = _searchController.text.toLowerCase().trim();
    setState(() {
      _filteredMembers = _members.where((member) {
        final name = (member['fullName'] ?? member['name'] ?? '').toString().toLowerCase();
        final phone = (member['phoneNumber'] ?? member['phone'] ?? '').toString().toLowerCase();
        final tsc = (member['tscNumber'] ?? '').toString().toLowerCase();
        final idNo = (member['nationalId'] ?? member['idNumber'] ?? '').toString().toLowerCase();
        final subject = (member['subjectCombo'] ?? member['subjects'] ?? '').toString().toLowerCase();

        return name.contains(query) ||
            phone.contains(query) ||
            tsc.contains(query) ||
            idNo.contains(query) ||
            subject.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Pass filtered & sorted list to the data source
    final memberDataSource = _MemberDataTableSource(_filteredMembers, context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Total Members (${_filteredMembers.length})'),
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Members',
            onPressed: _fetchMembers,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _members.isEmpty
              ? const Center(
                  child: Text(
                    'No registered members found.',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchMembers,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      children: [
                        // --- SEARCH BAR HEADER ---
                        Container(
                          margin: const EdgeInsets.only(bottom: 12.0),
                          child: TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Search by Name, Phone, TSC, ID, or Subject...',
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

                        // --- PAGINATED DATA TABLE ---
                        SizedBox(
                          width: double.infinity,
                          child: PaginatedDataTable(
                            header: const Text(
                              'Registered Members Directory',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            rowsPerPage: _rowsPerPage,
                            availableRowsPerPage: const [10, 20, 50],
                            onRowsPerPageChanged: (int? value) {
                              if (value != null) {
                                setState(() {
                                  _rowsPerPage = value;
                                });
                              }
                            },
                            showCheckboxColumn: false,
                            columnSpacing: 20,
                            horizontalMargin: 12,
                            columns: const [
                              DataColumn(
                                label: Text(
                                  '#',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'Name',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'Phone Number',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'TSC Number',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'ID Number',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'Subject Combo',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              DataColumn(
                                label: Text(
                                  'Joined Date',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                            source: memberDataSource,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}                           
                                  
// ==========================================
// PAGINATED DATA SOURCE FOR MEMBERS
// ==========================================
class _MemberDataTableSource extends DataTableSource {
  final List<dynamic> _members;
  final BuildContext _context;

  _MemberDataTableSource(this._members, this._context);

  @override
  DataRow? getRow(int index) {
    if (index >= _members.length) return null;

    final member = _members[index];
    final memberId = member['_id'] ?? member['id'] ?? '';
    final name = member['fullName'] ?? member['name'] ?? 'N/A';
    final phone = member['phoneNumber'] ?? member['phone'] ?? 'N/A';
    final tsc = member['tscNumber'] ?? member['tsc'] ?? 'N/A';
    
    final subject = member['subjectCombination'] ?? 
                    member['subjects'] ?? 
                    member['subject'] ?? 
                    'N/A';

    final idNum = member['idNumber'] ??
        member['nationalId'] ??
        member['idNo'] ??
        member['id'] ??
        'N/A';

    final createdAt = member['createdAt'] != null
        ? member['createdAt'].toString().split('T')[0]
        : 'N/A';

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
        DataCell(Text('${index + 1}')),
        // Clickable Name Cell opening the Profile Screen
        DataCell(
          GestureDetector(
            onTap: () {
              if (memberId.isNotEmpty) {
                Navigator.push(
                  _context,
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
                color: Color(0xFF00897B),
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        DataCell(Text(phone)),
        DataCell(Text(tsc)),
        DataCell(Text(idNum)),
        // Subject Combination Badge Cell
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.teal.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              subject,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        DataCell(Text(createdAt)),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => _members.length;

  @override
  int get selectedRowCount => 0;
}
