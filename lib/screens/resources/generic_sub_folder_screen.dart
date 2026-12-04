import 'package:flutter/material.dart';

import 'package:teacherconnect/screens/resources/subject_folder_detail_screen.dart';

                           
// ============================================================================
// GENERIC SUB-FOLDER SCREEN (TOP-LEVEL WIDGET)
// ============================================================================
class GenericSubFolderScreen extends StatelessWidget {
  final String parentTitle;
  final List subFolders;
  final List allResources;
  final bool isAdmin;
  final Function(dynamic) onDownload;
  final Function(BuildContext, String, String, double, VoidCallback) onPreview;

  const GenericSubFolderScreen({
    Key? key,
    required this.parentTitle,
    required this.subFolders,
    required this.allResources,
    required this.isAdmin,
    required this.onDownload,
    required this.onPreview,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(parentTitle),
        backgroundColor: Colors.teal,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16.0),
        itemCount: subFolders.length,
        itemBuilder: (context, index) {
          final sub = subFolders[index];
          final title = sub['title']!;
          final subtitle = sub['subtitle']!;
          final keyword = sub['keyword']!;

          final filteredList = allResources.where((res) {
            final titleText = res['title']?.toString().toLowerCase() ?? '';
            final catText = res['category']?.toString().toLowerCase() ?? '';
            return titleText.contains(keyword) || catText.contains(keyword);
          }).toList();

          return Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: const Icon(Icons.folder_special, size: 40, color: Colors.teal),
                title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                subtitle: Text('$subtitle\n(${filteredList.length} items available)'),
                isThreeLine: true,
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SubjectFolderDetailScreen(
                        subject: title,
                        resources: filteredList,
                        isAdmin: isAdmin,
                        onDownload: onDownload,
                        onPreview: onPreview,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}
