import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/utils/constants.dart';

                                                                           
// ==========================================
// PAYMENT HISTORY SCREEN (PAGINATED TABLE)
// ==========================================
class PaymentHistoryScreen extends StatefulWidget {
  final String userPhoneNumber;
    
  const PaymentHistoryScreen({
    Key? key,
    required this.userPhoneNumber,
  }) : super(key: key);

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  List<dynamic> _payments = [];
  bool _isLoading = true;

  final String _baseUrl = kApiBaseUrl;

  @override
  void initState() {
    super.initState();
    _fetchPaymentHistory();
  }

  Future<void> _fetchPaymentHistory() async {
    setState(() => _isLoading = true);

    final isAll = widget.userPhoneNumber == 'ALL';
    final baseUrl = isAll
        ? '$_baseUrl/api/admin/payments'
        : '$_baseUrl/api/payments/user/${widget.userPhoneNumber}';

    final url = Uri.parse('$baseUrl?limit=1000'); // Fetch all for table pagination

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);

        List<dynamic> newItems = [];
        if (jsonResponse is Map<String, dynamic> &&
            jsonResponse.containsKey('data')) {
          newItems = jsonResponse['data'] as List<dynamic>;
        } else if (jsonResponse is List) {
          newItems = jsonResponse;
        }

        if (mounted) {
          setState(() {
            _payments = newItems;
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching payments: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Payment History"),
        backgroundColor: Colors.teal,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _payments.isEmpty
              ? const Center(child: Text("No transaction history found."))
              : RefreshIndicator(
                  onRefresh: _fetchPaymentHistory,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8.0),
                    child: PaginatedDataTable(
                      showCheckboxColumn: false,
                      rowsPerPage: 10,
                      columns: const [
                        DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Receipt Number', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Purpose', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Phone Number', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Amount (KSh)', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      source: _PaymentDataTableSource(_payments),
                    ),
                  ),
                ),
    );
  }
}

// ==========================================
// PAYMENT DATA SOURCE FOR EXACT CELL ALIGNMENT
// ==========================================
class _PaymentDataTableSource extends DataTableSource {
  final List<dynamic> _payments;

  _PaymentDataTableSource(this._payments);

  @override
  DataRow? getRow(int index) {
    if (index >= _payments.length) return null;
    final item = _payments[index] as Map<String, dynamic>;
    
    final String status = (item['status'] ?? 'completed').toString().toLowerCase();
    final bool isSuccessful = status == 'completed' || status == 'successful';
    final String purpose = (item['purpose'] ?? 'SWAP_UNLOCK').toString().replaceAll('_', ' ').toUpperCase();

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
        
        // 2. Receipt Number
        DataCell(Text(
          item['mpesaReceiptNumber'] ?? 'N/A',
          style: const TextStyle(fontWeight: FontWeight.bold),
        )),

        // 3. Purpose
        DataCell(Text(purpose)),

        // 4. Phone Number
        DataCell(Text(item['phoneNumber'] ?? 'N/A')),

        // 5. Amount
        DataCell(Text(
          "KSh ${item['amount'] ?? 100}",
          style: const TextStyle(fontWeight: FontWeight.bold),
        )),

        // 6. Status Badge
        DataCell(
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isSuccessful ? Colors.green.shade100 : Colors.orange.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              status.toUpperCase(),
              style: TextStyle(
                color: isSuccessful ? Colors.green.shade900 : Colors.orange.shade900,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => _payments.length;

  @override
  int get selectedRowCount => 0;
}     
