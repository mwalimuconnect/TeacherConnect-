import 'package:flutter/material.dart';

import 'package:teacherconnect/models/listing_model.dart';

                                                                                  
// ============================================================================
// 1. TEACHER PORTAL TABLES (GROUPED BY COUNTY -> SUB-COUNTY -> SUBJECT)
// ============================================================================
class TeacherPortalTables {
  static String _getListingDisplayName(
    ListingModel listing,
    String Function(ListingModel)? getDisplayName,
  ) {
    if (getDisplayName != null) {
      return getDisplayName(listing);
    }
    if (listing.isPaid) {
      return listing.teacherName.isNotEmpty ? listing.teacherName : 'N/A';
    }
    final String subjectText =
        listing.subject.isNotEmpty ? listing.subject : 'Subject Unspecified';
    final String catLower = listing.category.toLowerCase();
    if ((catLower.contains('vacancy') || catLower.contains('bom')) &&
        !catLower.contains('seeking')) {
      return '$subjectText Vacancy';
    } else {
      return '$subjectText Teacher';
    }
  }

  // Clean raw county strings to remove inline sub-counties e.g., "Kisii (Kisii South)" -> "Kisii"
  static String _extractCleanCountyName(String rawCounty) {
    if (rawCounty.contains('(')) {
      final parts = rawCounty.split('(');
      final county = parts[0].trim();
      if (county.isNotEmpty) return county;
    }
    return rawCounty.trim().isNotEmpty ? rawCounty.trim() : 'County Unspecified';
  }

  // Extract raw sub-county string or default
  static String _extractSubCountyName(ListingModel listing) {
    if (listing.currentCounty.contains('(') && listing.currentCounty.contains(')')) {
      final start = listing.currentCounty.indexOf('(') + 1;
      final end = listing.currentCounty.indexOf(')');
      if (end > start) {
        final sub = listing.currentCounty.substring(start, end).trim();
        if (sub.isNotEmpty) return sub;
      }
    }
    return 'General Sub-County';
  }

  // Group listings first by County, then Sub-County, then Subject
  static Map<String, Map<String, Map<String, List<ListingModel>>>> _groupByCountySubCountyAndSubject(
    List<ListingModel> listings,
  ) {
    final Map<String, Map<String, Map<String, List<ListingModel>>>> countyMap = {};

    for (var listing in listings) {
      final countyKey = _extractCleanCountyName(listing.currentCounty);
      final subCountyKey = _extractSubCountyName(listing);
      final subjectKey = listing.subject.trim().isNotEmpty
          ? listing.subject.trim()
          : 'Subject Unspecified';

      countyMap.putIfAbsent(countyKey, () => {});
      countyMap[countyKey]!.putIfAbsent(subCountyKey, () => {});
      countyMap[countyKey]![subCountyKey]!.putIfAbsent(subjectKey, () => []);
      countyMap[countyKey]![subCountyKey]![subjectKey]!.add(listing);
    }
    return countyMap;
  }

  // Calculate total count for a given county
  static int _getCountyTotalCount(Map<String, Map<String, List<ListingModel>>> subCountyMap) {
    int total = 0;
    for (var subMap in subCountyMap.values) {
      for (var list in subMap.values) {
        total += list.length;
      }
    }
    return total;
  }

  // Calculate total count for a given sub-county
  static int _getSubCountyTotalCount(Map<String, List<ListingModel>> subjectMap) {
    int total = 0;
    for (var list in subjectMap.values) {
      total += list.length;
    }
    return total;
  }

