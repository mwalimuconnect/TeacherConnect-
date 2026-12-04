import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/screens/profile/profile_screen.dart';
import 'package:teacherconnect/utils/constants.dart';

                                                                                                
// ==========================================
// PENDING APPROVALS SCREEN & DATA SOURCE
// ==========================================

class PendingApprovalsScreen extends StatefulWidget {
  const PendingApprovalsScreen({super.key});

  @override
  State<PendingApprovalsScreen> createState() => _PendingApprovalsScreenState();
}

class _PendingApprovalsScreenState extends State<PendingApprovalsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;

  List<dynamic> _pendingSwaps = [];
  List<dynamic> _pendingBonSeekers = [];
  List<dynamic> _pendingBonVacancies = [];
  List<dynamic> _pendingMembers = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchAllPendingApprovals();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchAllPendingApprovals() async {
    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/admin/pending-approvals'),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        setState(() {
          _pendingSwaps = data['swaps'] ?? [];
          _pendingBonSeekers = data['bomSeekers'] ?? [];
          _pendingBonVacancies = data['bomVacancies'] ?? [];
          _pendingMembers = data['members'] ?? [];
        });
      }
    } catch (e) {
      debugPrint('Error fetching pending approvals: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleApprovalAction(String id, String type, bool isApprove) async {
    final action = isApprove ? 'approve' : 'reject';
    try {
      final response = await http.post(
        Uri.parse('$kApiBaseUrl/api/admin/$action'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'id': id, 'type': type}),
      );

      if (response.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${isApprove ? "Approved" : "Rejected"} successfully.'),
            backgroundColor: isApprove ? Colors.green : Colors.red,
          ),
        );
        _fetchAllPendingApprovals();
      }
    } catch (e) {
      debugPrint('Error executing $action: $e');
    }
  }

  Widget _buildTableTab({
    required List<dynamic> items,
    required List<String> headers,
    required DataTableSource source,
  }) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (items.isEmpty) {
      return const Center(
        child: Text(
          'No pending approvals in this category.',
          style: TextStyle(fontSize: 15, color: Colors.grey),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchAllPendingApprovals,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12.0),
        child: SizedBox(
          width: double.infinity,
          child: PaginatedDataTable(
            rowsPerPage: 10,
            showCheckboxColumn: false,
            columnSpacing: 16,
            horizontalMargin: 12,
            columns: headers.map((h) => DataColumn(
              label: Text(
                h,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            )).toList(),
            source: source,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pending Approvals'),
        backgroundColor: Colors.teal,
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: Colors.amber,
          tabs: [
            Tab(text: 'TSC Swaps (${_pendingSwaps.length})'),
            Tab(text: 'BOM Job Seekers (${_pendingBonSeekers.length})'),
            Tab(text: 'BOM Vacancies (${_pendingBonVacancies.length})'),
            Tab(text: 'New Members (${_pendingMembers.length})'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _fetchAllPendingApprovals,
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. SEEKING SWAP TABLE
          _buildTableTab(
            items: _pendingSwaps,
            headers: const ['Applicant', 'Subjects', 'Counties', 'Actions'],
            source: _PendingApprovalTableSource(
              items: _pendingSwaps,
              type: 'swap',
              context: context,
              onAction: _handleApprovalAction,
            ),
          ),
          
          // 2. SEEKING BOM JOBS TABLE
          _buildTableTab(
            items: _pendingBonSeekers,
            headers: const ['Teacher', 'Subjects', 'Target Location', 'Actions'],
            source: _PendingApprovalTableSource(
              items: _pendingBonSeekers,
              type: 'bom_seeker',
              context: context,
              onAction: _handleApprovalAction,
            ),
          ),

          // 3. AVAILABLE BOM VACANCIES TABLE
          _buildTableTab(
            items: _pendingBonVacancies,
            headers: const ['School Name', 'Subject Needed', 'County', 'Actions'],
            source: _PendingApprovalTableSource(
              items: _pendingBonVacancies,
              type: 'bom_vacancy',
              context: context,
              onAction: _handleApprovalAction,
            ),
          ),

          // 4. NEW MEMBER REGISTRATIONS TABLE
          _buildTableTab(
            items: _pendingMembers,
            headers: const ['Full Name', 'Phone Number', 'TSC / ID Number', 'Actions'],
            source: _PendingApprovalTableSource(
              items: _pendingMembers,
              type: 'member',
              context: context,
              onAction: _handleApprovalAction,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 4-COLUMN PAGINATED DATA TABLE SOURCE
// ==========================================
class _PendingApprovalTableSource extends DataTableSource {
  final List<dynamic> items;
  final String type;
  final BuildContext context;
  final Function(String id, String type, bool isApprove) onAction;

  _PendingApprovalTableSource({
    required this.items,
    required this.type,
    required this.context,
    required this.onAction,
  });

  @override
  DataRow? getRow(int index) {
    if (index >= items.length) return null;
    final item = items[index];
    final String itemId = item['id'] ?? item['_id'] ?? '';
    final String col1 = item['teacherName'] ?? item['fullName'] ?? item['schoolName'] ?? 'N/A';
    final String col2 = item['subject'] ?? item['subjectsNeeded'] ?? item['phone'] ?? 'N/A';
    final String col3 = item['currentCounty'] ?? item['targetCounty'] ?? item['tscNumber'] ?? 'N/A';

    return DataRow.byIndex(
      index: index,
      cells: [
        DataCell(
          InkWell(
            onTap: () {
              if (itemId.isNotEmpty && type == 'member') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ProfileScreen(userId: itemId),
                  ),
                );
              }
            },
            child: Text(
              col1,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: type == 'member' ? Colors.teal : Colors.black87,
                decoration: type == 'member' ? TextDecoration.underline : TextDecoration.none,
              ),
            ),
          ),
        ),
        DataCell(Text(col2)),
        DataCell(Text(col3)),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                tooltip: 'Approve',
                onPressed: () => onAction(itemId, type, true),
              ),
              IconButton(
                icon: const Icon(Icons.cancel_outlined, color: Colors.red),
                tooltip: 'Reject',
                onPressed: () => onAction(itemId, type, false),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => items.length;

  @override
  int get selectedRowCount => 0;
}
