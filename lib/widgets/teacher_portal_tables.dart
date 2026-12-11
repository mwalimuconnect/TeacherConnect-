import 'package:flutter/material.dart';

import 'package:teacherconnect/models/listing_model.dart';

// ============================================================================
// TEACHER PORTAL LISTINGS (County -> Sub-county -> listing cards)
//
// One shared builder now serves all three tabs. The three public methods keep
// their old names and parameters, so teacher_portal_screen.dart is unchanged.
// ============================================================================
enum _ListKind { swap, vacancy, seeker }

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

  // Group listings by County, then Sub-county. Inside each sub-county the
  // listings are sorted by subject so similar subjects sit together.
  static Map<String, Map<String, List<ListingModel>>> _groupByCountyAndSubCounty(
    List<ListingModel> listings,
  ) {
    final Map<String, Map<String, List<ListingModel>>> countyMap = {};

    for (final listing in listings) {
      final countyKey = _extractCleanCountyName(listing.currentCounty);
      final subCountyKey = _extractSubCountyName(listing);

      countyMap.putIfAbsent(countyKey, () => {});
      countyMap[countyKey]!.putIfAbsent(subCountyKey, () => []);
      countyMap[countyKey]![subCountyKey]!.add(listing);
    }

    for (final subMap in countyMap.values) {
      for (final list in subMap.values) {
        list.sort((a, b) => a.subject.compareTo(b.subject));
      }
    }
    return countyMap;
  }

  static int _countyTotal(Map<String, List<ListingModel>> subMap) {
    int total = 0;
    for (final list in subMap.values) {
      total += list.length;
    }
    return total;
  }

  // ==========================================================================
  // PUBLIC BUILDERS (same names and parameters as before)
  // ==========================================================================
  static Widget buildTscSwapsTable({
    required BuildContext context,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    return _buildGroupedList(
      context: context,
      kind: _ListKind.swap,
      listings: listings,
      isUnlocked: isUnlocked,
      getDisplayName: getDisplayName,
      onPayPressed: onPayPressed,
    );
  }

  static Widget buildBomJobsTable({
    required BuildContext context,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    return _buildGroupedList(
      context: context,
      kind: _ListKind.vacancy,
      listings: listings,
      isUnlocked: isUnlocked,
      getDisplayName: getDisplayName,
      onPayPressed: onPayPressed,
    );
  }

  static Widget buildSeekingBomTable({
    required BuildContext context,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    return _buildGroupedList(
      context: context,
      kind: _ListKind.seeker,
      listings: listings,
      isUnlocked: isUnlocked,
      getDisplayName: getDisplayName,
      onPayPressed: onPayPressed,
    );
  }

  // ==========================================================================
  // SHARED LIST BUILDER
  // ==========================================================================
  static Widget _buildGroupedList({
    required BuildContext context,
    required _ListKind kind,
    required List<ListingModel> listings,
    required bool Function(ListingModel) isUnlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    String emptyMessage = '';
    String singular = '';
    String plural = '';
    switch (kind) {
      case _ListKind.swap:
        emptyMessage = 'No TSC Swaps available.';
        singular = 'swap';
        plural = 'swaps';
        break;
      case _ListKind.vacancy:
        emptyMessage = 'No BOM Vacancies available.';
        singular = 'vacancy';
        plural = 'vacancies';
        break;
      case _ListKind.seeker:
        emptyMessage = 'No Seekers listed.';
        singular = 'seeker';
        plural = 'seekers';
        break;
    }

    // A scrollable empty state keeps pull-to-refresh working
    if (listings.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Icon(Icons.inbox_outlined, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            emptyMessage,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
        ],
      );
    }

    final groupedData = _groupByCountyAndSubCounty(listings);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // Extra bottom space so the floating "+" button never hides the last card
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
      children: groupedData.entries.map((countyEntry) {
        final String county = countyEntry.key;
        final Map<String, List<ListingModel>> subCounties = countyEntry.value;
        final int total = _countyTotal(subCounties);
        final bool showSubHeaders = subCounties.length > 1 ||
            !subCounties.containsKey('General Sub-County');

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          elevation: 2,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              leading: const Icon(Icons.location_on, color: Colors.teal),
              title: Text(
                county,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.teal,
                ),
              ),
              subtitle: Text('$total ${total == 1 ? singular : plural}'),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                for (final subEntry in subCounties.entries) ...[
                  if (showSubHeaders)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 6),
                      child: Text(
                        '${subEntry.key} · ${subEntry.value.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  for (final listing in subEntry.value)
                    _buildListingCard(
                      context: context,
                      kind: kind,
                      listing: listing,
                      unlocked: isUnlocked(listing),
                      getDisplayName: getDisplayName,
                      onPayPressed: onPayPressed,
                    ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================================================
  // ONE LISTING CARD
  // ==========================================================================
  static Widget _buildListingCard({
    required BuildContext context,
    required _ListKind kind,
    required ListingModel listing,
    required bool unlocked,
    String Function(ListingModel)? getDisplayName,
    required Function(BuildContext, ListingModel) onPayPressed,
  }) {
    // Vacancies show the school name once unlocked
    final String title = (kind == _ListKind.vacancy && unlocked)
        ? (listing.schoolName.isNotEmpty ? listing.schoolName : 'N/A')
        : _getListingDisplayName(listing, getDisplayName);

    final String rawSubject = listing.subject.trim();
    final String subject =
        (rawSubject.isEmpty || rawSubject.toUpperCase() == 'N/A')
            ? 'Subject not specified'
            : rawSubject;

    final List<Widget> details = [];
    switch (kind) {
      case _ListKind.swap:
        details.add(_infoRow(Icons.place_outlined, 'From',
            listing.currentCounty.isNotEmpty ? listing.currentCounty : 'Not specified'));
        details.add(const SizedBox(height: 6));
        details.add(_infoRow(Icons.flag_outlined, 'To',
            listing.targetCounty.isNotEmpty ? listing.targetCounty : 'Not specified'));
        break;
      case _ListKind.vacancy:
        details.add(_infoRow(Icons.place_outlined, 'Location',
            listing.currentCounty.isNotEmpty ? listing.currentCounty : 'Not specified'));
        details.add(const SizedBox(height: 6));
        details.add(_infoRow(Icons.payments_outlined, 'Salary',
            listing.salary.isNotEmpty ? listing.salary : 'N/A'));
        break;
      case _ListKind.seeker:
        details.add(_infoRow(Icons.place_outlined, 'Location',
            listing.currentCounty.isNotEmpty ? listing.currentCounty : 'Not specified'));
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.teal.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: unlocked ? Colors.black87 : Colors.teal.shade800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  unlocked ? Icons.lock_open : Icons.lock_outline,
                  size: 18,
                  color: unlocked ? Colors.teal : Colors.orange.shade800,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip(subject, Colors.teal.shade50, Colors.teal.shade900),
                if (kind == _ListKind.seeker)
                  _chip(
                    listing.isTscCompliant ? 'TSC compliant' : 'Not TSC compliant',
                    listing.isTscCompliant
                        ? Colors.green.shade100
                        : Colors.orange.shade100,
                    listing.isTscCompliant
                        ? Colors.green.shade900
                        : Colors.orange.shade900,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...details,
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: unlocked ? Colors.teal : Colors.orange.shade800,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => onPayPressed(context, listing),
                child: Text(
                  unlocked ? 'View Details' : 'Pay to view full details',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _chip(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  static Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
