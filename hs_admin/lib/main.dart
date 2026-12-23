// Application entry point and root theme/routing setup for ScanIn High School.
import 'package:flutter/material.dart';
import 'core/app_colors.dart';
import 'core/app_routes.dart';
import 'core/app_theme.dart';
import 'services/auth_service.dart';
import 'services/parent_portal_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String initialRoute = AppRoutes.login;
  final currentPath = Uri.base.path;
  final currentFragment = Uri.base.fragment;
  final wantsParent = currentPath.startsWith('/parent') ||
      currentFragment.startsWith('/parent');

  if (wantsParent) {
    final parentLoggedIn = await ParentPortalService.isLoggedIn();
    if (parentLoggedIn) {
      initialRoute = AppRoutes.parentDashboard;
    } else {
      initialRoute = AppRoutes.parentLogin;
    }
  } else {
    final isLoggedIn = await AuthService.isLoggedIn();
    if (isLoggedIn) {
      final user = await AuthService.getCurrentUser();
      if (user?.role == 'lecturer') {
        initialRoute = AppRoutes.classes;
      } else {
        initialRoute = AppRoutes.dashboard;
      }
    }
  }

  runApp(ScanInHighSchoolAdminApp(initialRoute: initialRoute));
}

class ScanInHighSchoolAdminApp extends StatelessWidget {
  final String initialRoute;

  const ScanInHighSchoolAdminApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScanIn High School Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme.copyWith(
        scaffoldBackgroundColor: const Color(0xFFC3E2D0),
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
        ),
      ),
      themeMode: ThemeMode.light,
      initialRoute: initialRoute,
      routes: AppRoutes.routes,
      onUnknownRoute: (settings) {
        final fallback = AppRoutes.routes[initialRoute] ??
            AppRoutes.routes[AppRoutes.login]!;
        return MaterialPageRoute(builder: fallback, settings: settings);
      },
    );
  }
}
