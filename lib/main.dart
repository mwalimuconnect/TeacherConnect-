import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teacherconnect/screens/admin/admin_dashboard_screen.dart';
import 'package:teacherconnect/screens/auth/auth_screen.dart';
import 'package:teacherconnect/screens/teacher/teacher_portal_screen.dart';

void main() async {

  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();

  final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

  final String userId = prefs.getString('userId') ?? '';

  final String userName = prefs.getString('savedName') ?? 'Teacher';

  final String userRole = prefs.getString('savedRole') ?? 'Member Teacher';

  final String userPhone = prefs.getString('savedPhone') ?? '';

  final String userPhotoUrl = prefs.getString('savedPhotoUrl') ?? '';

  runApp(MyApp(

    isLoggedIn: isLoggedIn,

    userId: userId,

    userName: userName,

    userRole: userRole,

    userPhone: userPhone,

    userPhotoUrl: userPhotoUrl,

  ));

}

class MyApp extends StatelessWidget {

  final bool isLoggedIn;

  final String userId;

  final String userName;

  final String userRole;

  final String userPhone;

  final String userPhotoUrl;

  const MyApp({

    super.key,

    required this.isLoggedIn,

    required this.userId,

    required this.userName,

    required this.userRole,

    required this.userPhone,

    required this.userPhotoUrl,

  });

  @override

  Widget build(BuildContext context) {

    return MaterialApp(

      debugShowCheckedModeBanner: false,

      title: 'TeacherConnect',

      theme: ThemeData(

        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00897B)),

        useMaterial3: true,

        scaffoldBackgroundColor: const Color(0xFFF7F9FA),

        appBarTheme: const AppBarTheme(

          backgroundColor: Color(0xFF009688),

          elevation: 0,

          foregroundColor: Colors.white,

        ),

      ),

      home: isLoggedIn
       ? (userRole.toLowerCase().contains('admin') 
        ? AdminDashboardScreen(
            userId: userId, // <-- Add this
            adminName: userName,
            adminPhone: userPhone,
            adminPhotoUrl: userPhotoUrl,
          )
        : TeacherPortalScreen(
            userId: userId, // <-- Add this
            userName: userName,
            userRole: userRole,
            userPhone: userPhone,
            userPhotoUrl: userPhotoUrl,
          ))
    : const AuthScreen(),

    );

  }

}
