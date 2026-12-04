

// ==========================================
// 1. DATA MODELS
// ==========================================
class ListingModel {
  final String id;
  final String userId; // 馃憟 Added user/creator account ID
  final String teacherName;
  final String schoolName;
  final String subject;
  final String currentCounty;
  final String subCounty;
  final String targetCounty;
  final String targetSubCounty;
  final String contactPhone;
  final String? tscNumber;
  final String salary;
  final bool isTscCompliant;
  final String category;
  final bool isPaid;
  final bool isApproved;

  ListingModel({
    this.id = '',
    this.userId = '', // 馃憟 Added default
    this.teacherName = '',
    this.schoolName = '',
    required this.subject,
    required this.currentCounty,
    this.subCounty = '',
    this.targetCounty = '',
    this.targetSubCounty = '',
    required this.contactPhone,
    this.tscNumber,
    this.salary = '',
    this.isTscCompliant = false,
    required this.category,
    this.isPaid = false,
    this.isApproved = false,
  });

  factory ListingModel.fromJson(Map<String, dynamic> json) {
    // Extract nested user objects safely (handles 'userId', 'user', or 'postedBy')
    final Map<String, dynamic> userMap = 
        (json['userId'] is Map<String, dynamic>) ? json['userId'] :
        (json['user'] is Map<String, dynamic>) ? json['user'] :
        (json['postedBy'] is Map<String, dynamic>) ? json['postedBy'] : {};

    // Extract User/Creator ID safely across various formats
    final Object? rawUserIdValue = 
        (json['userId'] is String ? json['userId'] : null) ??
        (json['user'] is String ? json['user'] : null) ??
        (json['postedBy'] is String ? json['postedBy'] : null) ??
        json['creatorId'] ?? 
        json['ownerId'] ?? 
        userMap['_id'] ?? 
        userMap['id'];

    final String extractedUserId = rawUserIdValue != null ? rawUserIdValue.toString().trim() : '';

    // 1. Extract raw TSC Number string across top-level & nested user keys
    final Object? rawTscValue = json['tscNumber'] ?? 
                               json['tscNo'] ?? 
                               json['tsc'] ?? 
                               json['tsc_number'] ?? 
                               json['tsc_no'] ?? 
                               userMap['tscNumber'] ?? 
                               userMap['tscNo'] ?? 
                               userMap['tsc'] ?? 
                               userMap['tsc_number'] ?? 
                               userMap['tsc_no'];

    final String rawTsc = rawTscValue != null ? rawTscValue.toString().trim() : '';

    final String displayTsc = 
        (rawTsc.isNotEmpty && 
         rawTsc.toLowerCase() != 'null' && 
         rawTsc.toLowerCase() != 'undefined' &&
         rawTsc.toLowerCase() != 'n/a') 
        ? rawTsc 
        : 'N/A';

    // 2. Safe Phone extraction
    final Object? rawPhoneValue = json['contactPhone'] ?? 
                                 json['phoneNumber'] ?? 
                                 json['phone'] ?? 
                                 userMap['contactPhone'] ?? 
                                 userMap['phone'];

    final String phone = rawPhoneValue != null ? rawPhoneValue.toString().trim() : 'N/A';

    // 3. Comprehensive TSC Compliance evaluation logic
    final bool computedCompliance = json['isTscCompliant'] == true || 
                                     json['tscCompliant'] == true || 
                                     (displayTsc != 'N/A' && displayTsc.isNotEmpty);

    // 4. Upgraded Subject Combination extraction prioritizing the standard field
    final Object? rawSubjectValue = json['subjectCombination'] ?? 
                                    json['subject'] ?? 
                                    json['subjects'] ?? 
                                    userMap['subjectCombination'] ?? 
                                    userMap['subjects'] ?? 
                                    userMap['subject'];

    final String rawSubjectStr = rawSubjectValue != null ? rawSubjectValue.toString().trim() : '';
    final String displaySubject = (rawSubjectStr.isNotEmpty && rawSubjectStr.toLowerCase() != 'n/a') 
        ? rawSubjectStr 
        : 'N/A';

    return ListingModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      userId: extractedUserId, // 馃憟 Assigned extracted user ID
      teacherName: (json['teacherName'] ?? 
                    json['fullName'] ?? 
                    json['userName'] ?? 
                    userMap['name'] ?? 
                    userMap['fullName'] ?? 
                    'N/A').toString(),
      schoolName: (json['schoolName'] ?? 
                   json['currentSchool'] ?? 
                   json['school'] ?? 
                   userMap['school'] ??
                   'N/A').toString(),
      subject: displaySubject,
      currentCounty: (json['currentCounty'] ?? 
                     json['county'] ?? 
                     json['currentLocation'] ?? 
                     'N/A').toString(),
      subCounty: (json['subCounty'] ?? 
                  json['currentSubCounty'] ?? 
                  userMap['subCounty'] ?? 
                  '').toString(),
      targetCounty: (json['targetCounty'] ?? 
                    json['targetLocation'] ?? 
                    json['desiredCounty'] ?? 
                    '').toString(),
      targetSubCounty: (json['targetSubCounty'] ?? '').toString(),
      contactPhone: phone,
      tscNumber: displayTsc,
      salary: (json['salary'] ?? '').toString(),
      isTscCompliant: computedCompliance,
      category: (json['category'] ?? json['type'] ?? 'TSC Swap').toString(),
      isPaid: json['isPaid'] == true,
      isApproved: json['isApproved'] == true || json['status'] == 'approved',
    );
  }
}
