import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'package:teacherconnect/utils/constants.dart';

                                                                                                                                                                                                                                                                                                                                                    
// ==========================================
// ADMIN SUPPORT TICKETS TAB WIDGET
// ==========================================

class AdminSupportTicketsTab extends StatefulWidget {
  const AdminSupportTicketsTab({Key? key}) : super(key: key);

  @override
  State<AdminSupportTicketsTab> createState() => _AdminSupportTicketsTabState();
}

class _AdminSupportTicketsTabState extends State<AdminSupportTicketsTab> {
  List<dynamic> tickets = [];
  bool isLoading = true;
  String errorMessage = '';

  @override
  void initState() {
    super.initState();
    _fetchTickets();
  }

  Future<void> _fetchTickets() async {
    if (!mounted) return;
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('$kApiBaseUrl/api/support'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (mounted) {
          setState(() {
            tickets = decoded is List ? decoded : (decoded['tickets'] ?? decoded['data'] ?? []);
            isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            errorMessage = 'Failed to load support tickets (${response.statusCode}).';
            isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          errorMessage = 'Network error fetching tickets.';
          isLoading = false;
        });
      }
    }
  }

  Future<void> _dismissTicket(String ticketId, int index) async {
    try {
      final response = await http.delete(
        Uri.parse('$kApiBaseUrl/api/support/$ticketId'),
      );

      if (response.statusCode == 200) {
        setState(() {
          tickets.removeAt(index);
        });
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Support ticket dismissed successfully'),
            backgroundColor: Color(0xFF00897B),
          ),
        );
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to dismiss ticket'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error dismissing ticket: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMessage.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(errorMessage, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _fetchTickets,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (tickets.isEmpty) {
      return const Center(
        child: Text('No support tickets submitted yet.'),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchTickets,
      child: ListView.builder(
        itemCount: tickets.length,
        padding: const EdgeInsets.all(12),
        itemBuilder: (context, index) {
          final ticket = tickets[index];
          final ticketId = ticket['_id'] ?? ticket['id'] ?? '';
          final fullName = ticket['fullName'] ?? ticket['name'] ?? 'Unknown Teacher';
          final phone = ticket['phoneNumber'] ?? ticket['phone'] ?? '';
          final subject = ticket['subject'] ?? 'No Subject';
          final message = ticket['message'] ?? '';

          return Card(
            elevation: 2,
            margin: const EdgeInsets.symmetric(vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. TOP LINE: Subject Subtitle (Left) & Delete Button (Right)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Subject: $subject',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFF00897B),
                          ),
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.redAccent,
                          size: 22,
                        ),
                        tooltip: 'Dismiss Ticket',
                        onPressed: () => _dismissTicket(ticketId, index),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 2. SECOND LINE: Teacher Name & Phone Number
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        fullName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        phone,
                        style: const TextStyle(
                          color: Color(0xFF00897B),
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),

                  // 3. THIRD LINE: Ticket Message Body
                  Text(
                    message,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 14,
                    ),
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