  // ============================================================================
  // TAB 1: TSC SWAPS TABLE
  // ============================================================================
  static Widget buildTscSwapsTable({
    required BuildContext context,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    if (listings.isEmpty) {
      return const Center(child: Text("No TSC Swaps available."));
    }

    final groupedData = _groupByCountySubCountyAndSubject(listings);

    return ListView(
      padding: const EdgeInsets.all(8.0),
      children: groupedData.entries.map((countyEntry) {
        final county = countyEntry.key;
        final subCountiesMap = countyEntry.value;
        final totalCountyCount = _getCountyTotalCount(subCountiesMap);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ExpansionTile(
            leading: const Icon(Icons.location_on, color: Colors.teal),
            title: Text(
              '$county ($totalCountyCount swap${totalCountyCount == 1 ? '' : 's'})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.teal,
              ),
            ),
            subtitle: Text('$totalCountyCount swap(s) in this county'),
            children: subCountiesMap.entries.map((subCountyEntry) {
              final subCounty = subCountyEntry.key;
              final subjectsMap = subCountyEntry.value;
              final subCountyTotal = _getSubCountyTotalCount(subjectsMap);

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                child: Card(
                  color: Colors.teal.shade50.withOpacity(0.3),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.teal.shade100),
                  ),
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    title: Text(
                      '$subCounty ($subCountyTotal)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Colors.black87,
                      ),
                    ),
                    children: subjectsMap.entries.map((subjectEntry) {
                      final subject = subjectEntry.key;
                      final subjectListings = subjectEntry.value;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: Colors.teal.shade900,
                            ),
                          ),
                          subtitle: Text('${subjectListings.length} available'),
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                                columns: const [
                                  DataColumn(label: Text('Teacher', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Current Location', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Target Location', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                                ],
                                rows: subjectListings.map((listing) {
                                  final unlocked = isUnlocked(listing);
                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          _getListingDisplayName(listing, getDisplayName),
                                          style: TextStyle(
                                            fontWeight: unlocked ? FontWeight.bold : FontWeight.normal,
                                            color: unlocked ? Colors.black87 : Colors.teal.shade800,
                                          ),
                                        ),
                                      ),
                                      DataCell(Text(listing.currentCounty)),
                                      DataCell(Text(listing.targetCounty)),
                                      DataCell(
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: unlocked ? Colors.teal : Colors.orange.shade800,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                          ),
                                          onPressed: () => onPayPressed(context, listing),
                                          child: Text(
                                            unlocked ? 'View Details' : 'Pay to view full details',
                                            style: const TextStyle(color: Colors.white, fontSize: 12),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================================
  // TAB 2: BOM VACANCIES TABLE
  // ============================================================================
  static Widget buildBomJobsTable({
    required BuildContext context,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    if (listings.isEmpty) {
      return const Center(child: Text("No BOM Vacancies available."));
    }

    final groupedData = _groupByCountySubCountyAndSubject(listings);

    return ListView(
      padding: const EdgeInsets.all(8.0),
      children: groupedData.entries.map((countyEntry) {
        final county = countyEntry.key;
        final subCountiesMap = countyEntry.value;
        final totalCountyCount = _getCountyTotalCount(subCountiesMap);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ExpansionTile(
            leading: const Icon(Icons.location_on, color: Colors.teal),
            title: Text(
              '$county ($totalCountyCount ${totalCountyCount == 1 ? 'Vacancy' : 'Vacancies'})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.teal,
              ),
            ),
            subtitle: Text('$totalCountyCount vacancy/vacancies in this county'),
            children: subCountiesMap.entries.map((subCountyEntry) {
              final subCounty = subCountyEntry.key;
              final subjectsMap = subCountyEntry.value;
              final subCountyTotal = _getSubCountyTotalCount(subjectsMap);

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                child: Card(
                  color: Colors.teal.shade50.withOpacity(0.3),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.teal.shade100),
                  ),
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    title: Text(
                      '$subCounty ($subCountyTotal)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Colors.black87,
                      ),
                    ),
                    children: subjectsMap.entries.map((subjectEntry) {
                      final subject = subjectEntry.key;
                      final subjectListings = subjectEntry.value;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: Colors.teal.shade900,
                            ),
                          ),
                          subtitle: Text('${subjectListings.length} available'),
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                                columns: const [
                                  DataColumn(label: Text('School / Vacancy', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Location', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                                ],
                                rows: subjectListings.map((listing) {
                                  final unlocked = isUnlocked(listing);
                                  final String schoolDisplay = unlocked
                                      ? (listing.schoolName.isNotEmpty ? listing.schoolName : 'N/A')
                                      : _getListingDisplayName(listing, getDisplayName);

                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          schoolDisplay,
                                          style: TextStyle(
                                            fontWeight: unlocked ? FontWeight.bold : FontWeight.normal,
                                            color: unlocked ? Colors.black87 : Colors.teal.shade800,
                                          ),
                                        ),
                                      ),
                                      DataCell(Text(listing.currentCounty)),
                                      DataCell(Text(listing.salary.isNotEmpty ? listing.salary : 'N/A')),
                                      DataCell(
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: unlocked ? Colors.teal : Colors.orange.shade800,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                          ),
                                          onPressed: () => onPayPressed(context, listing),
                                          child: Text(
                                            unlocked ? 'View Details' : 'Pay to view full details',
                                            style: const TextStyle(color: Colors.white, fontSize: 12),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================================
  // TAB 3: SEEKING BOM TABLE
  // ============================================================================
  static Widget buildSeekingBomTable({
    required BuildContext context,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    if (listings.isEmpty) {
      return const Center(child: Text("No Seekers listed."));
    }

    final groupedData = _groupByCountySubCountyAndSubject(listings);

    return ListView(
      padding: const EdgeInsets.all(8.0),
      children: groupedData.entries.map((countyEntry) {
        final county = countyEntry.key;
        final subCountiesMap = countyEntry.value;
        final totalCountyCount = _getCountyTotalCount(subCountiesMap);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          elevation: 3,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ExpansionTile(
            leading: const Icon(Icons.location_on, color: Colors.teal),
            title: Text(
              '$county ($totalCountyCount seeker${totalCountyCount == 1 ? '' : 's'})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.teal,
              ),
            ),
            subtitle: Text('$totalCountyCount seeker(s) in this county'),
            children: subCountiesMap.entries.map((subCountyEntry) {
              final subCounty = subCountyEntry.key;
              final subjectsMap = subCountyEntry.value;
              final subCountyTotal = _getSubCountyTotalCount(subjectsMap);

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                child: Card(
                  color: Colors.teal.shade50.withOpacity(0.3),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: Colors.teal.shade100),
                  ),
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    title: Text(
                      '$subCounty ($subCountyTotal)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: Colors.black87,
                      ),
                    ),
                    children: subjectsMap.entries.map((subjectEntry) {
                      final subject = subjectEntry.key;
                      final subjectListings = subjectEntry.value;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              color: Colors.teal.shade900,
                            ),
                          ),
                          subtitle: Text('${subjectListings.length} available'),
                          children: [
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                headingRowColor: WidgetStateProperty.all(Colors.teal.shade50),
                                columns: const [
                                  DataColumn(label: Text('Teacher', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Location', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                                  DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                                ],
                                rows: subjectListings.map((listing) {
                                  final unlocked = isUnlocked(listing);
                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          _getListingDisplayName(listing, getDisplayName),
                                          style: TextStyle(
                                            fontWeight: unlocked ? FontWeight.bold : FontWeight.normal,
                                            color: unlocked ? Colors.black87 : Colors.teal.shade800,
                                          ),
                                        ),
                                      ),
                                      DataCell(Text(listing.currentCounty)),
                                      DataCell(
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: listing.isTscCompliant
                                                ? Colors.green.shade100
                                                : Colors.orange.shade100,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            listing.isTscCompliant ? 'TSC compliant' : 'Not TSC compliant',
                                            style: TextStyle(
                                              color: listing.isTscCompliant
                                                  ? Colors.green.shade900
                                                  : Colors.orange.shade900,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: unlocked ? Colors.teal : Colors.orange.shade800,
                                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                          ),
                                          onPressed: () => onPayPressed(context, listing),
                                          child: Text(
                                            unlocked ? 'View Details' : 'Pay to view full details',
                                            style: const TextStyle(color: Colors.white, fontSize: 12),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
