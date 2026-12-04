import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/models/listing_model.dart';
import 'package:teacherconnect/screens/profile/profile_screen.dart';
import 'package:teacherconnect/utils/constants.dart';

         

// ==========================================
// UPDATED LISTING MODEL WITH USER ID FALLBACKS
// ==========================================

class ManageListingsScreen extends StatefulWidget {
  final String? categoryType;

  const ManageListingsScreen({Key? key, this.categoryType}) : super(key: key);

  @override
  State<ManageListingsScreen> createState() => _ManageListingsScreenState();
}

class _ManageListingsScreenState extends State<ManageListingsScreen> {
  List<ListingModel> _listings = [];
  bool _isLoading = true;

  final String _baseUrl = kApiBaseUrl;

  @override
  void initState() {
    super.initState();
    _fetchListings();
  }

  Future<void> _fetchListings() async {
    setState(() => _isLoading = true);

    final String activeType = widget.categoryType ?? '';
    final String categoryQueryParam = activeType.isNotEmpty
        ? '&category=${Uri.encodeComponent(activeType)}'
        : '';

    final url = Uri.parse(
      '$_baseUrl/api/listings?limit=1000&isAdmin=true$categoryQueryParam',
    );

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List<dynamic> rawData = [];

        if (decoded is List) {
          rawData = decoded;
        } else if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
          rawData = decoded['data'] as List<dynamic>;
        }

        final List<ListingModel> loadedListings = rawData.map((item) {
          return ListingModel.fromJson(item as Map<String, dynamic>);
        }).toList();

        // Sort listings alphabetically by teacher name
        loadedListings.sort((a, b) {
          final nameA = (a.teacherName).toLowerCase();
          final nameB = (b.teacherName).toLowerCase();
          return nameA.compareTo(nameB);
        });

        if (mounted) {
          setState(() {
            _listings = loadedListings;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching listings: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteListing(String id) async {
    if (id.isEmpty) return;
    final url = Uri.parse('$_baseUrl/api/listings/$id');
    try {
      final response = await http.delete(url);
      if (response.statusCode == 200 || response.statusCode == 204) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listing deleted successfully')),
        );
        _fetchListings();
      }
    } catch (e) {
      debugPrint('Error deleting listing: $e');
    }
  }

  Future<void> _approveSwap(String swapId) async {
    if (swapId.isEmpty) return;
    final url = Uri.parse('$_baseUrl/api/listings/$swapId');
    try {
      final response = await http.patch(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'status': 'approved', 'isApproved': true}),
      );

      if (response.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Listing approved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchListings();
      }
    } catch (e) {
      debugPrint('Error approving listing: $e');
    }
  }

  void _editListing(ListingModel listing) {
    final teacherNameCtrl = TextEditingController(text: listing.teacherName);
    final schoolNameCtrl = TextEditingController(text: listing.schoolName);
    final subjectCtrl = TextEditingController(text: listing.subject);
    final currentCountyCtrl = TextEditingController(text: listing.currentCounty);
    final targetCountyCtrl = TextEditingController(text: listing.targetCounty);
    final contactPhoneCtrl = TextEditingController(text: listing.contactPhone);
    final tscNumberCtrl = TextEditingController(text: listing.tscNumber ?? '');
    final salaryCtrl = TextEditingController(text: listing.salary);
    final categoryCtrl = TextEditingController(text: listing.category);
    bool isTscCompliant = listing.isTscCompliant;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                left: 16,
                right: 16,
                top: 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Edit Listing Data',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: teacherNameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Teacher / User Name', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: schoolNameCtrl,
                      decoration: const InputDecoration(
                          labelText: 'School Name', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: subjectCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Subject Combination', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: currentCountyCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Current Location / County', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: targetCountyCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Target Location / County', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: salaryCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Salary (BOM Jobs)', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: contactPhoneCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Contact Phone', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: tscNumberCtrl,
                      decoration: const InputDecoration(
                          labelText: 'TSC Number', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: categoryCtrl,
                      decoration: const InputDecoration(
                          labelText: 'Category', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: const Text('TSC Compliant'),
                      value: isTscCompliant,
                      onChanged: (val) {
                        setModalState(() {
                          isTscCompliant = val ?? false;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () async {
                          if (listing.id.isNotEmpty) {
                            await _updateListingOnServer(listing.id, {
                              'teacherName': teacherNameCtrl.text.trim(),
                              'schoolName': schoolNameCtrl.text.trim(),
                              'subject': subjectCtrl.text.trim(),
                              'currentCounty': currentCountyCtrl.text.trim(),
                              'targetCounty': targetCountyCtrl.text.trim(),
                              'salary': salaryCtrl.text.trim(),
                              'contactPhone': contactPhoneCtrl.text.trim(),
                              'tscNumber': tscNumberCtrl.text.trim(),
                              'category': categoryCtrl.text.trim(),
                              'isTscCompliant': isTscCompliant,
                            });
                          }

                          if (mounted) {
                            Navigator.pop(context);
                            _fetchListings();
                          }
                        },
                        child: const Text('Save Changes', style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _updateListingOnServer(String id, Map<String, dynamic> updateData) async {
    if (id.isEmpty) return;
    final url = Uri.parse('$_baseUrl/api/listings/$id');
    try {
      await http.put(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(updateData),
      );
    } catch (e) {
      debugPrint('Error updating listing: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final String activeCategory = widget.categoryType ?? '';
    final String titleText = activeCategory.isNotEmpty
        ? 'Manage $activeCategory Listings'
        : 'Manage All Listings';

    return Scaffold(
      appBar: AppBar(
        title: Text(titleText),
        backgroundColor: Colors.teal,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _listings.isEmpty
              ? const Center(child: Text("No listings found."))
              : RefreshIndicator(
                  onRefresh: _fetchListings,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8.0),
                    child: PaginatedDataTable(
                      showCheckboxColumn: false,
                      rowsPerPage: 10,
                      columns: const [
                        DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Teacher / User', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Category', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Subject', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Current Location', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Target / Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('School', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Phone', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('TSC No.', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Compliance', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      source: _ListingDataTableSource(
                        _listings,
                        context,
                        onApprove: _approveSwap,
                        onEdit: _editListing,
                        onDelete: _deleteListing,
                      ),
                    ),
                  ),
                ),
    );
  }
}

// ==========================================
// DATA SOURCE WITH AUTOMATIC USER NAVIGATION
// ==========================================
class _ListingDataTableSource extends DataTableSource {
  final List<ListingModel> _listings;
  final BuildContext _context;
  final Function(String) onApprove;
  final Function(ListingModel) onEdit;
  final Function(String) onDelete;

  _ListingDataTableSource(
    this._listings,
    this._context, {
    required this.onApprove,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  DataRow? getRow(int index) {
    if (index >= _listings.length) return null;
    final listing = _listings[index];
    final String tsc = listing.tscNumber ?? 'N/A';
    
    // Automatically extracts the user/creator ID resolved in ListingModel.fromJson
    final String targetUserId = listing.userId; 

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
        
        // Clickable Teacher Name Cell -> Opens ProfileScreen with correct User ID
        DataCell(
          InkWell(
            onTap: () {
              if (targetUserId.isNotEmpty) {
                Navigator.push(
                  _context,
                  MaterialPageRoute(
                    builder: (context) => ProfileScreen(userId: targetUserId),
                  ),
                );
              }
            },
            child: Text(
              listing.teacherName.isNotEmpty ? listing.teacherName : 'N/A',
              style: const TextStyle(
                color: Colors.teal,
                fontWeight: FontWeight.bold,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),

        DataCell(Text(listing.category)),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.teal.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              listing.subject.isNotEmpty ? listing.subject : 'N/A',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        DataCell(Text(listing.currentCounty)),
        DataCell(Text(listing.targetCounty.isNotEmpty ? listing.targetCounty : listing.salary)),
        DataCell(Text(listing.schoolName.isNotEmpty ? listing.schoolName : 'N/A')),
        DataCell(Text(listing.contactPhone)),
        DataCell(Text(tsc)),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: listing.isTscCompliant ? Colors.green.shade100 : Colors.orange.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              listing.isTscCompliant ? 'TSC compliant' : 'Not TSC compliant',
              style: TextStyle(
                color: listing.isTscCompliant ? Colors.green.shade900 : Colors.orange.shade900,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: listing.isApproved ? Colors.green.shade100 : Colors.orange.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              listing.isApproved ? 'APPROVED' : 'PENDING',
              style: TextStyle(
                color: listing.isApproved ? Colors.green.shade900 : Colors.orange.shade900,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!listing.isApproved)
                IconButton(
                  icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                   tooltip: 'Approve Listing',
                  onPressed: () => onApprove(listing.id),
                ),
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.blue),
                tooltip: 'Edit Listing',
                onPressed: () => onEdit(listing),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Delete Listing',
                onPressed: () => onDelete(listing.id),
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
  int get rowCount => _listings.length;

  @override
  int get selectedRowCount => 0;
}
